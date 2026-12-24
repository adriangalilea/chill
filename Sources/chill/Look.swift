import Ink
import SwiftUI

// How chill looks, said once over Ink's own: dune for what chill does, alpha
// the only other variable, mono for metadata only.

extension View {
    /// At the root of every surface. The popover takes `.flat`: it stands on
    /// the system's glass already, and the film's `ImageRenderer` draws none.
    func chillLook(_ material: InkMaterial = .glass) -> some View {
        inkTheme {
            $0.accent = Palette.dune
            $0.material = material
        }
    }
}

extension InkStyle {
    /// The popover's whole.
    static let popover = page.gap(.md)
    /// The canvas window's: its title bar is clear, so the top stands lower.
    static let canvas = popover.pad(.top, .md.times(1.5))

    /// Mono for metadata only: kickers, the status line, a foot's line.
    static let meta = label.face(.code).ink(.muted)
    /// The same, stepped back.
    static let note = meta.ink(.subtle)
    /// The same face for words drawn inside a `Canvas`, which colors each.
    static let axis = face(.code).size(.sm).weight(.medium)

    /// The button that fixes what is wrong: chill's own hue in its words.
    static let fix = button.ink(.tint)

    /// The groove the tabs stand in, a tab, and the dune plate under the one
    /// that runs. The plate is the rail's, since it slides between tabs.
    static let rail = fill(.quiet).edge(.hairline).radius(.lg).pad(.xs).gap(.xxs)
    static let tab = button.fill(.clear).radius(.md).ink(.muted)
        .hover(.fill(.hover).ink(.strong)).selected(.fill(.clear).edge(.clear).ink(.tint))
    static let plate = fill(.color(Palette.dune.opacity(0.22))).radius(.md)
    /// The shortcut's tip under a tab.
    static let tip = float.pad(.sm).gap(.sm).radius(.md)

    /// What the plot is drawn on.
    static let plot = fill(.quiet).radius(.md)
    /// A label on the plot, one line at rest and a card under the pointer: a
    /// plate of the window's own background, so dune over dune and ice over
    /// the lit heatmap keep their contrast.
    static func badge(open: Bool) -> InkStyle {
        fill(.color(Palette.plate(open ? 0.94 : 0.82))).radius(open ? .sm : .xs)
            .pad(.all, open ? .sm : .xs).gap(.sm)
    }
}

/// One hue per meaning, alpha the only other variable:
/// dune for what chill does, the curve, the fans, the
/// accent; heat for the die, ice when cool through ember to the alarm
/// red; a plain neutral for what Apple does, the cloud.
enum Palette {
    static let duneHex = "#cfc5b4"
    static let dune = Color(red: 0xCF / 255.0, green: 0xC5 / 255.0, blue: 0xB4 / 255.0)
    static let ice = Color(red: 0xA9 / 255.0, green: 0xC8 / 255.0, blue: 0xEC / 255.0)
    static let ember = Color(red: 0xFF / 255.0, green: 0x74 / 255.0, blue: 0x20 / 255.0)
    static let hot = Color(red: 0xFF / 255.0, green: 0x4F / 255.0, blue: 0x12 / 255.0)
    static let apple = Color.primary

    /// The window's own background, what a label on the plot stands on.
    static func plate(_ opacity: Double) -> Color {
        Color(nsColor: .windowBackgroundColor).opacity(opacity)
    }

    /// The die's color IS its temperature: ice at 45 °C and below, ember
    /// by 75 °C, red at 100 °C, blended in between. Mixed on the
    /// components as numbers: this runs per stretch of the afterglow on
    /// every tick, and going through NSColor to read a Color's
    /// components was a color-space conversion each time.
    static func heat(_ celsius: Double) -> Color {
        typealias RGB = (r: Double, g: Double, b: Double)
        let iceRGB: RGB = (0xA9 / 255.0, 0xC8 / 255.0, 0xEC / 255.0)
        let emberRGB: RGB = (0xFF / 255.0, 0x74 / 255.0, 0x20 / 255.0)
        let hotRGB: RGB = (0xFF / 255.0, 0x4F / 255.0, 0x12 / 255.0)
        func mix(_ a: RGB, _ b: RGB, _ t: Double) -> Color {
            Color(
                red: a.r + (b.r - a.r) * t, green: a.g + (b.g - a.g) * t,
                blue: a.b + (b.b - a.b) * t)
        }
        switch celsius {
        case ..<45: return ice
        case ..<75: return mix(iceRGB, emberRGB, (celsius - 45) / 30)
        case ..<100: return mix(emberRGB, hotRGB, (celsius - 75) / 25)
        default: return hot
        }
    }

    /// The same ramp laid across the plot, the heatmap the die reveals.
    static let heatGradient = Gradient(stops: [
        .init(color: ice, location: 0),
        .init(color: ice, location: PlotGeometry.unit(45)),
        .init(color: ember, location: PlotGeometry.unit(75)),
        .init(color: hot, location: PlotGeometry.unit(100)),
        .init(color: hot, location: 1),
    ])
}

extension Locale {
    /// The figures every surface prints, the CLI's: `2400 rpm` in any
    /// locale. SwiftUI's `Text` would group them by the system's
    /// (`2.400 rpm` in Spanish, a decimal to most readers).
    static let figures = Locale(identifier: "en_US_POSIX")
}
