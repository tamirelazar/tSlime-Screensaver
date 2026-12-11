//
//  SettingsPanelView.swift
//  Host app only.
//
//  The panel that floats over the live saver render, and the model behind it.
//
//  The look is the one #26 settled by eye: a centred sheet, ~460 pt wide on
//  light material, draggable from anywhere that is not a control; the
//  theme and border, then the braille source and
//  two fractions as sliders with numeric readouts; the frame rate as a
//  "Smooth motion" switch that says what it costs; and a bottom row with Hide
//  at the left, Discard and a prominent Accept at the right. Exit is the
//  close glyph in the title row, with Escape as its accelerator.
//
//  What the panel cannot do for itself — move, hide, exit — it asks the
//  surface for through closures. It is a subview whose frame the surface
//  owns, and Hide is an input policy on the surface, not a view state here.
//

#if canImport(SwiftTerm)

import SwiftUI

/// The staged settings, and the three things that can be done with them.
///
/// Every edit stages into the `SaverSettingsStore` behind each screen's
/// render, which pushes it straight into that view and writes nothing
/// anywhere. Only `accept()` touches the defaults domain — which is what
/// makes a running saver instance elsewhere see nothing until the user
/// commits.
///
/// There is one store per screen rather than one shared by all of them,
/// because a store carries a single callback per group — the shape the
/// extension needs, where one instance has one view. Sharing one store
/// across screens would silently drive only whichever render attached last.
/// The stores are stepped in lockstep, so any of them answers for all.
@MainActor
final class SettingsPanelModel: ObservableObject {

    @Published var source: BrailleSource { didSet { stageIfChanged() } }
    @Published var dotSizeFraction: CGFloat { didSet { stageIfChanged() } }
    @Published var cornerFraction: CGFloat { didSet { stageIfChanged() } }
    @Published var frameRate: FrameRate { didSet { stageIfChanged() } }
    @Published var appearance: ThemeAppearance { didSet { stageIfChanged() } }

    /// Whether there is anything to Accept or Discard. Read from the store
    /// rather than tracked here, so it cannot disagree with what is staged.
    @Published private(set) var isDirty: Bool = false

    private let stores: [SaverSettingsStore]
    /// Any store answers for all of them; they are always staged together.
    private var reference: SaverSettingsStore { stores[0] }
    /// Set while the model is writing its own published values, so the
    /// `didSet` cascade does not stage each value separately.
    private var isRepopulating = false

    init(stores: [SaverSettingsStore]) {
        precondition(!stores.isEmpty, "the panel needs at least the screen it is drawn on")
        self.stores = stores
        let current = stores[0].effective
        source = current.braille.source
        dotSizeFraction = current.braille.dotSizeFraction
        cornerFraction = current.braille.cornerFraction
        frameRate = current.frameRate
        appearance = current.appearance
        isDirty = stores[0].isDirty
    }

    /// The values as the panel currently shows them.
    var staged: SaverSettings {
        SaverSettings(
            braille: BrailleSettings(source: source,
                                     dotSizeFraction: dotSizeFraction,
                                     cornerFraction: cornerFraction),
            frameRate: frameRate,
            appearance: appearance)
    }

    /// Commits to the domain. Stays open: tuning is iterative — commit a dot
    /// size, keep looking, nudge it again.
    ///
    /// The staged values are deliberately *not* cleared here. The store drops
    /// them when its own cross-process observation reports the domain has
    /// caught up, so the effective values never move and the render is never
    /// redrawn by an Accept.
    func accept() {
        SaverSettingsWriter.write(staged)
        isDirty = reference.isDirty
    }

    /// Throws away everything since the last Accept. Stays open.
    func discard() {
        for store in stores { store.discardStaged() }
        repopulate(from: reference.effective)
    }

    private func stageIfChanged() {
        guard !isRepopulating else { return }
        let values = staged
        for store in stores { store.stage(values) }
        isDirty = reference.isDirty
    }

    private func repopulate(from settings: SaverSettings) {
        isRepopulating = true
        source = settings.braille.source
        dotSizeFraction = settings.braille.dotSizeFraction
        cornerFraction = settings.braille.cornerFraction
        frameRate = settings.frameRate
        appearance = settings.appearance
        isRepopulating = false
        isDirty = reference.isDirty
    }
}

struct SettingsPanelView: View {

