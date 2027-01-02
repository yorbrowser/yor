#if !canImport(Darwin)
import CraCore
import Foundation

/// The computer's own store for the person's keys (CraCore's SecretStore): Windows' credentials, or Linux's Secret Service, which GNOME's
/// keyring and KDE's wallet both answer. Nothing of it is in a file of Yor's.
enum ComputerSecrets {
    static var keeper: (any SecretKeeper)? {
        // A test's computer, which keeps none.
        if ProcessInfo.processInfo.environment["CRA_TEST_NO_KEYRING"] == "1" { return nil }
        #if os(Windows)
        return WindowsCredentials()
        #else
        return SecretService()
        #endif
    }
}

#if os(Windows)
import WinSDK

/// A generic credential for each, protected by Windows for the person who is signed in, and never taken to another computer
/// (CRED_PERSIST_LOCAL_MACHINE).
struct WindowsCredentials: SecretKeeper {
    /// CREDENTIALW. Swift's Windows module has no wincred.h: asked for by name, in Windows' own folder.
    private struct Credential {
        var flags: DWORD = 0
        var type: DWORD = 1   // CRED_TYPE_GENERIC
        var target: UnsafeMutablePointer<WCHAR>?
        var comment: UnsafeMutablePointer<WCHAR>?
        var written: (DWORD, DWORD) = (0, 0)
        var size: DWORD = 0
        var blob: UnsafeMutablePointer<UInt8>?
        var persist: DWORD = 2   // CRED_PERSIST_LOCAL_MACHINE
        var attributeCount: DWORD = 0
        var attributes: UnsafeMutableRawPointer?
        var alias: UnsafeMutablePointer<WCHAR>?
        var user: UnsafeMutablePointer<WCHAR>?
    }
    private typealias Write = @convention(c) (UnsafeMutableRawPointer, DWORD) -> Int32
    private typealias Read = @convention(c) (UnsafePointer<WCHAR>, DWORD, DWORD, UnsafeMutablePointer<UnsafeMutableRawPointer?>) -> Int32
    private typealias Delete = @convention(c) (UnsafePointer<WCHAR>, DWORD, DWORD) -> Int32
    private typealias Free = @convention(c) (UnsafeMutableRawPointer) -> Void
    private struct Calls: @unchecked Sendable { var write: Write; var read: Read; var delete: Delete; var free: Free }
    private static let calls: Calls? = {
        guard let library = "advapi32.dll".withCString(encodedAs: UTF16.self, { LoadLibraryExW($0, nil, DWORD(LOAD_LIBRARY_SEARCH_SYSTEM32)) }),
              let write = GetProcAddress(library, "CredWriteW"), let read = GetProcAddress(library, "CredReadW"), let delete = GetProcAddress(library, "CredDeleteW"),
              let free = GetProcAddress(library, "CredFree") else { return nil }
        return Calls(write: unsafeBitCast(write, to: Write.self), read: unsafeBitCast(read, to: Read.self), delete: unsafeBitCast(delete, to: Delete.self), free: unsafeBitCast(free, to: Free.self))
    }()
    private static let notFound = DWORD(1168)   // ERROR_NOT_FOUND

    private static func wide(_ text: String) -> [WCHAR] { Array(text.utf16) + [0] }
    private static func target(_ name: String) -> [WCHAR] { wide("Yor/\(name)") }

    func read(_ name: String) -> SecretReading {
        guard let calls = Self.calls else { return .unavailable }
        var found: UnsafeMutableRawPointer?
        guard calls.read(Self.target(name), 1, 0, &found) != 0, let found else { return GetLastError() == Self.notFound ? .none : .unavailable }
        defer { calls.free(found) }
        let credential = found.load(as: Credential.self)
        guard let blob = credential.blob else { return .none }
        defer { blob.update(repeating: 0, count: Int(credential.size)) }
        return Secret(String(decoding: UnsafeBufferPointer(start: blob, count: Int(credential.size)), as: UTF8.self)).map { .found($0) } ?? .none
    }

    func write(_ secret: Secret, _ name: String) -> Bool {
        guard let calls = Self.calls else { return false }
        var target = Self.target(name), user = Self.wide("Yor"), blob = Array(secret.reveal().utf8)
        defer { for at in blob.indices { blob[at] = 0 } }
        return target.withUnsafeMutableBufferPointer { target in
            user.withUnsafeMutableBufferPointer { user in
                blob.withUnsafeMutableBufferPointer { blob in
                    var credential = Credential()
                    (credential.target, credential.user, credential.blob, credential.size) = (target.baseAddress, user.baseAddress, blob.baseAddress, DWORD(blob.count))
                    return calls.write(&credential, 0) != 0
                }
            }
        }
    }

    func remove(_ name: String) -> Bool {
        guard let calls = Self.calls else { return false }
        return calls.delete(Self.target(name), 1, 0) != 0 || GetLastError() == Self.notFound
    }
}
#endif

#if os(Linux)
import Glibc

