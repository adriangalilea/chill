import AppInstallations
import AppKit
import ChillKit

// THE UPDATE CHECK: the app's one request to the network, and the daemon makes
// none. Once a day, while it is on (the app menu's "check for updates daily", on
// until turned off), the app asks chill.untitled.garden/appcast.xml for the
// newest version, carrying only this install's random code (`install=`, made
// once, tied to nothing about the person or the Mac). The site counts the day's
// active installs under a salted hash of that code and keeps nothing else: no
// IP, no name. When the feed names a newer version than this one, the app menu
// says so and copies the command that upgrades it. A failed check tries again
// in an hour and changes nothing. The demo world never checks. The check itself
// is AppInstallations' `UpdateCheck`; here is what chill asks and shows.

extension Model {
    private static let feed = URL(string: "https://chill.untitled.garden/appcast.xml")!

    /// The version the feed names when it is newer than this one, else nil.
    var newerVersion: String? {
        Wire.version == "dev" ? nil : config.updates.newer(than: Wire.version)
    }

    func toggleUpdateCheck() {
        config.updates.turn(on: !config.updates.isOn)
        saveConfig()
        checkForUpdateIfDue()
    }

    /// Asks the feed when a check is due: on, not the demo, and its day has come.
    func checkForUpdateIfDue() {
        guard !demo.on, Wire.version != "dev",
            let ask = config.updates.ask(Self.feed, app: "chill", running: Wire.version)
        else { return }
        saveConfig()
        Task {
            guard let latest = await ask.answer() else { return }
            config.updates.take(latest, running: Wire.version)
            saveConfig()
        }
    }

    /// The app menu's line for a newer version: what the press does, said.
    var upgradeLine: String? {
        newerVersion.map {
            AppInstallation.isFromHomebrew(cask: "chill")
                ? "chill \($0) is out · copy brew upgrade" : "chill \($0) is out · download"
        }
    }

    /// The way to the newer version: the brew command copied, or the download
    /// page opened for a chill that came from the dmg.
    func upgrade() {
        if AppInstallation.isFromHomebrew(cask: "chill") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString("brew upgrade --cask chill", forType: .string)
        } else {
            NSWorkspace.shared.open(URL(string: "https://chill.untitled.garden")!)
        }
    }
}
