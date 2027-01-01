import CraCore
import CraEngine

extension CraDownloadInfo {
    /// Why Chrome holds it (Services/CraDownloadHold.swift); nil for one it doesn't.
    var held: DownloadHold? { state == .held ? DownloadHold(reason: hold) : nil }
}
