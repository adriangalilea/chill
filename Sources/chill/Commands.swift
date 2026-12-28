import ChillKit
import TerminalPrograms

/// chill as a command-line program, described once (swift-utils
/// `TerminalPrograms`): the parse, its refusals and the help all read this.
let program = TerminalProgram.Program<Commands>(
    name: "chill", says: "fan control for the Mac, with Apple in charge by default",
    about: [
        "chill forces a fan only while all three hold: an intent (a curve or a boost), presence (someone watching within the last \(Int(Wire.presenceWindow.seconds)) s) and no veto (sleep, thermal pressure, no die reading). Any other state is Apple's curve.",
        "`curve use` and `boost` set the intent; a fan is forced only while someone watches. `--watch` makes this process the watcher until Ctrl-C hands the fans back; without it they need chill.app watching.",
    ],
    version: Wire.version, bare: .app, global: [Flags.demo], json: true, exits: [Exits.noWatcher])

enum Flags {
    static let demo = TerminalProgram.Flag.on(
        "demo", says: "the demo world: its own files, an in-process daemon, never chilld")
    static let watch = TerminalProgram.Flag.on(
        "watch", says: "be the watcher until Ctrl-C hands the fans back")
    static let take = TerminalProgram.Flag.on(
        "take", says: "take the fans over from the watcher there is")
    static let follow = TerminalProgram.Flag.on(
        "follow", short: "f", says: "go on as it comes, until Ctrl-C")
    static let cdn = TerminalProgram.Flag.value(
        "cdn", value: "<url>", says: "where the clips are published"
    ).required()
    static let films = TerminalProgram.Flag.value(
        "films", value: "<dir>", says: "where the clips are written"
    ).required()
    static let out = TerminalProgram.Flag.list(
        "out", value: "<dir>", says: "where the timelines and the art are written")
}

enum Args {
    static let name = TerminalProgram.Arg.needed("name")
    static let minutes = TerminalProgram.Arg.optional("minutes")
}

enum Exits {
    static let noWatcher = TerminalProgram.Exit(2, "nobody is at the Mac to hold the fans for")
}

enum Commands: TerminalProgram.Commands {
    case app
    case status, sensors, log
    case curveList, curveShow, curveUse, boost, system
    case daemonInstall, daemonUninstall, daemonStatus
    case scene

    var command: TerminalProgram.Command {
        switch self {
        case .app:
            .init("app", section: "app", says: "the menu bar app; what chill alone runs")
        case .status:
            .init(
                "status", section: "read", says: "who holds the fans and why, in one line",
                json: "the whole state: { intent, holder, vetoes, presence, fans, die, heat, … }")
        case .sensors:
            .init(
                "sensors", section: "read", flags: [Flags.follow],
                says: "this Mac's parts, ssd, battery and fans, read-only",
                more: "With `--follow`, a line a second.",
                json: "one object a line: { t, die, heat, cpu, gpu, memory, ssd, battery, rpm }")
        case .log:
            .init("log", section: "read", flags: [Flags.follow], says: "what chilld did and why")
        case .curveList:
            .init("curve list", section: "fans", says: "your curves")
        case .curveShow:
            .init("curve show", section: "fans", args: [Args.name], says: "a curve's points")
        case .curveUse:
            .init(
                "curve use", section: "fans", args: [Args.name], flags: [Flags.watch, Flags.take],
                says: "run a curve", examples: ["chill curve use chill --watch"],
                exits: [Exits.noWatcher], requires: [(Flags.take, needs: Flags.watch)])
        case .boost:
            .init(
                "boost", section: "fans", args: [Args.minutes], flags: [Flags.watch, Flags.take],
                says:
                    "every fan flat out for some minutes (\(Wire.boostMinutes) unless said), ending by itself",
                exits: [Exits.noWatcher], requires: [(Flags.take, needs: Flags.watch)])
        case .system:
            .init(
                "system", section: "fans",
                says: "Apple's curve; reclaims a fan someone else forced")
        case .daemonInstall:
            .init(
                "daemon install", section: "daemon",
                says: "install chilld, approved once by an admin, and the login item")
        case .daemonUninstall:
            .init(
                "daemon uninstall", section: "daemon",
                says: "Apple's curve, read back, then chilld and the login item gone")
        case .daemonStatus:
            .init(
                "daemon status", section: "daemon",
                says: "whether chilld is registered, its pid and the signature check")
        case .scene:
            .init(
                "scene", section: "app", flags: [Flags.cdn, Flags.films, Flags.out],
                says: "the stage timelines and the popover's clips, with --demo", hidden: true)
        }
    }
}
