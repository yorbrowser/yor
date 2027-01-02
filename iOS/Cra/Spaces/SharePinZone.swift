import CloudKit
import CraCore
import Foundation

struct SharePinZone {
    enum Failure: Error { case unavailable, changed }

    struct Read {
        var manifest: SyncManifest
        var prior: Data?
        var driveSidebar: (() throws -> Data)?

        // Drive can hold a different sidebar. CloudKit already identifies the account that supplied the picker.
        func destinations(in local: MobileShareInbox) throws -> Set<UUID> {
            guard let digest = manifest.files[SettingsSync.sidebarName] else { throw Failure.unavailable }
            let spaces = Set(local.macSpaces.map(\.id))
            guard let driveSidebar, digest != local.sidebar?.hash else { return spaces }
            let data = try driveSidebar()
            guard SidebarBundle.hash(data) == digest else { throw Failure.unavailable }
            let document = try SharePins.decode(SidebarDocument.self, data)
            guard document.version == 1, Set(document.spaces.map(\.id)).count == document.spaces.count,
                  Set(document.items.map(\.id)).count == document.items.count else { throw Failure.unavailable }
            return spaces.intersection(MobileSpaces.orderedSpaces(in: document).map(\.id))
        }

        var save: (Data, () -> Bool) async throws -> Void
    }

    let account: String
    var isDrive = false
    var read: (String?) async throws -> Read

