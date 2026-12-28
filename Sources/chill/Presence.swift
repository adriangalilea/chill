import ChillKit
import Foundation
import PersonPresences

/// The contract's second leg, from the app: presence at 1 Hz while someone
/// is at this Mac (swift-utils' `PersonPresence`: this session on the
/// console, the screens awake, the screen not locked). Otherwise the pulse
/// still runs, but sends `state()`: the glyph stays truthful and no one is
/// claimed to be watching. A dark wake gets no presence this way, which is
/// what lifts the sleep veto only for a person; a locked Mac left running
/// gets Apple's fans, since no one is there to hear them.
@MainActor
final class Pulse {
    private var timer: Timer?

    init(model: Model) {
        // Common modes: the status menu and a live resize run the loop in
        // event tracking, where a default-mode timer never fires, and a
        // menu held open past the presence window would hand the fans
        // back mid-look.
        let timer = Timer(timeInterval: Wire.pulsePeriod.seconds, repeats: true) { _ in
            MainActor.assumeIsolated { Pulse.beat(model) }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        Pulse.beat(model)
    }

    private static func beat(_ model: Model) {
        let watching = PersonPresence.Live.shared.desk.atThisMac
        Task { await model.pulse(watching: watching) }
    }
}
