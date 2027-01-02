import CraCore
import Foundation
import Testing

struct DesktopExtensionDataTests {
    private let id = String(repeating: "ab", count: 16), now = Date(timeIntervalSince1970: 1_800_000_000)

    /// Nobody added it: what it holds doesn't stay for good.
    @Test func dataWaitsAMonthForItsExtension() {
        let all = [0, 29, 31].map { DesktopExtensionData.Placed(id: id, profile: "Profile \($0)", at: now.addingTimeInterval(-Double($0) * 86400)) }
        let none = DesktopExtensionData.settle(all, now: now) { _ in false }
        #expect(none.waiting == Array(all[..<2]) && none.over == [all[2]])
        let added = DesktopExtensionData.settle(all, now: now) { $0.profile == "Profile 31" }
        #expect(added.waiting == Array(all[..<2]) && added.over.isEmpty, "an added one's data is never deleted")
    }

    @Test func itsFoldersAreItsOwn() {
        #expect(DesktopExtensionData.folders(id).count == 5 && DesktopExtensionData.folders(id).allSatisfy { $0.contains(id) })
        #expect(DesktopExtensionData.folders("../Default").isEmpty)
    }

    @Test func everyProfileGoesWhereTheExtensionsAreAdded() {
        let map = DesktopExtensionData.map(["Default", "Profile 2"], to: "Profile X")
        #expect(map.craFolder(forSource: "Default") == "Profile X" && map.craFolder(forSource: "Profile 2") == "Profile X")
        #expect(ImportedExtensionData.sources(for: "Profile X", profiles: ["Default": true, "Profile 2": true], map: map) == ["Default", "Profile 2"])
    }
}