/// libsecret, which is there or not: Yor starts without it. A locked keyring asks for its password by itself.
struct SecretService: SecretKeeper {
    private typealias Raw = UnsafeMutableRawPointer
    private typealias Failure = UnsafeMutablePointer<Raw?>
    private typealias Store = @convention(c) (Raw, Raw, UnsafePointer<CChar>?, UnsafePointer<CChar>, UnsafePointer<CChar>, Raw?, Failure) -> Int32
    private typealias Lookup = @convention(c) (Raw, Raw, Raw?, Failure) -> UnsafeMutablePointer<CChar>?
    private typealias Clear = @convention(c) (Raw, Raw, Raw?, Failure) -> Int32
    private struct Calls: @unchecked Sendable {
        var store: Store, lookup: Lookup, clear: Clear
        var wipe: @convention(c) (UnsafeMutablePointer<CChar>) -> Void, freeError: @convention(c) (Raw) -> Void
        var table: @convention(c) (Raw?, Raw?) -> Raw, insert: @convention(c) (Raw, Raw, Raw) -> Int32, drop: @convention(c) (Raw) -> Void
        var hash: Raw, equal: Raw
    }
    private static let calls: Calls? = {
        guard let library = dlopen("libsecret-1.so.0", RTLD_NOW), let glib = dlopen("libglib-2.0.so.0", RTLD_NOW) else { return nil }
        func call<T>(_ name: String, in handle: Raw, as: T.Type = T.self) -> T? { dlsym(handle, name).map { unsafeBitCast($0, to: T.self) } }
        guard let store: Store = call("secret_password_storev_sync", in: library), let lookup: Lookup = call("secret_password_lookupv_sync", in: library),
              let clear: Clear = call("secret_password_clearv_sync", in: library),
              let wipe = call("secret_password_free", in: library, as: (@convention(c) (UnsafeMutablePointer<CChar>) -> Void).self),
              let freeError = call("g_error_free", in: glib, as: (@convention(c) (Raw) -> Void).self),
              let table = call("g_hash_table_new", in: glib, as: (@convention(c) (Raw?, Raw?) -> Raw).self),
              let insert = call("g_hash_table_insert", in: glib, as: (@convention(c) (Raw, Raw, Raw) -> Int32).self),
              let drop = call("g_hash_table_unref", in: glib, as: (@convention(c) (Raw) -> Void).self),
              let hash = dlsym(glib, "g_str_hash"), let equal = dlsym(glib, "g_str_equal") else { return nil }
        return Calls(store: store, lookup: lookup, clear: clear, wipe: wipe, freeError: freeError, table: table, insert: insert, drop: drop, hash: hash, equal: equal)
    }()

    /// `body` with the schema and the attributes that find the secret `name`; nil without libsecret, or when the service answered an error.
    private func asks<T>(_ name: String, _ body: (Calls, Raw, Raw, Failure) -> T) -> T? {
        guard let calls = Self.calls else { return nil }
        // SecretSchema: a name, flags, and 32 attributes (name, type), then room libsecret keeps for itself.
        let size = 8 + 8 + 32 * 16 + 8 * 8, schema = Raw.allocate(byteCount: size, alignment: 8)
        schema.initializeMemory(as: UInt8.self, repeating: 0, count: size)
        let texts = ["com.yorbrowser.yor.secret", "application", "yor", "name", name].map { strdup($0)! }
        let attributes = calls.table(calls.hash, calls.equal)
        defer {
            calls.drop(attributes)
            schema.deallocate()
            texts.forEach { Glibc.free($0) }
        }
        schema.storeBytes(of: texts[0], as: UnsafeMutablePointer<CChar>.self)
        for (n, text) in [texts[1], texts[3]].enumerated() { schema.storeBytes(of: text, toByteOffset: 16 + n * 16, as: UnsafeMutablePointer<CChar>.self) }   // both SECRET_SCHEMA_ATTRIBUTE_STRING, 0
        _ = calls.insert(attributes, texts[1], texts[2])
        _ = calls.insert(attributes, texts[3], texts[4])
        var error: Raw?
        let answer = body(calls, schema, attributes, &error)
        guard let error else { return answer }
        // GError: a domain, then a code. Its message is not kept.
        CraLog.note("secrets: the keyring answered error \(error.load(fromByteOffset: 4, as: Int32.self))")
        calls.freeError(error)
        return nil
    }

    func read(_ name: String) -> SecretReading {
        let found: SecretReading? = asks(name) { calls, schema, attributes, error in
            guard let text = calls.lookup(schema, attributes, nil, error) else { return .none }
            // Wiped as it is freed.
            defer { calls.wipe(text) }
            return Secret(String(cString: text)).map { .found($0) } ?? .none
        }
        return found ?? .unavailable
    }

    func write(_ secret: Secret, _ name: String) -> Bool {
        // nil: the person's default keyring. Its label is what the keyring's own window lists.
        asks(name) { calls, schema, attributes, error in calls.store(schema, attributes, nil, "Yor (\(name))", secret.reveal(), nil, error) != 0 } ?? false
    }

    /// clear answers false when there was nothing, with no error.
    func remove(_ name: String) -> Bool {
        asks(name) { calls, schema, attributes, error in
            _ = calls.clear(schema, attributes, nil, error)
            return true
        } ?? false
    }
}
#endif

#if DEBUG
/// A test's (shell_test secrets): saves, reads or removes a made-up key. What it answers: "computer", "session", or "none" and "left".
@_cdecl("cra_shell_test_secret")
public func craShellTestSecret(_ what: UnsafePointer<CChar>, _ name: UnsafePointer<CChar>, _ value: UnsafePointer<CChar>) -> Int32 {
    let name = String(cString: name), value = String(cString: value)
    return MainActor.assumeIsolated {
        guard let store = Shared.running?.secrets else { return -1 }
        switch String(cString: what) {
        case "save": return Secret(value).flatMap { store.save($0, as: name) }.map { $0 == .computer ? 1 : 2 } ?? 0
        case "read": return store.read(name).map { $0.secret.reveal() != value ? -2 : $0.place == .computer ? 1 : 2 } ?? 0
        default: return store.remove(name) ? 1 : 0
        }
    }
}
#endif
#endif
