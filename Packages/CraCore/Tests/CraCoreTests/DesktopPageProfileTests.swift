@testable import CraCore
import Testing

/// The page made on another profile than its tab's, on Windows and Linux (DesktopPageProfile.swift).
@Suite struct DesktopPageProfileTests {
    @Test func noFolderIsDefault() {
        #expect(!DesktopPageProfile.differs(nil, "Default") && !DesktopPageProfile.differs("Default", nil) && !DesktopPageProfile.differs("Profile a", "Profile a"))
        #expect(DesktopPageProfile.differs("Profile a", nil) && DesktopPageProfile.differs("Profile a", "Profile b"))
    }

    @Test func anotherProfilesPageWaits() {
        #expect(DesktopPageProfile.waits("Profile a", space: nil, openTab: nil))
        #expect(DesktopPageProfile.waits("Default", space: "Profile a", openTab: "Profile a"))
        #expect(!DesktopPageProfile.waits("Profile a", space: "Profile a", openTab: nil))
    }

    @Test func theOpenTabsContainerIsItsOwn() {
        #expect(!DesktopPageProfile.waits("Container c", space: "Default", openTab: "Container c"))
    }

    @Test func anEngineThatDoesNotSayChangesNothing() {
        #expect(!DesktopPageProfile.waits(nil, space: "Profile a", openTab: nil))
    }
}
