#if canImport(CoreGraphics)
import CoreGraphics
#else
import Foundation
#endif
import Foundation

/// How the engine draws an extension's popup and side panel on Windows and Linux, told with the window's state
/// (cra_desktop's popup_frame.cc and side_panel_header.cc): the Mac's two settings, and where the person dragged a popup to
/// (ExtensionPopupWindow's `savedOffset`). A field is left out where it is Arc's own.
public struct DesktopExtensionLook: Codable, Equatable, Sendable {
    /// Settings ▸ Extensions ▸ Popups: a popover that points at its button, not Arc's window.
    public var popover: Bool?
    /// Settings ▸ Extensions ▸ Side panels: the name above the card.
    public var headerAbove: Bool?
    /// Arc's window, from where it opens by itself: right, then down.
    public var x: Int?
    public var y: Int?
    /// The same for one opened at the window's corner, from a menu, a shortcut or the command bar (ExtensionPopupCorner.Edge, #2434).
    public var cornerX: Int?
    public var cornerY: Int?

    public init?(_ settings: AppSettings, offset: Offset, corner: Offset = .init()) {
        let popup = ExtensionPopupStyle(attachedToIcon: settings.extensionPopupsAttachedToIcon)
        popover = popup == .popover ? true : nil
        headerAbove = ExtensionSidePanelLook(headerAbove: settings.sidePanelHeaderAbove) == .headerAbove ? true : nil
        // A popover stays on its button.
        if popup == .window, offset != Offset() { (x, y) = (offset.x, offset.y) }
        // With no icon to point at it is Arc's window whatever the setting says (ExtensionPopupStyle.shown).
        if corner != Offset() { (cornerX, cornerY) = (corner.x, corner.y) }
        if popover == nil, headerAbove == nil, x == nil, cornerX == nil { return nil }
    }

    /// extension-look.json: where popups were dragged to, and how wide a side panel was left (`extensionSidePanelWidth`).
    public struct Kept: Codable, Equatable, Sendable {
        /// Under a button: the older one, from when both shared it.
        public var offset: Offset?
        public var corner: Offset?
        public var panel: Double?
        public init(offset: Offset? = nil, corner: Offset? = nil, panel: Double? = nil) { (self.offset, self.corner, self.panel) = (offset, corner, panel) }

        public mutating func dropped(x: Double, y: Double, from edge: ExtensionPopupCorner.Edge) {
            switch edge {
            case .topRight: offset = (offset ?? .init()).dropped(x: x, y: y)
            case .topLeft: corner = (corner ?? .init()).dropped(x: x, y: y)
            }
        }
    }

    public struct Offset: Codable, Equatable, Sendable {
        public var x: Int
        public var y: Int
        public init(x: Int = 0, y: Int = 0) { (self.x, self.y) = (x, y) }

        /// Dropped `x`, `y` away from where it opens by itself. A press on the title bar that barely moved it (4 points, from
        /// where it was) is no new place.
        public func dropped(x: Double, y: Double) -> Offset {
            guard x.isFinite, y.isFinite, abs(x) < 20000, abs(y) < 20000,
                  hypot(x - Double(self.x), y - Double(self.y)) > 4 else { return self }
            return Offset(x: Int(x.rounded()), y: Int(y.rounded()))
        }
    }
}
