import AppInstallations
import ChillKit
import Foundation

// chill: the app and the CLI are ONE binary. No command = the app (what
// Finder and the login item launch, so a double click is never a silent
// death); the commands are in Commands.swift. `--demo` anywhere forks every
// content-bearing root to a -demo sibling and swaps the daemon for an
// in-process one.

// AppInstallations' own launch arguments (a copy opened to turn chilld on,
// or run from the Trash to forget) are the app's launch, never a command.
let call = program.read(AppInstallation.appArguments(Array(CommandLine.arguments.dropFirst())))
let demo = Demo(on: call[Flags.demo])

switch call.command {
case .app:
    // The app's whole life (AppInstallations), first, before anything is
    // drawn: chilld turned on as a move asked or registered afresh for this
    // copy, `chill` on PATH pointed here; then the watch for this bundle
    // moved, upgraded or deleted (its state to the Trash, the link removed).
    // A launch that only hands chilld over to this copy ends inside. The demo
    // world and a bare build have no install to keep.
    let installation =
        demo.on || AppInstallation.bundle == nil
        ? nil
        : AppInstallation.ImageWatch.start(
            jobs: [.chilld], keeps: [demo.state],
            links: [
                AppInstallation.Link(
                    FileManager.default.homeDirectoryForCurrentUser.appending(
                        path: ".local/bin/chill"),
                    to: "Contents/MacOS/chill")
            ])
    // The process's own main thread, before any run loop exists.
    withExtendedLifetime(installation) { MainActor.assumeIsolated { App.run(demo: demo) } }
case .status: Verbs.status(json: call.json, demo: demo)
case .sensors:
    MainActor.assumeIsolated {
        SensorsVerb.run(follow: call[Flags.follow], json: call.json, demo: demo)
    }
case .log: Verbs.log(follow: call[Flags.follow], demo: demo)
case .curveList: Verbs.curves(demo: demo)
case .curveShow: Verbs.show(call[Args.name], demo: demo)
case .curveUse:
    Verbs.use(
        call[Args.name], watch: call[Flags.watch], take: call[Flags.take], demo: demo)
case .boost:
    Verbs.boost(
        call[Args.minutes], watch: call[Flags.watch], take: call[Flags.take], demo: demo)
case .system: Verbs.system(demo: demo)
case .daemonInstall: DaemonControl.install(demo: demo)
case .daemonUninstall: DaemonControl.uninstall(demo: demo)
case .daemonStatus: DaemonControl.status(demo: demo)
case .scene:
    guard demo.on else { Verbs.die("scene: the demo world only (chill --demo scene ...)") }
    MainActor.assumeIsolated {
        Scene.run(cdn: call[Flags.cdn], films: call[Flags.films], outs: call[Flags.out])
    }
}
