#if canImport(Darwin)
import Darwin
#elseif os(Windows)
import WinSDK
#endif
import Foundation

/// How big the files an agent uploads (`page_upload`) can be. Cra hands the page a private copy of each, so a file can't
/// change halfway through an upload. The limits were 16 MiB a file and 64 MiB a tab while every copy was written out
/// (discussion #2660: too little for Google Drive). A clone takes no time and no room, so they are 128 times that.
public enum MCPUploadLimits {
    public static let fileBytes: Int64 = 2 << 30
    public static let tabBytes: Int64 = 8 << 30
    /// What a written copy leaves free on the disk, unless the file is small.
    public static let reservedBytes: Int64 = 1 << 30
    public static let smallBytes: Int64 = 16 << 20

    /// Whether a file of `bytes` can be staged in a tab that holds `staged` already.
    public static func allows(bytes: Int64, staged: Int64) -> Bool {
        bytes >= 0 && bytes <= fileBytes && staged >= 0 && bytes <= tabBytes - staged
    }

    /// Whether a copy that can't be a clone fits on a disk with `free` bytes left (nil: unknown).
    public static func fits(bytes: Int64, free: Int64?) -> Bool {
        guard bytes > smallBytes, let free else { return true }
        return bytes <= free - reservedBytes
    }
}

/// The private copy of one file to upload: a clone where the disk can make one (APFS, Btrfs, XFS; same volume), else written out.
public enum MCPUploadCopy {
    public enum Way: Equatable, Sendable { case clone, written }
    public enum Failure: Error, Equatable { case create, read, write, changed, cancelled, diskFull }