    @ObservedObject var model: SettingsPanelModel
    /// Closes the surface. Exit drops anything unsaved without asking, which
    /// is safe precisely because Discard is sitting next to it.
    var onExit: () -> Void
    /// Takes the panel away until the next input; the surface decides what
    /// counts as input and brings it back.
    var onHide: () -> Void
    /// A drag of the title row, as a delta in the window's coordinates. The
    /// panel cannot move itself: it is a subview whose frame the surface owns.
    var onDrag: (CGPoint) -> Void

    /// The sheet's width (#26: ~460 pt) and corner radius.
    static let width: CGFloat = 460
    static let cornerRadius: CGFloat = 14

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            titleRow
                .padding(.bottom, 16)
            appearance
            Divider().padding(.vertical, 14).allowsHitTesting(false)
            braille
            Divider().padding(.vertical, 14).allowsHitTesting(false)
            frameRate
            Divider().padding(.vertical, 14).allowsHitTesting(false)
            buttons
        }
        .padding(22)
        .frame(width: Self.width)
        // The drag handle is the floor of the whole sheet, under every
        // control: a press anywhere that is not a control — a label, a
        // caption, the padding — drags. It also keeps the sheet from ever
        // being empty to a hit test, which is what let a press on a label
        // fall through to the terminal view beneath and select cells there.
        .background(DragHandle(onDrag: onDrag))
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Self.cornerRadius))
    }

    /// Title and close glyph. The whole sheet is the drag region, so the
    /// handle glyph #26 drew at the left went: it announced a strip that no
    /// longer exists. Every text on the sheet is `allowsHitTesting(false)` —
    /// a label takes the hit otherwise, and a press on it would then go to
    /// nobody instead of the handle.
    private var titleRow: some View {
        HStack {
            Text("Screensaver Settings")
                .font(.title3.weight(.semibold))
                .allowsHitTesting(false)
            Spacer()
            Button(action: onExit) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Exit (Esc)")
        }
    }

    private var braille: some View {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 12) {
            GridRow {
                Text("Braille")
                    .gridColumnAlignment(.trailing)
                    .allowsHitTesting(false)
                Picker("Braille", selection: $model.source) {
                    ForEach(BrailleSource.allCases, id: \.self) { source in
                        Text(Self.name(for: source)).tag(source)
                    }
                }
                .labelsHidden()
                .frame(width: 220)
            }
            // Both fractions are disabled for a font source: they drive the
            // renderer's own dot drawing, which a face turns off entirely.
            GridRow {
                Text("Dot size")
                    .allowsHitTesting(false)
                fraction($model.dotSizeFraction, in: BrailleSettings.dotSizeFractionRange)
            }
            GridRow {
                Text("Corner")
                    .allowsHitTesting(false)
                fraction($model.cornerFraction, in: BrailleSettings.cornerFractionRange)
            }
        }
    }

    private var appearance: some View {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 12) {
            GridRow {
                Text("Theme")
                    .gridColumnAlignment(.trailing)
                    .allowsHitTesting(false)
                Picker("Theme", selection: $model.appearance.theme) {
                    ForEach(SaverTheme.allCases) { theme in
                        Text(theme.name).tag(theme)
                    }
                }
                .labelsHidden()
                .frame(width: 334, alignment: .leading)
            }
            GridRow {
                Text("Variant").allowsHitTesting(false)
                Picker("Variant", selection: variantSelection) {
                    ForEach(model.appearance.theme.variants) { variant in
                        Text("\(variant.id) · \(variant.name)").tag(variant.id)
                    }
                }
                .labelsHidden()
                .frame(width: 334, alignment: .leading)
            }
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                    .allowsHitTesting(false)
                HStack(spacing: 10) {
                    HStack(spacing: 0) {
                        ForEach(model.appearance.variant.palette.split(separator: ","), id: \.self) { hex in
                            Self.swatch(String(hex))
                        }
                    }
                    .frame(width: 92, height: 8)
                    .clipShape(RoundedRectangle(cornerRadius: 2))
                    Text(model.appearance.variantID == model.appearance.theme.recommendedVariantID
                         ? "Original selection" : "Alternative")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .allowsHitTesting(false)
            }
            GridRow {
                Text("Border").allowsHitTesting(false)
                Picker("Border", selection: $model.appearance.border) {
                    Text(model.appearance.variant.border == .simple ? "Theme (Simple)" : "Theme (Glow)")
                        .tag(BorderChoice.themeDefault)
                    Text("Simple").tag(BorderChoice.simple)
                    Text("Glow").tag(BorderChoice.glow)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
    }

    private var variantSelection: Binding<String> {
        Binding(get: { model.appearance.variantID },
                set: { model.appearance.selectVariant($0) })
    }

    private static func swatch(_ hex: String) -> Color {
        let rgb = UInt32(hex.dropFirst(), radix: 16) ?? 0
        return Color(.sRGB, red: Double((rgb >> 16) & 255) / 255,
                     green: Double((rgb >> 8) & 255) / 255,
                     blue: Double(rgb & 255) / 255, opacity: 1)
    }

    private func fraction(_ value: Binding<CGFloat>,
                          in range: ClosedRange<CGFloat>) -> some View {
        HStack {
            Slider(value: value, in: range)
                .disabled(model.source != .procedural)
            Text(String(format: "%.2f", value.wrappedValue))
                .font(.caption.monospacedDigit())
                .frame(width: 36, alignment: .trailing)
                .allowsHitTesting(false)
        }
    }

    /// The frame rate as a switch. The cost is stated because this is a
    /// power control, not a taste one: 60 fps is roughly a full core against
    /// 30's half, continuously, for as long as the saver is up (#24). The
    /// wording is #26's.
    private var frameRate: some View {
        Toggle(isOn: smoothMotion) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Smooth motion")
                Text("60 fps. Uses about a full CPU core the whole time the saver is up; off, 30 fps uses about half.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // The switch is the control; its label drags like any other text.
            .allowsHitTesting(false)
        }
        .toggleStyle(.switch)
    }

    private var smoothMotion: Binding<Bool> {
        Binding(get: { model.frameRate == .sixty },
                set: { model.frameRate = $0 ? .sixty : .thirty })
    }

    private var buttons: some View {
        HStack {
            Button("Hide", action: onHide)
            Text("until the next input")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .allowsHitTesting(false)
            Spacer()
            Button("Discard") { model.discard() }
                .disabled(!model.isDirty)
            Button("Accept") { model.accept() }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(!model.isDirty)
        }
    }

    private static func name(for source: BrailleSource) -> String {
        switch source {
        case .procedural: return "Drawn"
        case .juliaMonoBold: return "JuliaMono Bold"
        case .jetBrainsMonoNerdFontMono: return "JetBrainsMono NFM"
        }
    }
}

// MARK: - Dragging

/// The view a drag starts in: the floor of the sheet, under every control.
/// An AppKit view rather than a SwiftUI gesture, because the thing being
/// moved is the hosting view the gesture would be measured in: its
/// coordinate space moves with every step of the drag, where the window's
/// does not.
private struct DragHandle: NSViewRepresentable {
    var onDrag: (CGPoint) -> Void

    func makeNSView(context: Context) -> DragHandleView {
        let view = DragHandleView()
        view.onDrag = onDrag
        return view
    }

    func updateNSView(_ view: DragHandleView, context: Context) {
        view.onDrag = onDrag
    }
}

private final class DragHandleView: NSView {
    var onDrag: ((CGPoint) -> Void)?
    private var last: NSPoint = .zero

    // No cursor of its own: the surface's windows manage no cursor rects,
    // so the arrow holds everywhere, through a drag included — a hand for
    // the duration flickered.
    override func mouseDown(with event: NSEvent) {
        last = event.locationInWindow
    }

    override func mouseDragged(with event: NSEvent) {
        let now = event.locationInWindow
        onDrag?(CGPoint(x: now.x - last.x, y: now.y - last.y))
        last = now
    }
}

/// The hosting view the surface positions. A press the SwiftUI hierarchy
/// answers nobody for — and it does answer nobody for some of its own
/// empty space — goes to the drag handle rather than falling through to the
/// terminal view beneath, which would select cells there.
final class SettingsPanelHostingView: NSHostingView<SettingsPanelView> {
    override func hitTest(_ point: NSPoint) -> NSView? {
        if let hit = super.hitTest(point) { return hit }
        guard let superview, bounds.contains(convert(point, from: superview)) else { return nil }
        return dragHandle ?? self
    }

    private var dragHandle: NSView? {
        func find(in view: NSView) -> NSView? {
            if view is DragHandleView { return view }
            for sub in view.subviews { if let v = find(in: sub) { return v } }
            return nil
        }
        return find(in: self)
    }
}

#endif
