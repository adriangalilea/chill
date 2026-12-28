import AppInstallations
import AppKit
import ChillKit
import Ink
import Keymap
import SwiftUI

extension InkMenuBarItem {
    /// chill's: the effect glyph, a left click that opens the popover that
    /// IS the product (the tab rail, the plot, the tab's foot, and whatever
    /// fixes a missing daemon first), a right click that drops the app menu.
    static func chill(_ model: Model) -> InkMenuBarItem {
        InkMenuBarItem(
            press: .panel(
                PopoverView(model: model).chillLook(.flat).environment(\.locale, .figures)),
            secondary: .menu { AppMenu(model: model) },
            shown: { shown in
                log.info(
                    "popover \(shown ? "opened" : "closed", privacy: .public); \(model.statusLine, privacy: .public)"
                )
                model.popoverShown = shown
            }
        ) {
            let glyph = Glyph(model.link)
            return Face(glyph, tip: model.statusLine) { glyph.image(on: $0) }
        }
    }
}

/// What the popover is not for: the app itself. Version and daemon (and a
/// newer version when the update check has seen one, a press copying the
/// command that upgrades it), the lab, the one shortcut (shown with its live
/// combo, remapped in its panel), start at login, the daily update check,
/// about, quit.
struct AppMenu: View {
    let model: Model

    var body: some View {
        // One line while the daemon answers (the handshake makes both versions
        // the same one); the daemon's trouble gets its own line.
        if case .live? = model.link {
            Text(verbatim: "chill \(Wire.version) · daemon pid \(model.hello?.pid ?? 0)")
        } else {
            Text(verbatim: "chill \(Wire.version)")
            Text(model.daemonLine)
        }
        if let line = model.upgradeLine {
            Button(line) { model.upgrade() }
        }
        Divider()
        Button(ChillAction.canvas.spec.title) { model.perform(.canvas) }
        Divider()
        Button("shortcut · \(model.store.displayPrimary(for: .toggle))") { model.showKeys = true }
        Toggle(
            "start at login",
            isOn: Binding(
                get: { AppInstallation.Job.loginItem.state == .running },
                set: { _ in model.toggleLogin() }))
        Toggle(
            "check for updates daily",
            isOn: Binding(
                get: { model.config.updates.isOn }, set: { _ in model.toggleUpdateCheck() }))
        Button("about") { model.showAbout = true }
        Divider()
        Button("quit") { model.perform(.quit) }.keyboardShortcut("q")
    }
}

/// The popover. Tabs across the top ARE the intents: `apple`, `chill`
/// (the built-in curve and its knob), one per custom curve, `+` beside
/// the rail for a new one; picking a tab sends it, the selected tab is
/// what the daemon runs; the tab the toggle would press wears the key
/// mark that says the shortcut. Under them the fixer when no daemon
/// answers, the tab's plot, and a foot of one height whose explanatory
/// line gives way to the aside (why the fans are not chill's, who holds
/// them) while there is one: the popover never resizes for it.
struct PopoverView: View {
    let model: Model
    @Environment(\.inkLook) private var look

