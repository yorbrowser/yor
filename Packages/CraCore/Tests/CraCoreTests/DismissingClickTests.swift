import CraCore
import Testing

/// The click that closes the command bar doesn't reopen it (#88).
struct DismissingClickTests {
    @Test(.bug("https://github.com/crabrowser/cra/issues/88"))
    func theClosingClickDoesNotReopen() {
        var d = DismissingClick()
        d.panelClosed(byMouseDownAt: 100)
        let first = d.isClosingClick(lastMouseDown: 100.01)
        let second = d.isClosingClick(lastMouseDown: 100.01)
        #expect(first, "the same click's mouse-up: stays closed")
        #expect(!second, "asked once per close")
    }

    /// The next click on the address opens the bar again (#88).
    @Test(.bug("https://github.com/crabrowser/cra/issues/88"))
    func theNextClickOpens() {
        var d = DismissingClick()
        d.panelClosed(byMouseDownAt: 100)
        let later = d.isClosingClick(lastMouseDown: 101.2)
        #expect(!later, "a later click opens the bar")
    }

    /// Closed by Escape or another app, the next click opens it (#88).
    @Test(.bug("https://github.com/crabrowser/cra/issues/88"))
    func closedWithoutAClick() {
        var d = DismissingClick()
        d.panelClosed(byMouseDownAt: nil)
        let next = d.isClosingClick(lastMouseDown: 100)
        var fresh = DismissingClick()
        let none = fresh.isClosingClick(lastMouseDown: 0)
        #expect(!next, "Esc or another app: the next click opens")
        #expect(!none, "never closed")
    }

    /// A second click on New Tab closes the ⌘T bar and doesn't open it again; the third opens it (#3240).
    @Test(.bug("https://github.com/crabrowser/cra/issues/3240"))
    func aSecondClickOnNewTabLeavesTheBarClosed() {
        var d = DismissingClick()
        d.panelClosed(byMouseDownAt: 100, newTabBar: true)
        let second = d.isClosingClick(lastMouseDown: 100.01, onNewTab: true)
        let third = d.isClosingClick(lastMouseDown: 101.5, onNewTab: true)
        #expect(second, "the click that closed it")
        #expect(!third, "the next one opens it")
    }

    /// Over ⌘L's bar New Tab opens the ⌘T bar, as ⌘T does, while the address leaves either closed (#3240, #88).
    @Test(.bug("https://github.com/crabrowser/cra/issues/3240"))
    func newTabOverTheAddressBarOpensItsOwn() {
        var d = DismissingClick()
        d.panelClosed(byMouseDownAt: 100, newTabBar: false)
        let newTab = d.isClosingClick(lastMouseDown: 100.01, onNewTab: true)
        d.panelClosed(byMouseDownAt: 200, newTabBar: true)
        let address = d.isClosingClick(lastMouseDown: 200.01)
        #expect(!newTab, "another bar: New Tab's opens")
        #expect(address, "the address leaves any bar it closed closed")
    }
}
