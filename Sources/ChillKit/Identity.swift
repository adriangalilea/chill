import AppInstallations
import Foundation

/// Which chill this process is: the release (`garden.untitled.chill`, Developer
/// ID, installed by its release or the cask) or a development build
/// (`garden.untitled.chill.dev`, "chill Dev", signed with the Apple
/// Development certificate by its development install; an unbundled `swift build`
/// binary counts as development too). chilld answers with its app's identity
/// (its executable lives in the app's bundle). Two apps to macOS on purpose:
/// SMAppService pins a daemon to the certificate type that first registered
/// it (untitled docs/apple.md "Development builds"). A development build has
/// its own daemon (`garden.untitled.chilld.dev`: label, mach service, plist)
/// and its own roots: user state, the daemon's policy and its log.
///
/// Read from the app around the executable's REAL path, never `Bundle.main`:
/// the CLI runs through a link (the cask's `/opt/homebrew/bin/chill`,
/// `~/.local/bin/chill`), and `Bundle.main` seen through one is no bundle,
/// which would make every release's CLI the development build.
public enum Identity {
    public static let release = "garden.untitled.chill"
    public static let app = AppInstallation.bundle.flatMap { Bundle(url: $0) }
    public static let bundleID = app?.bundleIdentifier ?? release + ".dev"
    public static let demo = bundleID == release + ".demo"
    public static let dev = !demo && bundleID != release
    /// The daemon's launchd label, mach service and plist name, one string.
    public static let daemon = "garden.untitled.chilld" + (demo ? ".demo" : dev ? ".dev" : "")
    public static func root(_ base: String) -> String {
        base + (demo ? "-demo" : dev ? "-dev" : "")
    }
}
