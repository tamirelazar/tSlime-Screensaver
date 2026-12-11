// All 48 branches from prototype/themes/round-{2,3}.json in the themes
// worktree. The original selections remain each theme's recommended variant.
// Shared by the host and extension; no runtime dependency on the viewer.

import Foundation
import AppKit

enum ThemeBorder: String {
    case simple = "frame"
    case glow
}

enum BorderChoice: String, CaseIterable {
    case themeDefault
    case simple
    case glow
}

struct ThemeVariant: Identifiable {
    let id: String
    let name: String
    let palette: String
    let inner: String
    let outer: String
    let accent: String
    let border: ThemeBorder
}

enum SaverTheme: String, CaseIterable, Identifiable {
    case studio = "studio"
    case bacon = "bacon"
    case monet = "monet"
    case gauguin = "gauguin"
    case nocturne = "nocturne"
    case afterimage = "afterimage"
    case estuaryGlass = "estuary-glass"
    case pollenAtDusk = "pollen-at-dusk"
    case oxidation = "oxidation"
    case porcelainDusk = "porcelain-dusk"
    case vermilionGrove = "vermilion-grove"
    case graphiteOpal = "graphite-opal"

    static let `default` = SaverTheme.studio
    var id: String { rawValue }

    var name: String {
        switch self {
        case .studio: return "Studio · Fern and lichen"
        case .bacon: return "Bacon · Velvet and bone"
        case .monet: return "Monet · Rouen after rain"
        case .gauguin: return "Gauguin · Cobalt and bitter orange"
        case .nocturne: return "Nocturne · Ultraviolet tide"
        case .afterimage: return "Afterimage"
        case .estuaryGlass: return "Estuary glass"
        case .pollenAtDusk: return "Pollen at dusk"
        case .oxidation: return "Oxidation"
        case .porcelainDusk: return "Porcelain dusk"
        case .vermilionGrove: return "Vermilion grove"
        case .graphiteOpal: return "Graphite opal"
        }
    }

    var recommendedVariantID: String {
        switch self {
        case .studio: return "S2"
        case .bacon: return "B2"
        case .monet: return "M2"
        case .gauguin: return "G1"
        case .nocturne: return "N1"
        case .afterimage: return "A2"
        case .estuaryGlass: return "E2"
        case .pollenAtDusk: return "P1"
        case .oxidation: return "O3"
        case .porcelainDusk: return "L2"
        case .vermilionGrove: return "V2"
        case .graphiteOpal: return "C3"
        }
    }

    /// A missing, removed or other theme's variant resolves to the original
    /// selection. This also migrates settings saved before variants existed.
    func variant(id: String?) -> ThemeVariant {
        let choices = variants
        return choices.first { $0.id == id }
            ?? choices.first { $0.id == recommendedVariantID }!
    }

