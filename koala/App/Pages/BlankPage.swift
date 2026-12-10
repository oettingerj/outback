import AppKit
import Eucalyptus

/// What a blank tab shows behind the command bar that opens over its address field: the
/// chrome surface, empty.
final class BlankPageView: NSView {
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.backgroundColor = resolved(Theme.chromeSurface)
    }
}
