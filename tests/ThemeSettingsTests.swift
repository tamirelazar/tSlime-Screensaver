// Compiled against the same SwiftTerm module as the app by test-theme-settings.sh.
import Foundation

@main
struct ThemeSettingsTests {
    @MainActor
    static func main() throws {
        let domain = "net.aerialscreensaver.ThemeSettingsTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: domain)!
        defer { defaults.removePersistentDomain(forName: domain) }
        func require(_ condition: @autoclosure () -> Bool, _ message: String) {
            guard condition() else { fatalError(message) }
        }
        func drain() { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }

        require(ThemeAppearance(reading: defaults) == .default, "Unconfigured installs need a usable theme")
        defaults.set(["theme": "removed-theme", "border": 42], forKey: ThemeAppearance.key)
        require(ThemeAppearance(reading: defaults) == .default, "Unknown/wrong-typed settings must fall back")
        defaults.set("wrong type", forKey: ThemeAppearance.key)
        require(ThemeAppearance(reading: defaults) == .default, "Wrong-typed group must fall back")
        defaults.removeObject(forKey: ThemeAppearance.key)

        defaults.set(["theme": "oxidation", "border": "glow"], forKey: ThemeAppearance.key)
        require(ThemeAppearance(reading: defaults) == ThemeAppearance(theme: .oxidation, variantID: "O3", border: .glow),
                "An older saved theme must keep its original selection and border")
        for invalid: Any in ["S1", "removed-variant", 42] {
            defaults.set(["theme": "oxidation", "variant": invalid], forKey: ThemeAppearance.key)
            require(ThemeAppearance(reading: defaults).variantID == "O3", "Invalid or other-theme variants fall back")
        }
        defaults.removeObject(forKey: ThemeAppearance.key)

        require(SaverTheme.allCases.count == 12, "All twelve selected candidates must be offered")
        let variants = SaverTheme.allCases.flatMap(\.variants)
        require(variants.count == 48 && Set(variants.map(\.id)).count == 48, "All 48 branches have distinct IDs")
        require(SaverTheme.allCases.filter { $0.variant(id: nil).border == .glow } == [.nocturne, .estuaryGlass],
                "Only the selected luminous frames default to glow")
        for theme in SaverTheme.allCases {
            require(theme.variants.count == 4, "Every theme must offer four variants")
            require(theme.variants.contains { $0.id == theme.recommendedVariantID }, "Original selection must exist")
            for variant in theme.variants {
                for border in BorderChoice.allCases {
                    let value = ThemeAppearance(theme: theme, variantID: variant.id, border: border)
                    defaults.set(value.storedValue, forKey: ThemeAppearance.key)
                    require(ThemeAppearance(reading: defaults) == value, "Theme, variant and border must round-trip together")
                    require(value.arguments.contains(variant.palette), "Launch arguments must use the selected variant")
                    if border == .simple { require(value.resolvedBorder == .simple, "Simple override") }
                    if border == .glow { require(value.resolvedBorder == .glow, "Glow override") }
                    require((value.simpleFrameOuterBackground != nil) == (value.resolvedBorder == .simple),
                            "Every Simple frame includes the exterior background treatment")
                    if let color = value.simpleFrameOuterBackground?.usingColorSpace(.sRGB) {
                        let rgb = UInt32(variant.outer, radix: 16)!
                        require(abs(color.redComponent - Double((rgb >> 16) & 0xff) / 255) < 0.0001
                                && abs(color.greenComponent - Double((rgb >> 8) & 0xff) / 255) < 0.0001
                                && abs(color.blueComponent - Double(rgb & 0xff) / 255) < 0.0001,
                                "Frame treatment must match this variant's outer background")
                    }
                }
            }
        }
        defaults.removeObject(forKey: ThemeAppearance.key)
        print("PASS: catalogue, border recommendations, persistence and invalid-value fallbacks")

        let store = SaverSettingsStore(defaults: defaults)
        store.startObserving()
        defer { store.stopObserving() }
        var processChanges = 0
        var brailleChanges = 0
        store.onProcessChange = { _ in processChanges += 1 }
        store.onBrailleChange = { _ in brailleChanges += 1 }
        var staged = store.effective
        staged.appearance.theme = .afterimage
        staged.frameRate = .thirty
        store.stage(staged)
        require(processChanges == 1 && brailleChanges == 0, "One process change for a combined edit")
        require(defaults.object(forKey: ThemeAppearance.key) == nil, "Preview must not save")
        require(store.isDirty && store.effective == staged, "Preview must apply immediately")
        store.stage(staged)
        require(processChanges == 1, "Repeated equal staging must be silent")
        staged.braille.dotSizeFraction = 0.51
        store.stage(staged)
        require(processChanges == 1 && brailleChanges == 1, "Braille edits must not restart the simulation")
        store.discardStaged()
        require(processChanges == 2 && brailleChanges == 2 && !store.isDirty,
                "Discard restores all settings with one process change")

        var appearanceOnly = store.effective
        appearanceOnly.appearance = ThemeAppearance(theme: .estuaryGlass, variantID: "E4", border: .simple)
        store.stage(appearanceOnly)
        let beforeAccept = processChanges
        defaults.set(appearanceOnly.appearance.storedValue, forKey: ThemeAppearance.key)
        drain()
        require(!store.isDirty && store.saved == appearanceOnly, "Saved values must clear the staged overlay")
        require(processChanges == beforeAccept, "Accept must not restart an already previewing simulation")
        defaults.set(ThemeAppearance(theme: .monet).storedValue, forKey: ThemeAppearance.key)
        drain()
        require(store.effective.appearance.theme == .monet && processChanges == beforeAccept + 1,
                "A saved theme change must reach a running reader")
        print("PASS: live staging, discard, observed saves and braille/process callback separation")

        let panel = SettingsPanelModel(stores: [store])
        let beforeVariant = processChanges
        panel.appearance.selectVariant("M4")
        require(store.effective.appearance.variantID == "M4" && processChanges == beforeVariant + 1,
                "Variant picker stages one immediate change")
        panel.appearance.theme = .bacon
        require(store.effective.appearance.variantID == "B2" && processChanges == beforeVariant + 2,
                "Theme picker resets to its own selection in one change")
        panel.discard()
        require(panel.appearance.theme == .monet && panel.appearance.variantID == "M2" && !panel.isDirty,
                "Discard restores theme and variant in the panel")
        print("PASS: panel variant selection, atomic theme switching and Discard")

        var launch = SaverProcessSettings(frameRate: .sixty, appearance: .default)
        let pinned = launch.arguments(frameRateOverride: .thirty)
        launch.frameRate = .thirty
        require(launch.arguments(frameRateOverride: .thirty) == pinned, "A thumbnail must ignore FPS-only changes")
        launch.appearance.theme = .nocturne
        require(launch.arguments(frameRateOverride: .thirty) != pinned, "A thumbnail must still follow theme changes")
        require(launch.arguments(frameRateOverride: .thirty).suffix(2) == ["--fps", "30"], "Thumbnail stays at 30 fps")
        print("PASS: pinned thumbnail keeps its rate while following theme changes")

        // Exercise the actual embedded renderer with every variant palette and
        // both frame styles. This catches unsupported CLI options and bad colors.
        let binary = CommandLine.arguments[1]
        for theme in SaverTheme.allCases {
            for variant in theme.variants {
                for border in [BorderChoice.simple, .glow] {
                    let process = Process()
                    process.executableURL = URL(fileURLWithPath: binary)
                    process.arguments = ThemeAppearance(theme: theme, variantID: variant.id, border: border).arguments
                        + ["--headless-ansi", "--cols", "40", "--rows", "20", "--steps", "2", "--seed", "7"]
                    process.standardOutput = FileHandle.nullDevice
                    try process.run()
                    process.waitUntilExit()
                    require(process.terminationStatus == 0, "Renderer rejected \(variant.id) / \(border)")
                }
            }
        }
        print("PASS: embedded tslime renders all 48 variants with both borders")
    }
}