    static let enabled: Bool = {
        #if DEBUG && CRA_SHARE_CLOUDKIT && !targetEnvironment(simulator)
        guard let profile = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: profile) else { return false }
        return MobileCloudSidebar.signedForCloudKit(profile: data)
        #else
        return false
        #endif
    }()

    static func open() async throws -> Self {
        guard enabled else { throw Failure.unavailable }
        let container = CKContainer(identifier: CloudSync.containerID)
        let name = try await container.userRecordID().recordName
        guard !name.isEmpty, name != CKCurrentUserDefaultName else { throw Failure.unavailable }
        // A first save has no change tag. Address this owner's zone even if the current account changes.
        let zone = CKRecordZone.ID(zoneName: CloudSync.zoneName, ownerName: name)
        let key = [CloudSync.containerID, "Production", "private", zone.zoneName, name].joined(separator: "\0")
        return Self(account: SidebarBundle.hash(Data(key.utf8))) { writer in
            try await fetch(writer, in: container.privateCloudDatabase, zone: zone)
        }
    }

    private static func coordinate<T>(_ url: URL, writing: Bool = false, _ access: (URL) throws -> T) throws -> T {
        try Task.checkCancellation()
        let coordinator = NSFileCoordinator()
        let timeout = DispatchWorkItem { coordinator.cancel() }
        DispatchQueue.global().asyncAfter(deadline: .now() + 5, execute: timeout)
        defer { timeout.cancel() }
        var result: Result<T, Error>?
        var error: NSError?
        func perform(_ file: URL) { result = Result { try access(file) } }
        if writing {
            coordinator.coordinate(writingItemAt: url, options: .forReplacing, error: &error, byAccessor: perform)
        } else {
            coordinator.coordinate(readingItemAt: url, options: [], error: &error, byAccessor: perform)
        }
        if let error { throw error }
        guard let result else { throw Failure.unavailable }
        return try result.get()
    }

    static func manifest(in folder: URL) throws -> SyncManifest {
        let data = try coordinate(folder.appendingPathComponent(SettingsSync.manifestName)) { try Data(contentsOf: $0) }
        let manifest = try SharePins.decode(SyncManifest.self, data)
        guard manifest.version == SyncManifest.currentVersion, !manifest.deviceID.isEmpty else { throw Failure.unavailable }
        return manifest
    }

    /// An upload can succeed after the Mac has gone back to iCloud Drive. The app puts the same
    /// requests beside that Mac's bundle until a manifest lists them as handled.
    func documents(in folder: URL, sameAccount: @escaping () -> Bool) -> Self {
        Self(account: account, isDrive: true) { writer in
            guard let writer, sameAccount() else { throw Failure.unavailable }
            func read(_ name: String) throws -> Data {
                try Self.coordinate(folder.appendingPathComponent(name)) { try Data(contentsOf: $0) }
            }
            let manifest = try Self.manifest(in: folder)
            let url = folder.appendingPathComponent(writer)
            let prior: Data?
            do { prior = try read(writer) }
            catch CocoaError.fileReadNoSuchFile { prior = nil }
            return Read(manifest: manifest, prior: prior, driveSidebar: { try read(SettingsSync.sidebarName) }) { payload, current in
                try Self.coordinate(url, writing: true) { target in
                    let found: Data?
                    do { found = try Data(contentsOf: target) }
                    catch CocoaError.fileReadNoSuchFile { found = nil }
                    guard found == prior else { throw Failure.changed }
                    guard sameAccount(), current() else { throw Failure.unavailable }
                    try payload.write(to: target, options: .atomic)
                }
            }
        }
    }

    private static func fetch(_ writer: String?, in database: CKDatabase, zone: CKRecordZone.ID) async throws -> Read {
        let manifestID = CKRecord.ID(recordName: CloudSync.manifestRecordName, zoneID: zone)
        let writerID = writer.map { CKRecord.ID(recordName: CloudSync.recordName(path: $0, hash: SidebarBundle.hash), zoneID: zone) }
        let limits = CKOperation.Configuration()
        limits.qualityOfService = .userInitiated
        limits.timeoutIntervalForRequest = 5
        limits.timeoutIntervalForResource = 8
        let results = try await database.configuredWith(configuration: limits) {
            try await $0.records(for: [manifestID, writerID].compactMap { $0 })
        }
        func data(_ record: CKRecord, _ path: String) throws -> Data {
            guard let asset = record[CloudSync.payloadField] as? CKAsset, let url = asset.fileURL,
                  let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 4_194_304,
                  let file = CloudKitSidebarZone.file(record), file.path == path, SidebarBundle.hash(file.data) == file.hash
            else { throw Failure.unavailable }
            return file.data
        }
        guard let header = try results[manifestID]?.get(), header.recordID == manifestID,
              header.recordType == CloudSync.manifestRecordType else { throw Failure.unavailable }
        let manifest = try SharePins.decode(SyncManifest.self, data(header, SettingsSync.manifestName))
        guard manifest.version == SyncManifest.currentVersion, !manifest.deviceID.isEmpty else { throw Failure.unavailable }
        guard let writer, let writerID else {
            return Read(manifest: manifest, save: { _, _ in throw Failure.unavailable })
        }
        guard let result = results[writerID] else { throw Failure.unavailable }
        let prior: CKRecord?
        switch result {
        case .success(let record):
            guard record.recordID == writerID, record.recordType == CloudSync.fileRecordType,
                  record.recordChangeTag != nil else { throw Failure.unavailable }
            prior = record
        case .failure(let error) where (error as? CKError)?.code == .unknownItem: prior = nil
        case .failure(let error): throw error
        }
        return Read(manifest: manifest, prior: try prior.map { try data($0, writer) }) { payload, current in
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("cra-share-\(UUID())")
            try payload.write(to: url, options: .withoutOverwriting)
            defer { try? FileManager.default.removeItem(at: url) }
            let hash = SidebarBundle.hash(payload)
            // Keep the change tag. Two share sheets can have read the same file.
            let record = prior ?? CKRecord(recordType: CloudSync.fileRecordType, recordID: writerID)
            record.encryptedValues[CloudSync.pathField] = writer as NSString
            record.encryptedValues[CloudSync.hashField] = hash as NSString
            record[CloudSync.payloadField] = CKAsset(fileURL: url)
            do {
                let result = try await database.configuredWith(configuration: limits) {
                    guard current() else { throw Failure.unavailable }
                    return try await $0.modifyRecords(saving: [record], deleting: [], savePolicy: .ifServerRecordUnchanged, atomically: true)
                }
                guard let saved = try result.saveResults[writerID]?.get(), saved.recordID == writerID,
                      saved.recordChangeTag != nil, saved.encryptedValues[CloudSync.hashField] as? String == hash else { throw Failure.unavailable }
            } catch let error as CKError {
                let item = error.code == .partialFailure ? error.partialErrorsByItemID?[writerID] as? CKError : error
                if item?.code == .serverRecordChanged { throw Failure.changed }
                throw error
            }
        }
    }
}