    var variants: [ThemeVariant] {
        switch self {
        case .studio:
            return [
                ThemeVariant(id: "S1", name: "Silver fern",
                    palette: "#23544b,#2c7360,#3a9371,#5fab80,#82c38f,#9dcd97,#b6d6a1,#cde0ae,#dde6bc,#ebeccd,#f5f3e0",
                    inner: "2d2e2d", outer: "282a2a", accent: "4c5750", border: .simple),
                ThemeVariant(id: "S2", name: "Young leaf",
                    palette: "#2a5254,#307262,#519160,#68ac63,#86c660,#a2cf66,#bcd86e,#d5e279,#e5e697,#f0ecb6,#f9f3d4",
                    inner: "2d2e2d", outer: "282a2a", accent: "4d5649", border: .simple),
                ThemeVariant(id: "S3", name: "Lichen gold",
                    palette: "#2a5349,#407157,#5f8e60,#85a55e,#b3b959,#c7c362,#dccd6b,#f0d777,#f6df98,#fae8b7,#fdf1d4",
                    inner: "2d2e2d", outer: "282a2a", accent: "535449", border: .simple),
                ThemeVariant(id: "S4", name: "Forest glass",
                    palette: "#2d4e69,#246f86,#0d9298,#2baea1,#52caa5,#7ad3ad,#9adcb8,#b6e5c5,#cdeacb,#e0efd5,#eff5e2",
                    inner: "2d2e2d", outer: "282a2a", accent: "455553", border: .simple),
            ]
        case .bacon:
            return [
                ThemeVariant(id: "B1", name: "Sanguine velvet",
                    palette: "#6b3b53,#954d65,#c16072,#d38184,#e3a19b,#e7b3a5,#ebc4b3,#eed5c5,#f1dfcf,#f4e8da,#f8f1e6",
                    inner: "302c31", outer: "2a282c", accent: "58494d", border: .simple),
                ThemeVariant(id: "B2", name: "Violet bone",
                    palette: "#593f74,#7e5490,#a66aa9,#c287a5,#d2a8ad,#dab8b3,#dfc8be,#e5d5c9,#ebdfd2,#f1e8dc,#f7f1e6",
                    inner: "302c31", outer: "2a282c", accent: "514858", border: .simple),
                ThemeVariant(id: "B3", name: "Raw linen",
                    palette: "#61434e,#855a60,#a9736e,#c28d7c,#daa88d,#e0b89a,#e7c7aa,#eed7bb,#f0e0c8,#f3e9d6,#f6f2e5",
                    inner: "302c31", outer: "2a282c", accent: "564d49", border: .simple),
                ThemeVariant(id: "B4", name: "Cadmium trace",
                    palette: "#633f5f,#8f5072,#be6279,#e47a6d,#f3976e,#efb187,#ebc4a1,#ead3b7,#eae0cf,#f0e9dc,#f6f1e8",
                    inner: "302c31", outer: "2a282c", accent: "5a4d45", border: .simple),
            ]
        case .monet:
            return [
                ThemeVariant(id: "M1", name: "Rose dawn",
                    palette: "#454b69,#6a5f8c,#9872a8,#be86b2,#e39cb7,#efabaf,#f5bcad,#f8ceb2,#f8dabe,#f8e6cc,#faf1dc",
                    inner: "2d2d33", outer: "292a30", accent: "57505b", border: .simple),
                ThemeVariant(id: "M2", name: "Late sun",
                    palette: "#4a486d,#755d8b,#a5709d,#cf8593,#e99e88,#f3af88,#fac18c,#fcd099,#fadcad,#fae7c2,#fbf1d8",
                    inner: "2d2d33", outer: "292a30", accent: "5c534b", border: .simple),
                ThemeVariant(id: "M3", name: "Wet stone",
                    palette: "#3f4e66,#5f6786,#8282a7,#a798b3,#c4b1bf,#dabbc0,#ebc8bd,#f1d5c0,#f3dfc9,#f6e8d4,#f9f1df",
                    inner: "2d2d33", outer: "292a30", accent: "50555a", border: .simple),
                ThemeVariant(id: "M4", name: "Winter lilac",
                    palette: "#3c4c71,#596398,#7d7ac0,#9f8fd2,#c1a6e3,#d8b3df,#e8c3dd,#f4d0db,#fadad8,#fbe5da,#fbf0e2",
                    inner: "2d2d33", outer: "292a30", accent: "53515d", border: .simple),
            ]
        case .gauguin:
            return [
                ThemeVariant(id: "G1", name: "Bitter orange",
                    palette: "#364789,#4561b4,#537de2,#9a8fcd,#d29abe,#ffaa79,#ffbd7e,#ffd085,#fbdf9d,#f9eab7,#f9f3d1",
                    inner: "2c2e32", outer: "282a2d", accent: "4d505a", border: .simple),
                ThemeVariant(id: "G2", name: "Ochre chord",
                    palette: "#3b4a7b,#5063a5,#657dd1,#9a92bd,#c6a2b4,#e5b884,#eac78e,#efd69a,#f2e2ac,#f4ebc0,#f8f3d5",
                    inner: "2c2e32", outer: "282a2d", accent: "535249", border: .simple),
                ThemeVariant(id: "G3", name: "Violet citrus",
                    palette: "#484188,#6b55ae,#9369d4,#bd82b8,#e494a0,#ffab63,#ffbf64,#fad372,#f7e290,#f7ebb1,#f8f3d1",
                    inner: "2c2e32", outer: "282a2d", accent: "56505a", border: .simple),
                ThemeVariant(id: "G4", name: "Vermilion fruit",
                    palette: "#304a86,#5460ab,#7c75d0,#b188bd,#d59ab3,#fea69f,#ffb9a7,#ffcbb4,#ffdac0,#fee5cb,#fdf0dc",
                    inner: "2c2e32", outer: "282a2d", accent: "575052", border: .simple),
            ]
        case .nocturne:
            return [
                ThemeVariant(id: "N1", name: "Ion blue",
                    palette: "#4b487f,#5d5eb7,#6976f3,#53a0ff,#54c4ff,#63d3f9,#7fe0f3,#9eeaee,#b7f0ef,#cff5f2,#e6faf7",
                    inner: "292c34", outer: "252931", accent: "424a69", border: .glow),
                ThemeVariant(id: "N2", name: "Blacklight",
                    palette: "#59417e,#7b53ac,#a064db,#9e8bf8,#a2b2ff,#9cc6ff,#9cd7ff,#a2e7fd,#b8eff9,#cff5f7,#e5faf8",
                    inner: "292c34", outer: "252931", accent: "514268", border: .glow),
                ThemeVariant(id: "N3", name: "Arctic arc",
                    palette: "#3f4d7c,#3c6ca7,#1a8fcf,#1cafd6,#46ccda,#6ad7d9,#8ae1d9,#a8ebdc,#bef0e1,#d3f6e8,#e7fbf1",
                    inner: "292c34", outer: "252931", accent: "3f5661", border: .glow),
                ThemeVariant(id: "N4", name: "Indigo current",
                    palette: "#4b487f,#5d60b0,#6c7ae5,#7e99f1,#96b6fb,#a2c4fc,#b1d2fc,#c3defb,#cde8fb,#dbf0fb,#eaf8fd",
                    inner: "292c34", outer: "252931", accent: "464e64", border: .glow),
            ]
        case .afterimage:
            return [
                ThemeVariant(id: "A1", name: "Clay",
                    palette: "#474253,#68526b,#8f617b,#b06e7d,#cf7e78,#e09279,#e6a789,#ecbc9c,#eeccaf,#f1dbc3,#f5e9d9",
                    inner: "292c31", outer: "26282d", accent: "444047", border: .simple),
                ThemeVariant(id: "A2", name: "Coral hinge",
                    palette: "#4c425f,#70517e,#9b5e96,#cc6b8d,#f58173,#f9987e,#fbae8e,#fbc29f,#f8d2b1,#f6e0c7,#f6edde",
                    inner: "292c31", outer: "26282d", accent: "464148", border: .simple),
                ThemeVariant(id: "A3", name: "Carmine",
                    palette: "#4e415e,#7a4979,#af4d80,#d25b81,#f56b7c,#f98685,#faa094,#fab8a8,#facbb4,#f9dcc7,#faecdd",
                    inner: "292c31", outer: "26282d", accent: "464148", border: .simple),
                ThemeVariant(id: "A4", name: "Bleached flesh",
                    palette: "#4b435a,#6c5978,#917093,#bc849b,#e29c9b,#e7aea5,#eac0b3,#ecd1c5,#efdcce,#f2e7da,#f6f1e7",
                    inner: "292c31", outer: "26282d", accent: "464148", border: .simple),
            ]
        case .estuaryGlass:
            return [
                ThemeVariant(id: "E1", name: "Cobalt water",
                    palette: "#414468,#475f94,#3c7ebe,#3797ca,#3db0d3,#56c4d6,#76d3d8,#96e1dc,#b5e9db,#d1efe0,#e9f6eb",
                    inner: "282e32", outer: "252b2e", accent: "3f4d51", border: .glow),
                ThemeVariant(id: "E2", name: "Eelgrass jade",
                    palette: "#404663,#43628a,#3383ad,#2ba4b0,#57c0a7,#7acda6,#9ad8a8,#b9e0ad,#d3e5b8,#e7ebc9,#f6f3de",
                    inner: "282e32", outer: "252b2e", accent: "3f4d49", border: .glow),
                ThemeVariant(id: "E3", name: "Silver fog",
                    palette: "#404a61,#4b6785,#5188a7,#669fb4,#80b7c1,#98c9cb,#add6d3,#c3e3db,#d3e9db,#e4eede,#f2f3e5",
                    inner: "282e32", outer: "252b2e", accent: "424d50", border: .glow),
                ThemeVariant(id: "E4", name: "Rose reflection",
                    palette: "#3f4565,#40638a,#3284a8,#49a1ab,#73bbac,#9ac1b8,#bcc7c4,#c9d1e3,#f6d3df,#f9e2db,#f6f1e9",
                    inner: "282e32", outer: "252b2e", accent: "424b4e", border: .glow),
            ]
        case .pollenAtDusk:
            return [
                ThemeVariant(id: "P1", name: "Early saffron",
                    palette: "#50405c,#825376,#b76673,#da8451,#e4a440,#eab748,#efca55,#f1d57a,#f4df9a,#f7e9b8,#faf2d4",
                    inner: "2d2b32", outer: "29272d", accent: "514a40", border: .simple),
                ThemeVariant(id: "P2", name: "Late harvest",
                    palette: "#4c4161,#6a517f,#8b629c,#b570a0,#d8858a,#eb9d7b,#f8b372,#fdcc6e,#fbda91,#fae7b1,#fbf2d0",
                    inner: "2d2b32", outer: "29272d", accent: "4b454b", border: .simple),
                ThemeVariant(id: "P3", name: "Acid pollen",
                    palette: "#47445f,#695a70,#897381,#c08570,#c4b34b,#cec34c,#d7d44e,#dfe067,#e7e78d,#efeeaf,#f5f4d0",
                    inner: "2d2b32", outer: "29272d", accent: "484b40", border: .simple),
                ThemeVariant(id: "P4", name: "Apricot dust",
                    palette: "#514059,#7d5067,#a96464,#cb7c64,#e89960,#f0a96d,#f8b97b,#ffc98b,#fdd8a2,#fbe5bb,#fcf1d4",
                    inner: "2d2b32", outer: "29272d", accent: "514741", border: .simple),
            ]
        case .oxidation:
            return [
                ThemeVariant(id: "O1", name: "Patina balance",
                    palette: "#623c36,#845142,#a7694c,#a68a73,#a9a585,#7fc6a7,#91d3b1,#a4e1bb,#bdeac5,#d7f0d2,#ecf6e4",
                    inner: "2b2e2e", outer: "272a2b", accent: "474d46", border: .simple),
                ThemeVariant(id: "O2", name: "Copper memory",
                    palette: "#603d3c,#8c4e44,#b86243,#cd7f56,#e29c6c,#d4b28f,#cac3b7,#cbd4b3,#b0ebca,#d1f0d4,#ebf6e5",
                    inner: "2b2e2e", outer: "272a2b", accent: "4d4841", border: .simple),
                ThemeVariant(id: "O3", name: "Verdigris",
                    palette: "#623c39,#845648,#95765e,#999589,#8cb78a,#70d0ae,#8bdbb7,#a3e6c1,#c0ebc8,#d9f0d3,#ecf6e4",
                    inner: "2b2e2e", outer: "272a2b", accent: "424d48", border: .simple),
                ThemeVariant(id: "O4", name: "Chalk deposit",
                    palette: "#603d3a,#82554b,#a46e5b,#ad9179,#b7b0a3,#bcc5ae,#b7dbca,#c6e1ce,#d5e7d4,#e3eddb,#f0f4e5",
                    inner: "2b2e2e", outer: "272a2b", accent: "484c47", border: .simple),
            ]
        case .porcelainDusk:
            return [
                ThemeVariant(id: "L1", name: "Periwinkle",
                    palette: "#41486b,#575e95,#7074c0,#8789d0,#9f9fe0,#b5b1ea,#c9c1ec,#dbd2ef,#f0d9e5,#f7e4e1,#f7f1e9",
                    inner: "302e2e", outer: "2b2a2b", accent: "48484e", border: .simple),
                ThemeVariant(id: "L2", name: "Lilac glaze",
                    palette: "#43466d,#645a97,#8c6dbf,#a681cd,#c195db,#d7a7e1,#e8b8de,#f3cae0,#fbd5d9,#fbe3db,#faf0e7",
                    inner: "302e2e", outer: "2b2a2b", accent: "4c464f", border: .simple),
                ThemeVariant(id: "L3", name: "Blue chalk",
                    palette: "#3c4a69,#4e648e,#6081b6,#7797c7,#8faed8,#a5c1e3,#b8cfe8,#ccddec,#d5e5ee,#dfedf0,#ebf4f4",
                    inner: "302e2e", outer: "2b2a2b", accent: "444b50", border: .simple),
                ThemeVariant(id: "L4", name: "Pearl blush",
                    palette: "#414868,#645d8b,#8d72ac,#b588b7,#daa0c0,#e8afbe,#f3bfbf,#fad0c5,#f9dbcd,#f9e6d9,#f9f0e7",
                    inner: "302e2e", outer: "2b2a2b", accent: "4e474c", border: .simple),
            ]
        case .vermilionGrove:
            return [
                ThemeVariant(id: "V1", name: "Red earth",
                    palette: "#723632,#a04737,#b6683c,#af8f64,#acb151,#a4cb60,#c1d569,#dddf75,#eae594,#f4ebb3,#fbf2d2",
                    inner: "2d302c", outer: "292c29", accent: "494e3f", border: .simple),
                ThemeVariant(id: "V2", name: "Green canopy",
                    palette: "#6b3b33,#7f6347,#7d8a42,#64ac64,#73bf6c,#84d273,#a9d976,#c9e17f,#e1e795,#efecb4,#f9f3d4",
                    inner: "2d302c", outer: "292c29", accent: "454f40", border: .simple),
                ThemeVariant(id: "V3", name: "Ultramarine shade",
                    palette: "#3c447d,#40609f,#3c7ebe,#5a9caa,#6eb6a6,#7dd281,#a5da7f,#c8e182,#e1e795,#efecb4,#f9f3d4",
                    inner: "2d302c", outer: "292c29", accent: "414f48", border: .simple),
                ThemeVariant(id: "V4", name: "Ochre grove",
                    palette: "#63403a,#805945,#9a7550,#aa925a,#b1b36f,#bcc17a,#c7cf84,#d2dd8f,#e2e3a6,#efeabf,#f9f2d8",
                    inner: "2d302c", outer: "292c29", accent: "4d4d41", border: .simple),
            ]
        case .graphiteOpal:
            return [
                ThemeVariant(id: "C1", name: "Silver current",
                    palette: "#454e5b,#596877,#6e8393,#7f99a6,#92afb9,#a4c2c6,#b5d0cf,#c7ddd8,#d5e5dd,#e3ece4,#eff3ed",
                    inner: "2e3032", outer: "292b2d", accent: "484d50", border: .simple),
                ThemeVariant(id: "C2", name: "Warm ash",
                    palette: "#574851,#765f64,#947976,#aa8d84,#bea393,#cdb7a2,#d7c6b2,#e2d6c2,#e8dfce,#efe8da,#f6f2e6",
                    inner: "2e3032", outer: "292b2d", accent: "504b46", border: .simple),
                ThemeVariant(id: "C3", name: "Opal seam",
                    palette: "#474d5e,#57677f,#65849f,#78a0a9,#9ab9b2,#b5c1ba,#c7cdbd,#edd3b0,#efdec1,#f1e8d3,#f5f2e5",
                    inner: "2e3032", outer: "292b2d", accent: "484e4e", border: .simple),
                ThemeVariant(id: "C4", name: "Mineral whisper",
                    palette: "#474d5e,#53697e,#5c8899,#61a6a6,#7bc3a4,#94cda7,#add8ad,#c4e2b4,#d8e7c0,#e8edcf,#f4f3e0",
                    inner: "2e3032", outer: "292b2d", accent: "464f4a", border: .simple),
            ]
        }
    }
}