    /// Copies the open file `source`, which had `size` bytes when it was allowed (`MCPUploadLimits`), to the new file
    /// `destination`, readable and writable by the user alone.
    /// `clones` false always writes, as for a file on another disk.
    public static func make(from source: Int32, size: Int64, to destination: String, clones: Bool = true,
                            isCancelled: () -> Bool = { false }) throws -> Way {
        guard let before = Look(source) else { throw Failure.read }
        guard before.size == size else { throw Failure.changed }
        #if canImport(Darwin)
        if clones, fclonefileat(source, AT_FDCWD, destination, 0) == 0 {
            // A clone has the file's own flags and mode: a locked one could not be removed again.
            guard lchflags(destination, 0) == 0, chmod(destination, 0o600) == 0 else { throw Failure.create }
            var copy = stat()
            guard lstat(destination, &copy) == 0 else { throw Failure.read }
            guard Int64(copy.st_size) == before.size else { throw Failure.changed }
            return .clone
        }
        #endif
        let folder = URL(fileURLWithPath: destination).deletingLastPathComponent()
        #if canImport(Darwin)
        let free = (try? folder.resourceValues(forKeys: [.volumeAvailableCapacityKey]))?.volumeAvailableCapacity
        #else
        let free = ((try? FileManager.default.attributesOfFileSystem(forPath: folder.path))?[.systemFreeSize] as? NSNumber)?.int64Value
        #endif
        let fits = MCPUploadLimits.fits(bytes: before.size, free: free.map { Int64($0) })
        #if os(Linux)
        // The new file comes first there, and takes the other's bytes: a clone needs no room.
        let output = open(destination, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard output >= 0 else { throw Failure.create }
        defer { close(output) }
        if clones, ioctl(output, UInt(0x4004_9409), source) == 0 { // FICLONE
            guard let copy = Look(output) else { throw Failure.read }
            guard copy.size == before.size else { throw Failure.changed }
            return .clone
        }
        guard fits else {
            unlink(destination)
            throw Failure.diskFull
        }
        #else
        guard fits else { throw Failure.diskFull }
        #if os(Windows)
        var output: Int32 = -1
        let refused = destination.withCString(encodedAs: UTF16.self) {
            _wsopen_s(&output, $0, _O_WRONLY | _O_CREAT | _O_EXCL | _O_BINARY | _O_NOINHERIT, _SH_DENYNO, _S_IREAD | _S_IWRITE)
        }
        guard refused == 0, output >= 0 else { throw Failure.create }
        defer { _close(output) }
        func read(_ fd: Int32, _ to: UnsafeMutableRawPointer, _ count: Int) -> Int { Int(_read(fd, to, UInt32(count))) }
        func write(_ fd: Int32, _ from: UnsafeRawPointer, _ count: Int) -> Int { Int(_write(fd, from, UInt32(count))) }
        #else
        let output = open(destination, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard output >= 0 else { throw Failure.create }
        defer { close(output) }
        #endif
        #endif
        var remaining = Int(before.size), buffer = [UInt8](repeating: 0, count: 1 << 18)
        while remaining > 0 {
            guard !isCancelled() else { throw Failure.cancelled }
            let count = read(source, &buffer, min(remaining, buffer.count))
            guard count > 0 else { throw Failure.changed }
            var offset = 0
            while offset < count {
                let written = buffer.withUnsafeBytes { write(output, $0.baseAddress!.advanced(by: offset), count - offset) }
                guard written > 0 else { throw errno == ENOSPC ? Failure.diskFull : Failure.write }
                offset += written
            }
            remaining -= count
        }
        guard Look(source) == before else { throw Failure.changed }
        return .written
    }

    /// What tells that an open file changed.
    private struct Look: Equatable {
        let size: Int64, seconds: Int64, nanoseconds: Int64
        #if os(Windows)
        init?(_ fd: Int32) {
            var basic = FILE_BASIC_INFO(), standard = FILE_STANDARD_INFO()
            guard let file = HANDLE(bitPattern: _get_osfhandle(fd)), file != INVALID_HANDLE_VALUE,
                  GetFileInformationByHandleEx(file, FileBasicInfo, &basic, DWORD(MemoryLayout<FILE_BASIC_INFO>.size)),
                  GetFileInformationByHandleEx(file, FileStandardInfo, &standard, DWORD(MemoryLayout<FILE_STANDARD_INFO>.size)) else { return nil }
            let ticks = basic.LastWriteTime.QuadPart // 100 ns
            (size, seconds, nanoseconds) = (standard.EndOfFile.QuadPart, ticks / 10_000_000, ticks % 10_000_000 * 100)
        }
        #else
        init?(_ fd: Int32) {
            var info = stat()
            guard fstat(fd, &info) == 0 else { return nil }
            #if canImport(Darwin)
            let changed = info.st_mtimespec
            #else
            let changed = info.st_mtim
            #endif
            (size, seconds, nanoseconds) = (Int64(info.st_size), Int64(changed.tv_sec), Int64(changed.tv_nsec))
        }
        #endif
    }
}

/// Files an agent never hands to a page, whatever the page talked it into: keys and sign-ins, and Cra's own data.
public enum MCPUploadPlaces {
    /// In the home folder: a file, or a folder with everything in it.
    private static let refused = [
        ".ssh", ".gnupg", ".aws", "Library/Keychains",
        // Sign-ins command line tools keep.
        ".config/gh", ".config/hub", ".config/glab-cli", ".config/gcloud", ".config/op", ".config/git/credentials", ".azure", ".kube", ".docker/config.json",
        ".netrc", ".git-credentials", ".npmrc", ".yarnrc.yml", ".pypirc", ".cargo/credentials", ".cargo/credentials.toml", ".gem/credentials",
        ".pgpass", ".my.cnf", ".vault-token", ".terraform.d/credentials.tfrc.json", ".password-store",
        ".codex/auth.json", ".claude/.credentials.json", ".claude.json",
        // Other browsers: their cookies and saved passwords. Every one the import window lists is here (StoreTests).
        "Library/Cookies", "Library/Safari", "Library/Containers/com.apple.Safari",
    ] + ["Google/Chrome", "Google/Chrome Beta", "Google/Chrome Dev", "Google/Chrome Canary", "Chromium", "BraveSoftware", "Microsoft Edge",
         "Arc", "Dia", "Vivaldi", "com.operasoftware.Opera", "com.operasoftware.OperaGX", "Firefox", "zen", "LibreWolf", "Orion", "Crest",
         "com.ardia.browser", "com.phibrowser.Mac", "net.imput.helium", "Yab", "Fast", "Aside"].map { "Library/Application Support/" + $0 }

    /// The same on Windows and Linux: where their keys are, and every browser the import window lists there (`DesktopBrowsers`).
    /// A part ending in "*" is any that begins so.
    static func refusedHere(_ system: DesktopBrowsers.System, _ at: DesktopBrowsers.Places) -> [String] {
        let browsers = DesktopBrowsers.all(system, at).flatMap(\.folders)
        switch system {
        case .linux:
            return browsers + [".local/share/keyrings", ".local/share/kwalletd", ".local/share/pki", ".pki", ".mozilla", ".librewolf"].map { at.home + "/" + $0 }
                + ["google-chrome-beta", "google-chrome-unstable", "BraveSoftware", "microsoft-edge-beta", "microsoft-edge-dev", "opera-beta",
                   "vivaldi-snapshot", "librewolf", "gh", "hub", "glab-cli", "gcloud", "op", "git/credentials"].map { at.config + "/" + $0 }
        case .windows:
            return browsers + ["Microsoft/Credentials", "Microsoft/Protect", "Microsoft/Vault", "Microsoft/Crypto", "GitHub CLI", "gcloud", "glab-cli",
                               "gnupg", "Mozilla/Firefox", "librewolf", "postgresql/pgpass.conf", "Composer/auth.json"].map { at.config + "/" + $0 }
                + ["Microsoft/Credentials", "Microsoft/Vault", "Google/Chrome Beta", "Google/Chrome Dev", "Google/Chrome SxS", "BraveSoftware",
                   "Microsoft/Edge Beta", "Microsoft/Edge Dev", "Microsoft/Edge SxS", "1Password"].map { at.local + "/" + $0 }
        }
    }

    static func isRefused(_ path: String, _ system: DesktopBrowsers.System, _ at: DesktopBrowsers.Places) -> Bool {
        let file = parts(path)
        return refusedHere(system, at).contains { isIn(parts($0), file) }
    }
    private static func isIn(_ folder: [String], _ file: [String]) -> Bool {
        file.count >= folder.count && zip(folder, file).allSatisfy { part, own in
            part.hasSuffix("*") ? own.hasPrefix(part.dropLast()) : part.contains("*") ? matches(part, own) : part == own
        }
    }
    private static func matches(_ part: String, _ own: String) -> Bool {
        let halves = part.split(separator: "*", maxSplits: 1, omittingEmptySubsequences: false)
        return own.count >= halves[0].count + halves[1].count && own.hasPrefix(halves[0]) && own.hasSuffix(halves[1])
    }

    #if !canImport(Darwin)
    private static func places(_ home: String) -> DesktopBrowsers.Places {
        func folder(_ name: String, or standard: String) -> String {
            ProcessInfo.processInfo.environment[name].flatMap { $0.isEmpty ? nil : $0 } ?? home + "/" + standard
        }
        #if os(Windows)
        return .init(home: home, config: folder("APPDATA", or: "AppData/Roaming"), local: folder("LOCALAPPDATA", or: "AppData/Local"))
        #else
        return .init(home: home, config: folder("XDG_CONFIG_HOME", or: ".config"))
        #endif
    }
    #endif

    /// `exports`: the folders in Cra's data where the agent's own PDFs and downloads are saved, which it may pass on.
    public static func allows(_ path: String, home: String, dataFolders: [String], exports: [String]) -> Bool {
        let file = parts(path)
        guard !refused.contains(where: { file.starts(with: parts(home + "/" + $0)) }) else { return false }
        #if !canImport(Darwin)
        #if os(Windows)
        let system = DesktopBrowsers.System.windows
        #else
        let system = DesktopBrowsers.System.linux
        #endif
        guard !isRefused(path, system, places(home)) else { return false }
        #endif
        return !dataFolders.contains { file.starts(with: parts($0)) } || exports.contains {
            let folder = URL(fileURLWithPath: $0)
            return file.starts(with: parts(folder.deletingLastPathComponent().path) + [folder.lastPathComponent.lowercased()])
        }
    }

    /// Where an open file really is: a folder on its path can be swapped for a link between the check and the open.
    public static func allows(opened file: Int32, home: String, dataFolders: [String], exports: [String]) -> Bool {
        guard let path = path(ofOpen: file) else { return false }
        return allows(path, home: home, dataFolders: dataFolders, exports: exports)
    }

    private static func path(ofOpen file: Int32) -> String? {
        #if canImport(Darwin)
        var path = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        return fcntl(file, F_GETPATH, &path) == 0 ? String(cString: path) : nil
        #elseif os(Windows)
        guard file >= 0, let handle = HANDLE(bitPattern: _get_osfhandle(file)), handle != INVALID_HANDLE_VALUE else { return nil }
        var path = [UInt16](repeating: 0, count: 32_768)
        let length = Int(GetFinalPathNameByHandleW(handle, &path, DWORD(path.count), 0))
        guard length > 0, length < path.count else { return nil }
        let whole = String(decoding: path[..<length], as: UTF16.self)
        // "\\?\C:\…"; one on another computer ("\\?\UNC\…") was refused by its name already.
        return whole.hasPrefix(#"\\?\"#) && !whole.hasPrefix(#"\\?\UNC\"#) ? String(whole.dropFirst(4)) : nil
        #else
        return file < 0 ? nil : try? FileManager.default.destinationOfSymbolicLink(atPath: "/proc/self/fd/\(file)")
        #endif
    }

    /// The Mac's disks take upper and lower case as the same name.
    private static func parts(_ path: String) -> [String] {
        URL(fileURLWithPath: path).standardizedFileURL.resolvingSymlinksInPath().pathComponents
            .map { $0.precomposedStringWithCanonicalMapping.lowercased() }
    }
}
