import AppKit
import ChillKit
import Ink
import SwiftUI

/// The one window: the curve list the cursor walks (Ink's
/// `InkCursorScroll` keeps it in view) beside the plot, the status line
/// across the top. Opened from the menu, `c`, a Finder reopen, or the
/// demo's launch; closing it returns the app to the menu bar.
@MainActor
final class CanvasWindow: NSObject, NSWindowDelegate {
    let window: NSWindow
    private let model: Model

    init(model: Model) {
        self.model = model
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 560),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered, defer: false)
        super.init()
        window.title = "chill"
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.contentMinSize = NSSize(width: 720, height: 420)
        window.contentView = NSHostingView(
            rootView: CanvasView(model: model).chillLook().environment(\.locale, .figures))
        window.delegate = self
        window.center()
    }

    func open() {
        NSApp.activate()
        model.labShown = true
        window.makeKeyAndOrderFront(nil)
    }

    func close() { window.close() }

    /// The plot lives only while the window is up: the red button and
    /// `close()` both land here.
    func windowWillClose(_ notification: Notification) { model.labShown = false }
}

struct CanvasView: View {
    let model: Model

    var body: some View {
        InkStack(.canvas) {
            InkInline(align: .firstTextBaseline) {
                Text(model.editing?.name ?? "system").ink(.display)
                if model.demo.on { Text("demo").ink(.note) }
                Spacer()
                // A sentence: cut at its end, never in its middle.
                // Without the demo's own word, which stands beside the name.
                Text(model.link?.line ?? model.statusLine).ink(.meta).lineLimit(1)
            }
            if let aside = model.aside {
                Text(aside).ink(.meta.ink(.tint)).lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            InkInline(.gap(.md), align: .top) {
                CurveList(model: model)
                    .frame(width: 200)
                ZStack {
                    if model.labShown {
                        Plot(model: model, curve: model.editing, editable: true)
                    }
                }
            }
            ActionBar(model: model)
            Text(hint).ink(.note)
        }
    }

    /// The affordances this surface has, the pointer's.
    private var hint: String {
        "press the line: a new point, drag it · right-click: remove it · double-click: use the curve"
    }
}

/// The curves on disk, the cursor row raised, the daemon's one marked.
struct CurveList: View {
    let model: Model

    var body: some View {
        if model.curves.isEmpty {
            InkEmpty(
                "no curves", detail: "\(model.store.displayPrimary(for: .newCurve)) draws one")
        } else {
            InkCursorScroll(cursor: model.cursor) {
                InkStack(.gap(.xxs)) {
                    ForEach(model.curves, id: \.name) { curve in
                        row(curve).id(curve.name)
                    }
                }
            }
        }
    }

    private func row(_ curve: Curve) -> some View {
        InkRow(
            curve.name, detail: Status.points(curve),
            trailing: {
                if model.intentCurve == curve.name {
                    Text("active").ink(.meta.ink(.tint))
                }
            }
        )
        .lineLimit(2)
        .ink(.pad(.vertical, .sm))
        .inkCursorRow(on: model.cursor == curve.name, keys: true)
        .onTapGesture(count: 2) {
            model.cursor = curve.name
            model.use(curve)
        }
        .onTapGesture {
            model.cursor = curve.name
            model.point = 0
        }
    }
}