/// Store theme, variant and border together so a reader never sees a partial
/// appearance during Accept. Variant IDs are always valid for their theme.
struct ThemeAppearance: Equatable {
    var theme: SaverTheme {
        didSet {
            if theme != oldValue { variantID = theme.recommendedVariantID }
        }
    }
    private(set) var variantID: String
    var border: BorderChoice

    static let `default` = ThemeAppearance()
    static let key = "themeAppearance"

    init(theme: SaverTheme = .default, variantID: String? = nil, border: BorderChoice = .themeDefault) {
        self.theme = theme
        self.variantID = theme.variant(id: variantID).id
        self.border = border
    }

    init(reading defaults: UserDefaults) {
        let value = defaults.dictionary(forKey: Self.key)
        self.init(theme: (value?["theme"] as? String).flatMap(SaverTheme.init(rawValue:)) ?? .default,
                  variantID: value?["variant"] as? String,
                  border: (value?["border"] as? String).flatMap(BorderChoice.init(rawValue:)) ?? .themeDefault)
    }

    mutating func selectVariant(_ id: String) {
        variantID = theme.variant(id: id).id
    }

    var variant: ThemeVariant { theme.variant(id: variantID) }

    var storedValue: [String: String] {
        ["theme": theme.rawValue, "variant": variantID, "border": border.rawValue]
    }

    var resolvedBorder: ThemeBorder {
        switch border {
        case .themeDefault: return variant.border
        case .simple: return .simple
        case .glow: return .glow
        }
    }

    /// Simple frames always finish their cell backgrounds at the visible rule.
    /// This is part of the frame's appearance, not a separately saved setting.
    var simpleFrameOuterBackground: NSColor? {
        guard resolvedBorder == .simple else { return nil }
        let rgb = UInt32(variant.outer, radix: 16) ?? 0
        return NSColor(srgbRed: CGFloat((rgb >> 16) & 0xff) / 255,
                       green: CGFloat((rgb >> 8) & 0xff) / 255,
                       blue: CGFloat(rgb & 0xff) / 255, alpha: 1)
    }

    var arguments: [String] {
        let design = variant
        return ["--preset", "organic", "--palette", design.palette,
                "--bg-color-inner", design.inner, "--bg-color-outer", design.outer,
                "--accent-color", design.accent, "--window-frame", resolvedBorder.rawValue]
    }
}
