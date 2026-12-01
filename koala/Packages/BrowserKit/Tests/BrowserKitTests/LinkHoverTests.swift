import AppKit
import Testing
import WebKit
@testable import BrowserKit

@MainActor @Suite(.serialized) struct LinkHoverTests {
    @Test(.timeLimit(.minutes(1))) func reportsLinkUnderPointer() async throws {
        _ = NSApplication.shared
        let webView = WebViewFactory.makeWebView(configuration: WebViewFactory.makePrivateConfiguration()) as! KoalaWebView
        var seen: [URL?] = []
        webView.linkHoverHook = { seen.append($0) }
        webView.loadHTMLString("<a id=a href='https://example.com/x'><b id=b>x</b></a><p id=p>y</p>",
                               baseURL: URL(string: "https://fixture.koala.test"))
        try await Task.sleep(for: .seconds(1))
        func fire(_ id: String) async throws {
            _ = try await webView.callAsyncJavaScript(
                "document.getElementById('\(id)').dispatchEvent(new MouseEvent('mouseover', {bubbles: true})); return true;",
                contentWorld: .page)
            _ = try await webView.callAsyncJavaScript("return true;", contentWorld: .page)
        }
        try await fire("b")
        try await fire("b")
        try await fire("p")
        try await Task.sleep(for: .milliseconds(300))
        #expect(seen == [URL(string: "https://example.com/x"), nil])
    }
}
