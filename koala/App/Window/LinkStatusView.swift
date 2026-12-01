import AppKit
import BrowserKit
import Eucalyptus

/// The address of the link under the pointer, as a small pill at the page's bottom-left corner.
/// It never takes mouse events, so the page underneath stays clickable.
final class LinkStatusView: NSView {
    private let label = NSTextField(labelWithString: "")
    private static let inset: CGFloat = 8
    private static let padding: CGFloat = 8
    private static let height: CGFloat = 22

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = 6
        layer?.borderWidth = 1
        label.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        label.textColor = Theme.textSecondary
        label.lineBreakMode = .byTruncatingMiddle
        label.maximumNumberOfLines = 1
        addSubview(label)
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func updateLayer() {
        layer?.backgroundColor = resolved(Theme.chromeSurface)
        layer?.borderColor = resolved(Theme.hairline)
    }
    override var wantsUpdateLayer: Bool { true }

    /// Shows `url`, or hides the pill when nil.
    func show(_ url: URL?) {
        guard let url else { isHidden = true; return }
        label.stringValue = url.absoluteString.removingPercentEncoding ?? url.absoluteString
        isHidden = false
        needsLayout = true
        superview?.needsLayout = true
    }

    /// Places the pill in the bottom-left of `bounds`, at most 70% of its width.
    func place(in bounds: NSRect) {
        guard !isHidden else { return }
        let text = label.intrinsicContentSize.width
        let width = min(text + Self.padding * 2, max(80, bounds.width * 0.7))
        frame = NSRect(x: bounds.minX + Self.inset, y: bounds.minY + Self.inset, width: width.rounded(.up), height: Self.height)
        label.frame = NSRect(x: Self.padding, y: (Self.height - label.intrinsicContentSize.height) / 2,
                             width: width - Self.padding * 2, height: label.intrinsicContentSize.height)
    }
}
