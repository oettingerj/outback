import AppKit
import BrowserKit
import Eucalyptus
import SwiftUI

/// Suggestions around the address field while it is being edited: one surface, up to the
/// command bar's width, with the field showing through a cut-out at its top and the list and
/// preview below. Never takes key status, so typing stays in the field; the field forwards
/// ↑/↓/↩ here.
@MainActor
final class AddressDropdown {
    let model: SuggestionModel
    private let panel: NSPanel
    private let host: NSHostingView<DropdownView>
    private var showsPreview = false
    private var heightObservation: ObservationLoop?
    private weak var anchor: NSView?

    /// Surface around the field on each side while surrounding it.
    static let fieldInset: CGFloat = 8
    /// Room outside the surface for its drawn shadow.
    static let shadowSide: CGFloat = 16
    static let shadowBottom: CGFloat = 28

    var onActivate: ((Suggestion, _ newTab: Bool) -> Void)?

    init(engine: SuggestionEngine) {
        model = SuggestionModel(engine: engine)
        panel = dropdownPanel()
        // The surface draws its own shadow: the window's would also fall into the cut-out, over the field.
        panel.hasShadow = false
        host = NSHostingView(rootView: DropdownView(model: model, onActivate: { _ in }))
        host.rootView = DropdownView(model: model) { [weak self] row in self?.activate(row, newTab: false) }
        panel.contentView = host
        heightObservation = ObservationLoop { [weak self] in self?.layout() }
    }

    var isVisible: Bool { panel.isVisible }

    #if DEBUG
    var reviewView: NSView? { panel.isVisible ? panel.contentView : nil }
    #endif

    func update(query: String, edit: TextEdit, anchor: NSView) {
        self.anchor = anchor
        model.update(query: query, edit: edit)
        guard let window = anchor.window else { return }
        if panel.parent !== window {
            panel.parent?.removeChildWindow(panel)
            window.addChildWindow(panel, ordered: .above)
        }
        layout()
    }

    func hide() {
        model.reset()
        panel.orderOut(nil)
    }

    /// Returns true when the dropdown consumed the key.
    func moveSelection(by step: Int) -> Bool {
        guard panel.isVisible, !model.rows.isEmpty else { return false }
        model.moveSelection(by: step)
        return true
    }

    func activateSelected(newTab: Bool) -> Bool {
        guard panel.isVisible, let row = model.selected else { return false }
        activate(row, newTab: newTab)
        return true
    }

    private func activate(_ row: Suggestion, newTab: Bool) {
        hide()
        onActivate?(row, newTab)
    }

    private func layout() {
        let count = model.rows.count
        guard let anchor, let window = anchor.window, window.isVisible, count > 0 else {
            panel.orderOut(nil)
            return
        }
        let field = window.convertToScreen(anchor.convert(anchor.bounds, to: nil))
        layout(around: field, in: window.frame)
        if !panel.isVisible { panel.orderFront(nil) }
    }

    /// The surface centered on the field, at least the field's width plus the inset each side and
    /// grown toward the command bar's width where the window has room.
    private func layout(around field: NSRect, in window: NSRect) {
        let inset = Self.fieldInset
        let width = min(max(field.width + inset * 2, min(CommandBar.width, window.width - 48)), window.width - 16)
        setPreview(width >= SuggestionMetrics.previewThreshold)
        let height = field.height + inset * 2 + 1 + model.listHeight(showingPreview: showsPreview)
        let x = min(max(field.midX - width / 2, window.minX + 8), window.maxX - 8 - width).rounded()
        let top = field.maxY + inset
        let frame = NSRect(x: x - Self.shadowSide, y: top - height - Self.shadowBottom,
                           width: width + Self.shadowSide * 2, height: height + Self.shadowBottom)
        // In the view's top-left coordinates.
        host.rootView.cutout = CGRect(x: field.minX - frame.minX, y: frame.maxY - field.maxY, width: field.width, height: field.height)
        panel.setFrame(frame, display: true)
    }

    private func setPreview(_ preview: Bool) {
        guard preview != showsPreview else { return }
        showsPreview = preview
        model.loadsFacts = preview
        host.rootView.showsPreview = preview
    }
}

private struct DropdownView: View {
    @Bindable var model: SuggestionModel
    var showsPreview = false
    /// Where the address field shows through, in the view's coordinates.
    var cutout: CGRect = .zero
    var onActivate: (Suggestion) -> Void

    var body: some View {
        surrounding(cutout)
    }

    private var list: some View {
        SuggestionList(model: model, showsPreview: showsPreview, onActivate: onActivate)
            .frame(maxWidth: .infinity, alignment: .top)
    }

    private func surrounding(_ cutout: CGRect) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.panelRadius, style: .continuous)
        let band = cutout.height + AddressDropdown.fieldInset * 2
        return VStack(spacing: 0) {
            Color.clear.frame(height: band + 1)
            list
        }
        // Over the list rather than stacked with it, so its scroll view can't draw across the line.
        .overlay(alignment: .top) {
            Rectangle().fill(Color(nsColor: Theme.hairline)).frame(height: 1).padding(.top, band)
        }
        .clipShape(shape)
        .background(shape.fill(Color(nsColor: Theme.chromeSurface)).shadow(color: .black.opacity(0.22), radius: 12, y: 8))
        .overlay(shape.strokeBorder(Color(nsColor: Theme.hairline), lineWidth: 1))
        .padding(.horizontal, AddressDropdown.shadowSide)
        .padding(.bottom, AddressDropdown.shadowBottom)
        // Fully clear over the field, so it shows through and takes its own clicks.
        .mask(Cutout(hole: cutout, radius: Theme.controlRadius).fill(style: FillStyle(eoFill: true)))
    }
}

/// The whole rect minus the field, at the field's own corner radius.
nonisolated private struct Cutout: Shape {
    let hole: CGRect
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        path.addRoundedRect(in: hole, cornerSize: CGSize(width: radius, height: radius), style: .continuous)
        return path
    }
}