    var body: some View {
        InkStack(.popover) {
            Tabs(model: model)
            Fixer(model: model)
            // The plot only while the popover is up (`popoverShown`):
            // hidden, its animations and Canvas would keep drawing at the
            // display's rate. Its space is held so the layout is the same
            // the instant it appears.
            ZStack {
                if model.popoverShown {
                    Plot(model: model, curve: plotted, editable: editable)
                }
            }
            .frame(height: 200)
            .onChange(of: model.tab, initial: true) { _, tab in
                if case .custom(let name) = tab { model.cursor = name }
            }
            // The foot is the same height on every tab, so the popover
            // never resizes and the plot never moves: the knobs' height,
            // with the other tabs' content or nothing in that space.
            ZStack(alignment: .topLeading) {
                switch model.tab {
                case .apple:
                    Foot(model: model, first: vetoNote, second: model.partsLine)
                        .transition(.opacity)
                case .gust:
                    Foot(model: model, first: gustLine + vetoNote, second: model.partsLine)
                        .transition(.opacity)
                case .tuned:
                    Knobs(model: model).transition(.opacity)
                case .custom:
                    InkInline(.gap(.sm)) {
                        AsideOr(
                            model: model,
                            fallback:
                                "press the line to add a point and drag it · right-click removes one",
                            lines: 2
                        )
                        .frame(maxWidth: .infinity, alignment: .leading)
                        KeyedButton(model: model, action: .deleteCurve, label: "trash")
                    }
                    .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .frame(height: PopoverView.footRow * 2 + look.theme.points(.sm))
        }
        .frame(width: 460)
        .animation(.inkSettle, value: model.tab)
    }

    /// One line of the foot, which holds two and the gap between them.
    static let footRow: CGFloat = 16

    /// A CLI boost's own clock, from the daemon's intent.
    private var gustLine: String {
        if case .boost(let until)? = model.state?.intent {
            return "boost from the cli · \(Status.remaining(until)) left, then apple · "
        }
        return ""
    }

    /// A veto in force is the one thing worth saying on any tab.
    private var vetoNote: String {
        guard let vetoes = model.state?.vetoes, !vetoes.isEmpty else { return "" }
        return "vetoed: " + vetoes.map(\.rawValue).joined(separator: ", ")
            + " · apple holds the fans"
    }

    /// What the plot draws for the tab: nothing over Apple's cloud, the
    /// built-in curve, the custom curve, or the ceiling during a gust.
    private var plotted: Curve? {
        switch model.tab {
        case .apple: return nil
        case .tuned: return model.tuned
        case .custom(let name): return model.curves.first { $0.name == name }
        case .gust:
            return model.envelope.flatMap { try? Curve.flat(name: "gust", rpm: $0.upperBound) }
        }
    }

    private var editable: Bool {
        if case .custom = model.tab { return true }
        return false
    }
}

/// The foot of the apple and gust tabs: two mono lines in the knobs'
/// space, what the plot cannot say at a glance.
struct Foot: View {
    let model: Model
    let first: String
    let second: String

    var body: some View {
        InkStack(.gap(.sm)) {
            Text(first).ink(.meta).frame(height: PopoverView.footRow)
            AsideOr(model: model, fallback: second)
        }
    }
}

/// A foot's explanatory line, or the aside in its place while there is
/// one (with "take over" when another watcher holds the fans): as many of
/// the foot's two lines as the tab leaves it, so no tab's foot grows for it.
struct AsideOr: View {
    let model: Model
    let fallback: String
    var lines = 1

    var body: some View {
        Group {
            if let aside = model.aside {
                InkInline(.gap(.sm)) {
                    // A long notice truncates here; the whole of it is the
                    // tip, which a film has no pointer for and would draw as
                    // a placeholder.
                    Text(aside).ink(.meta.ink(.tint)).inkTip(model.filming ? nil : aside)
                    if model.heldBy != nil {
                        Button("take over") { model.perform(.takeOver) }
                            .buttonStyle(.ink(.fix)).controlSize(.small)
                    }
                }
            } else {
                Text(fallback).ink(.note)
            }
        }
        .lineLimit(lines)
        .frame(height: PopoverView.footRow * CGFloat(lines))
    }
}

/// The tab bar: one rail holding every intent, `apple · chill | <yours>`,
/// plus `+` while the rail has room for another; the selected segment
/// is a dune plate that slides to whichever the daemon runs.
struct Tabs: View {
    let model: Model
    @Namespace private var rail
    /// The one tip: the shortcut, under the key mark of the tab the
    /// toggle would press. Nothing else on the rail says anything.
    @SwiftUI.State private var tip: Tip?
    @Environment(\.inkLook) private var look

    var body: some View {
        InkInline(.gap(.sm)) {
            InkInline(.rail) {
                // The house's two, each with its glyph, chill first (what a
                // fresh install runs), then a hairline, then yours by name.
                cell("chill", .tuned, glyph: "snowflake")
                cell("apple", .apple, glyph: "apple.logo")
                InkHairline(.vertical).frame(height: 16).ink(.pad(.horizontal, .xxs))
                ForEach(model.customCurves, id: \.name) { curve in
                    cell(curve.name, .custom(curve.name), glyph: "hand.draw")
                }
            }
            // The row's room is the rail's first: a name is cut only when
            // there is none left.
            .layoutPriority(1)
            // `+` beside the rail, not in it: the rail holds what runs,
            // this makes a new one.
            if model.customCurves.count < Model.maxCustom {
                Button("new curve", systemImage: "plus") { model.newCurveTab() }
                    .buttonStyle(.tool)
            }
            if model.demo.on && !model.filming {
                Text("demo").ink(.note).fixedSize()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .coordinateSpace(.named(Tabs.space))
        // The tip: one view for the whole rail, on the pinboard so it
        // stays inside the popover's width whatever it says, below the
        // tab it is about, instant, gone when the pointer leaves.
        .overlay(alignment: .topLeading) {
            GeometryReader { proxy in
                let below = proxy.size.height + look.theme.points(.sm)
                Pinboard {
                    if let tip {
                        TipView(
                            tip: tip, hover: { settle(tip: $0) },
                            gotIt: {
                                model.dismissKeyHint()
                                self.tip = nil
                            }
                        )
                        .pinned { _ in CGPoint(x: tip.at.minX, y: below) }
                        .transition(.opacity)
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height + 120)
            }
        }
        .zIndex(1)
        .disabled(model.state == nil)
        .onChange(of: model.state == nil) { _, off in
            log.info("tabs \(off ? "disabled: link not live" : "enabled", privacy: .public)")
        }
        .animation(.inkSettle, value: model.tab)
        .animation(.inkSettle, value: tip)
    }

    private func cell(_ name: String, _ tab: Model.Tab, glyph: String) -> some View {
        let key = model.store.displayPrimary(for: .toggle)
        return TabCell(
            model: model, name: name, tab: tab, glyph: glyph, rail: rail,
            mark: model.toggleTarget == tab && !key.isEmpty && !model.config.keyHintDismissed
                && !model.filming
        ) { on, at in
            overDot = on
            if on { tip = Tip(key: key, at: at) }
            settle(tip: overTip)
        }
    }

    /// The tip has a button, so it stays while the pointer is on the
    /// dot or on the tip itself, and closes a beat after it left both:
    /// long enough to cross the gap between them.
    @SwiftUI.State private var overDot = false
    @SwiftUI.State private var overTip = false
    @SwiftUI.State private var closing: Task<Void, Never>?

    private func settle(tip over: Bool) {
        overTip = over
        closing?.cancel()
        guard !overDot, !overTip else { return }
        closing = Task {
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled, !overDot, !overTip else { return }
            tip = nil
        }
    }

    /// The rail's coordinate space, the one cells report their frames in.
    nonisolated static let space = "rail"
}

/// The one thing the rail says, under the key mark: the shortcut, and
/// where (the cell's frame in the rail's space, the tip's anchor).
struct Tip: Equatable {
    let key: String
    let at: CGRect
}

/// The tip itself: the combo as a key cap, what it does, and "got it",
/// which retires the dot and the tip for good. Not an `inkTip`, which holds
/// words alone and cannot be reached by the pointer.
struct TipView: View {
    let tip: Tip
    let hover: (Bool) -> Void
    let gotIt: () -> Void

    var body: some View {
        InkInline(.tip) {
            InkKey(tip.key)
            Text("toggle from any app").ink(.meta)
            Button("got it", systemImage: "checkmark", action: gotIt)
                .buttonStyle(.ink(.fix)).controlSize(.small)
        }
        .fixedSize()
        .contentShape(Rectangle())
        .onHover(perform: hover)
    }
}

/// A tab as Ink's button draws one, the plate and the key mark behind and
/// over it. SwiftUI's own `ButtonStyle` round `InkButtonFace` and not `.ink`:
/// `.ink` is a stop for Tab through an AppKit view, which the film's
/// `ImageRenderer` draws as a placeholder.
struct TabStyle: ButtonStyle {
    let on: Bool
    let rail: Namespace.ID
    /// Told the pointer coming on and off the key mark; nil wears none.
    let mark: ((Bool) -> Void)?

    func makeBody(configuration: Configuration) -> some View {
        InkButtonFace(.tab, on: on, now: configuration.isPressed ? [.pressed] : []) {
            configuration.label
        }
        .background {
            if on { Color.clear.ink(.plate).matchedGeometryEffect(id: "plate", in: rail) }
        }
        .overlay(alignment: .topTrailing) {
            if let mark {
                // A dune dot in the cell's corner, in the padding, so
                // nothing moves: the one dot in the app that carries
                // meaning, the tip under it says the shortcut. Static.
                Circle()
                    .fill(Palette.dune)
                    .frame(width: 6, height: 6)
                    .padding(3)
                    .contentShape(Rectangle())
                    .onHover(perform: mark)
            }
        }
    }
}

/// One tab: glyph and name, the dune plate under the one that runs
/// (matched across the rail, so it slides), a wash under the pointer,
/// the text stepping up from muted to strong on hover and to dune
/// when selected, and a small give on press. Alive, never loud. The
/// tab the toggle would press wears a key mark in its corner, the one
/// hover that says anything: over it, the combo. Reported up with the
/// cell's frame; the rail draws the tip.
///
/// Not `InkTabs`: its plate goes to the press, and chill's to what the
/// daemon reads back; nor can one of its tabs wear a mark or say where it is.
struct TabCell: View {
    let model: Model
    let name: String
    let tab: Model.Tab
    let glyph: String
    let rail: Namespace.ID
    let mark: Bool
    let hover: (Bool, CGRect) -> Void
    @SwiftUI.State private var frame = CGRect.zero

    var body: some View {
        Button(name, systemImage: glyph) { model.select(tab) }
            .buttonStyle(
                TabStyle(
                    on: model.tab == tab, rail: rail, mark: mark ? { hover($0, frame) } : nil)
            )
            .accessibilityAddTraits(model.tab == tab ? .isSelected : [])
            .filmMark(.tab(tab))
            .onGeometryChange(for: CGRect.self) {
                $0.frame(in: .named(Tabs.space))
            } action: {
                frame = $0
            }
    }
}

/// The one knob of the built-in curve: how hard it pushes. The whole
/// curve moves with it, floor, kick-in and climb; the reading says the
/// floor and where the climb starts. Live: every move lands on disk and,
/// while chill runs, on the daemon.
struct Knobs: View {
    let model: Model

    var body: some View {
        InkStack(.gap(.sm)) {
            // No reading: the knob picks a curve, and the curve above moves
            // with it; a number here would read as an rpm being chosen.
            Knob(label: "push", value: push, range: 0...1, step: 0.02, reading: "")
            AsideOr(model: model, fallback: hint)
        }
        .disabled(model.envelope == nil)
    }

    private var hint: String {
        guard let tuned = model.tuned, let first = tuned.points.first, let last = tuned.points.last
        else { return "" }
        return first.rpm >= last.rpm
            ? "every fan flat out"
            : "floor until \(Int(first.c)) °C, full at \(Int(last.c)) °C"
    }

    private var push: Binding<Double> {
        Binding(get: { model.config.push }, set: { model.retune(push: $0) })
    }
}

/// The house slider: a hairline track, the run so far in dune, a small
/// knob, the reading in mono at the end. Click anywhere sets, drag
/// follows. Drawn here and not Ink's slider: a film's frame is one pass, in
/// which a slider that learns its width after layout stands at 0, and the
/// film's pointer lands on this track's own bounds.
struct Knob: View {
    let label: String
    let value: Binding<Double>
    let range: ClosedRange<Double>
    let step: Double
    let reading: String
    @Environment(\.inkLook) private var look
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        InkInline(.gap(.sm)) {
            Text(label).ink(.meta).fixedSize()
            GeometryReader { proxy in
                let width = proxy.size.width
                let t =
                    (value.wrappedValue - range.lowerBound) / (range.upperBound - range.lowerBound)
                ZStack(alignment: .leading) {
                    Capsule().fill(look.theme.color(.raised, scheme)).frame(height: 2)
                    Capsule().fill(Palette.dune.opacity(0.7)).frame(width: width * t, height: 2)
                    Circle().fill(Palette.dune).frame(width: 10, height: 10)
                        .offset(x: width * t - 5)
                }
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .filmMark(.knob)
                .gesture(
                    DragGesture(minimumDistance: 0).onChanged { drag in
                        let raw =
                            range.lowerBound
                            + (range.upperBound - range.lowerBound)
                            * min(1, max(0, drag.location.x / width))
                        value.wrappedValue = (raw / step).rounded() * step
                    })
            }
            .frame(height: PopoverView.footRow)
            if !reading.isEmpty {
                Text(reading).ink(.meta.ink(.tint))
                    .frame(width: 56, alignment: .trailing)
            }
        }
    }
}

/// The one action that gets a daemon answering, first. A daemon that
/// answered and refused this process for good is fixed by a relaunch,
/// whatever the registration says; otherwise chilld's job state picks the
/// act. Renders nothing while the daemon is live.
struct Fixer: View {
    let model: Model

    var body: some View {
        switch model.link {
        case .live?:
            EmptyView()
        case .stale?:
            Button("this chill is older than chilld: quit and relaunch chill.app") {
                model.perform(.quit)
            }
            .buttonStyle(.ink(.fix))
        case .bare?, .down?, nil:
            registration
        }
    }

    /// chilld's job as AppInstallations reads it, one act per state: the
    /// place is judged first (a registration lives with the install for
    /// everyone), so a bundle outside /Applications gets the chip that moves
    /// it there, never "install".
    @ViewBuilder private var registration: some View {
        switch model.daemon {
        case .off:
            Button("install chilld") { model.installDaemon() }.buttonStyle(.ink(.fix))
        case .awaitingApproval(let needsAdmin):
            if needsAdmin {
                Text("approval is an admin's act: ask one to allow chilld").ink(.meta)
            }
            // Where the switch is and what macOS calls its row: a chill
            // signed by a person is listed under that person's name.
            Text(AppInstallation.Job.approvalSteer).ink(.meta)
            Button("open \(AppInstallation.Job.approvalPath)") { model.approveDaemon() }
                .buttonStyle(.ink(.fix))
        case .misplaced(let home):
            Text(
                "chill is running from \(home.words), and it runs its daemon only from Applications"
            )
            .ink(.meta)
            Button(
                AppInstallation.installedCopy(in: [.everyone]) == nil
                    ? "move to Applications" : "open chill in Applications"
            ) { model.moveToApplications() }
            .buttonStyle(.ink(.fix))
        case .bare:
            Text("no chilld in this bundle (a bare build): the README's Install").ink(.meta)
        case .silent, .running:
            Text("chilld is registered and not answering: chill daemon status").ink(.meta)
        }
    }
}

/// The canvas window's actions, buttons wearing their live keys. The
/// pointer's path and the keyboard's are the same registry entry.
struct ActionBar: View {
    let model: Model

    var body: some View {
        InkInline {
            button(.newCurve, "new curve")
            if model.editing != nil { button(.useCurve, "use") }
            button(.system, "apple")
            if model.heldBy != nil { button(.takeOver, "take over") }
        }
    }

    private func button(_ action: ChillAction, _ short: String) -> some View {
        KeyedButton(model: model, action: action, label: short).inkTip(action.spec.title)
    }
}

/// A verb of the registry as a button, wearing the key it answers now.
struct KeyedButton: View {
    let model: Model
    let action: ChillAction
    let label: String

    var body: some View {
        let key = model.store.displayPrimary(for: action)
        Button {
            model.perform(action)
        } label: {
            InkKeyed(label, key: key.isEmpty ? nil : key)
        }
        .buttonStyle(.ink)
    }
}

/// The one shortcut and its recorder, on the floating glass: Keymap's
/// grid for the toggle alone, which warns live when macOS or another app
/// owns the combo. The popover's keys (⌘N, ⌘⌫, ⎋, ⌘Q) are what every
/// Mac app has and are shown where they act, so they are not here.
struct KeysPanel: View {
    static let size = NSSize(width: 460, height: 220)
    let store: KeymapStore<ChillAction>
    let close: () -> Void

    var body: some View {
        InkStack(.gap(.md)) {
            InkInline {
                Text("shortcut").ink(.title)
                Spacer(minLength: 0)
                Button("close", systemImage: "xmark", action: close).buttonStyle(.tool)
            }
            Text("from any app: Apple's curve if yours runs, yours if Apple's does").ink(.meta)
            KeymapGrid(store: store, sections: ChillAction.shortcutSections)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .inkFloating()
        .frame(width: KeysPanel.size.width, height: KeysPanel.size.height)
    }
}

/// About, on the same glass as the cheat sheet: the icon, the name, the
/// version, the credits README carries. Not AppKit's standard panel: an
/// accessory app opened from its status item is not granted activation,
/// so that panel comes up behind the front window, unseen.
struct AboutPanel: View {
    static let size = NSSize(width: 400, height: 420)
    let close: () -> Void

    var body: some View {
        InkStack(.gap(.md), align: .center) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
            Text("chill").ink(.display)
            Text(Wire.version).ink(.note)
            Text(Model.credits).ink(.detail.align(.center))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay(alignment: .topTrailing) {
            Button("close", systemImage: "xmark", action: close).buttonStyle(.tool)
        }
        .inkFloating()
        .frame(width: AboutPanel.size.width, height: AboutPanel.size.height)
    }
}
