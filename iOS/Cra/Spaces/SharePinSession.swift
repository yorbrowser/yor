import CloudKit
import CraCore
import Foundation

final class SharePinSession {
    typealias Inbox = MobileShareInbox
    private let group: URL
    private let documents: (() -> URL?)?
    private let connect: () async throws -> SharePinZone
    private let lock = NSLock()
    private var valid = true
    private var observer: NSObjectProtocol?

    init(group: URL, documents: (() -> URL?)? = nil, connect: @escaping () async throws -> SharePinZone = SharePinZone.open) {
        self.group = group
        self.documents = documents
        self.connect = connect
        observer = NotificationCenter.default.addObserver(forName: .CKAccountChanged, object: nil, queue: nil) { [weak self] _ in
            self?.cancel()
        }
    }

    deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
    }

    func cancel() { lock.withLock { valid = false } }
    var current: Bool { lock.withLock { valid } && !Task.isCancelled }

    struct Menu {
        let session: SharePinSession
        let account: String
        let spaces: [Inbox.MacSpace]

        func save(url: String, title: String, to id: UUID) -> Bool {
            guard spaces.contains(where: { $0.id == id }), session.current else { return false }
            let now = Date.now
            var link = Inbox()
            guard link.save(url: url, title: title, to: .space(id), at: now), let item = link.items.first else { return false }
            let request = PhonePins.Request.pin(url: url, title: item.title, spaceID: id, at: now)
            return Inbox.update(in: session.group, wait: 5) { inbox in
                guard session.current, inbox.cloud?.account == account, inbox.sidebar?.hash != nil,
                      inbox.availableSpaces.contains(where: { $0.id == id }) else { return false }
                var pins = inbox.sharePins ?? SharePins()
                guard pins.add(request, account: account, now: now),
                      let data = try? SharePins.bytes(pins), data.count <= 4_194_304 else { return false }
                inbox.sharePins = pins
                inbox.lastSpaceID = id
                return true
            } == true
        }
    }

    func menu(_ inbox: Inbox) -> Menu? {
        guard current, let cloud = inbox.cloud, !cloud.account.isEmpty, let shown = inbox.sidebar,
              shown.hash == cloud.hash else { return nil }
        return Menu(session: self, account: cloud.account, spaces: inbox.availableSpaces)
    }

    /// Remember the account that supplied the sidebar, so the picker also works offline.
    func remember(_ outcome: SidebarBundle.Outcome) async throws {
        if outcome == .failed { return }
        if outcome == .noAccount || outcome == .nothing {
            Inbox.update(in: group, wait: 3) { inbox in
                if self.current { inbox.cloud = nil }
            }
            return
        }
        let zone = try await connect()
        guard current else { return }
        if outcome == .same, let inbox = Inbox.read(in: group), let cloud = inbox.cloud,
           cloud.account == zone.account, cloud.hash == inbox.sidebar?.hash { return }
        let remote = try await zone.read(nil)
        guard let hash = remote.manifest.files[SettingsSync.sidebarName] else { return }
        Inbox.update(in: group, wait: 3) { inbox in
            if self.current { inbox.cloud = .init(hash: hash, account: zone.account) }
        }
    }

    func send(kept: URL? = nil) async throws {
        guard current, let inbox = Inbox.read(in: group), inbox.sidebar?.hash != nil, let pins = inbox.sharePins else { return }
        let spaces = Set(inbox.macSpaces.map(\.id))
        let entries = pins.entries.filter { $0.pin.spaceID.map(spaces.contains) == true }
        guard !entries.isEmpty else { return }
        let token = documents == nil ? nil : FileManager.default.ubiquityIdentityToken
        lazy var folder = token == nil ? nil : documents?()
        func earlierReply(in folder: URL?) -> Bool {
            guard let folder, let manifest = try? SharePinZone.manifest(in: folder) else { return false }
            let handled = manifest.phonePinsHandled
            return entries.contains { entry in
                guard let next = entry.again, let date = handled[entry.pin.id] else { return false }
                return date < next.createdAt
            }
        }
        guard entries.contains(where: { $0.handledAt == nil }) || earlierReply(in: kept) || earlierReply(in: folder),
              current else { return }
        let zone = try await connect()
        guard let token else { return try await send(to: zone) }
        try? await send(to: zone)
        guard current, let waiting = Inbox.read(in: group)?.sharePins?.entries,
              waiting.contains(where: { $0.account == zone.account }), let folder else { return }
        let drive = zone.documents(in: folder) { token.isEqual(FileManager.default.ubiquityIdentityToken) }
        try await send(to: drive)
    }

    private func send(to zone: SharePinZone) async throws {
        func sidebar() -> Inbox? {
            guard current, let inbox = Inbox.read(in: group), inbox.sidebar?.hash != nil else { return nil }
            if let cloud = inbox.cloud { return cloud.account == zone.account ? inbox : nil }
            return zone.isDrive ? inbox : nil
        }
        for attempt in 0...1 {
            guard let local = sidebar(), var pins = local.sharePins else { return }
            let waiting = pins.entries.filter { $0.account == zone.account }
            guard !waiting.isEmpty else { return }
            let remote = try await zone.read(pins.name)
            guard current else { return }
            let handled = remote.manifest.phonePinsHandled
            let now = Date()
            if waiting.contains(where: { handled[$0.pin.id] != nil || now.timeIntervalSince($0.pin.createdAt) > PhonePins.lifetime }) {
                guard Inbox.update(in: group, wait: 5, { inbox in
                    guard self.current, var saved = inbox.sharePins, saved.name == pins.name else { return false }
                    saved.retire(handled, account: zone.account, now: now)
                    inbox.sharePins = saved
                    pins = saved
                    return true
                }) == true else { return }
            }
            let outstanding = pins.entries.filter { $0.account == zone.account && $0.handledAt == nil }.map(\.pin)
            guard !outstanding.isEmpty else { return }
            let ids = try remote.destinations(in: local)
            let batch = outstanding.filter {
                guard $0.action == .pin, let id = $0.spaceID, ids.contains(id), let url = $0.url, PhonePins.isPinnable(url),
                      $0.folderID == nil, $0.tabID == nil, $0.fromURL == nil else { return false }
                return handled[$0.id] == nil && (0...PhonePins.lifetime).contains(now.timeIntervalSince($0.createdAt))
            }
            guard current else { return }
            if let data = try SharePins.appending(batch, to: remote.prior, handled: Set(handled.keys), now: now) {
                func stillWaiting() -> Bool {
                    guard let inbox = sidebar(), let latest = inbox.sharePins, latest.name == pins.name else { return false }
                    return batch.allSatisfy { pin in
                        guard let id = pin.spaceID, inbox.macSpaces.contains(where: { $0.id == id }) else { return false }
                        return latest.entries.contains { $0.account == zone.account && $0.pin == pin && $0.handledAt == nil }
                    } && self.current
                }
                do { try await remote.save(data, stillWaiting) }
                catch SharePinZone.Failure.changed where attempt == 0 { continue }
                catch SharePinZone.Failure.unavailable where attempt == 0 && current && !stillWaiting() { continue }
            }
            return
        }
    }

    @MainActor private func attempt(seconds: Double, refreshing: SidebarBundle.Outcome?, kept: URL?, done: @escaping () -> Void) {
        var completion: (() -> Void)? = done
        let worker = Task.detached { [self] in
            if let refreshing { try? await remember(refreshing) }
            try? await send(kept: kept)
        }
        Task {
            await worker.value
            completion?()
            completion = nil
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
            guard let finish = completion else { return }
            completion = nil
            self?.cancel()
            worker.cancel()
            finish()
        }
    }

    @MainActor private static var retrying = false
    @MainActor private static var retryAgain = false
    @MainActor private static var pending: SidebarBundle.Outcome?

    @MainActor static func retry(after look: SidebarBundle.Outcome? = nil, kept: URL?, documents: @escaping () -> URL?) {
        if let look { pending = look }
        guard !retrying else { return retryAgain = true }
        retrying = true
        Task {
            let group = await Task.detached(priority: .utility) {
                FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Inbox.appGroup)
            }.value
            guard let group else { retrying = false; return }
            let refresh = pending
            pending = nil
            retryAgain = false
            SharePinSession(group: group, documents: documents).attempt(seconds: 10, refreshing: refresh, kept: kept) {
                retrying = false
                if retryAgain { retry(kept: kept, documents: documents) }
            }
        }
    }
}
