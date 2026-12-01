import AppKit
import Testing
import WebKit
@testable import BrowserKit

@MainActor @Suite(.serialized) struct ExternalLinkClickTests {
    @MainActor private final class Host: TabUIHost {
        var opened: [URL] = []
        func tab(_ tab: Tab, alert message: String, from origin: String) async {}
        func tab(_ tab: Tab, confirm message: String, from origin: String) async -> Bool { false }
        func tab(_ tab: Tab, prompt message: String, defaultText: String?, from origin: String) async -> String? { nil }
        func tab(_ tab: Tab, chooseFiles parameters: WKOpenPanelParameters) async -> [URL]? { nil }
        func tab(_ tab: Tab, allow permission: SitePermission, from origin: String) async -> Bool { false }
        func tab(_ tab: Tab, credentialFor space: URLProtectionSpace, failures: Int) async -> URLCredential? { nil }
        func tab(_ tab: Tab, didStart download: WKDownload) {}
        func tab(_ tab: Tab, save data: Data, suggestedFilename: String, from source: URL?) {}
        func tab(_ tab: Tab, openExternally url: URL, in app: URL) { opened.append(url) }
    }

    @Test(.timeLimit(.minutes(1)), arguments: ["", " target=_blank"])
    func clickedAppLinkAsksToOpen(attrs: String) async throws {
        _ = NSApplication.shared
        let tab = Tab(url: nil)
        let host = Host()
        tab.uiHost = host
        let webView = tab.materialize()
        webView.loadHTMLString("<a id=a href='zed://file/tmp/a.swift'\(attrs)>x</a>", baseURL: URL(string: "https://fixture.koala.test"))
        try await Task.sleep(for: .seconds(1))
        _ = try await webView.callAsyncJavaScript("document.getElementById('a').click(); return true;", contentWorld: .page)
        try await Task.sleep(for: .seconds(1))
        #expect(host.opened.count == 1)
    }
}
