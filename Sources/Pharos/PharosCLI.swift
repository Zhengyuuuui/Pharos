import Darwin
import Foundation
import PharosCore

@main
enum PharosMain {
    static func main() {
        if let command = PharosCLI.parse(arguments: Array(CommandLine.arguments.dropFirst())) {
            exit(PharosCLI.run(command))
        }
        if #available(macOS 13.0, *) {
            PharosApp.main()
        } else {
            LegacyAppRunner.run()
        }
    }
}

enum PharosCLICommand: Equatable {
    case macStatus(json: Bool, language: MacStatusLanguage, useColor: Bool, includeRawAccount: Bool, terminalWidth: Int?)
    case check(includeAll: Bool)
    case help
    case version
    case invalidUsage(message: String)
}

enum PharosCLI {
    static func parse(arguments: [String], isTTY: Bool = (isatty(STDOUT_FILENO) != 0)) -> PharosCLICommand? {
        if arguments.contains("--help") || arguments.contains("-h") {
            return .help
        }
        if arguments.contains("--version") || arguments.contains("-v") {
            return .version
        }
        if arguments.contains("--check") {
            return .check(includeAll: arguments.contains("--all"))
        }

        if let macIndex = arguments.firstIndex(where: { $0 == "--mac" || $0.hasPrefix("--mac=") }) {
            let arg = arguments[macIndex]
            let subcommand: String?
            if arg.hasPrefix("--mac=") {
                subcommand = String(arg.dropFirst("--mac=".count))
            } else if macIndex + 1 < arguments.count, !arguments[macIndex + 1].hasPrefix("-") {
                subcommand = arguments[macIndex + 1]
            } else {
                subcommand = nil
            }

            guard subcommand == "status" else {
                let detail = subcommand.map { "Unknown --mac subcommand: \($0)" } ?? "Missing subcommand for --mac (expected: status)"
                return .invalidUsage(message: detail)
            }

            let json = arguments.contains("--json")
            let noColor = arguments.contains("--no-color") || arguments.contains("--plain")
            let rawAccount = arguments.contains("--raw-account")
            let lang = MacStatusLanguage.detect(arguments: arguments)
            let width = parseIntFlag("--width", in: arguments)
            return .macStatus(
                json: json,
                language: lang,
                useColor: isTTY && !noColor,
                includeRawAccount: rawAccount,
                terminalWidth: width
            )
        }

        return nil
    }

    private static func parseIntFlag(_ flag: String, in arguments: [String]) -> Int? {
        for (i, arg) in arguments.enumerated() {
            if arg == flag, i + 1 < arguments.count, let v = Int(arguments[i + 1]), v > 0 {
                return v
            }
            if arg.hasPrefix("\(flag)="), let v = Int(arg.dropFirst(flag.count + 1)), v > 0 {
                return v
            }
        }
        return nil
    }

    static func run(_ command: PharosCLICommand) -> Int32 {
        switch command {
        case let .macStatus(json, language, useColor, includeRawAccount, terminalWidth):
            let snapshot = MacStatusReader.collect(includeRawAccount: includeRawAccount)
            if json {
                print(MacStatusFormatter.formatJSON(snapshot))
            } else {
                print(MacStatusFormatter.formatTable(snapshot, language: language, useColor: useColor, terminalWidth: terminalWidth))
            }
            return 0

        case let .check(all):
            runLegacyCheck(all: all)
            return 0

        case .help:
            print(helpText)
            return 0

        case .version:
            let version = CLIInstallPolicy.resolveBundleVersion(executableArgument: CommandLine.arguments.first)
            print("Pharos \(version)")
            return 0

        case let .invalidUsage(message):
            fputs("Error: \(message)\n\n\(helpText)\n", stderr)
            return 2
        }
    }

    private static func runLegacyCheck(all: Bool) {
        let procs = ProcessScanner.scan()
        if let s = SystemMemory.read() {
            print("system\tused \(ByteFormat.short(s.used)) / \(ByteFormat.short(s.total))\tapp \(ByteFormat.short(s.appMemory)) wired \(ByteFormat.short(s.wired)) compressed \(ByteFormat.short(s.compressed)) cached \(ByteFormat.short(s.cachedFiles))\tswap \(ByteFormat.short(s.swapUsed))\tpressure \(s.pressure)")
        }
        for a in AppGrouper.group(procs).prefix(5) {
            print("app\t\(a.name)\t\(ByteFormat.short(a.memoryBytes))\t\(a.processCount) proc")
        }
        for v in DiskVolumes.read() {
            print("disk\t\(v.name)\t\(v.kind)\tused \(ByteFormat.disk(v.used)) / \(ByteFormat.disk(v.total))\tavailable \(ByteFormat.disk(v.available))\t\(v.connection ?? "-")\t\(v.path)")
        }
        if let t = Thermals.read() {
            for f in t.fans {
                print("fan\t\(f.index)\t\(f.actualRPM) rpm\t(\(f.minRPM)–\(f.maxRPM))\t\(f.mode.rawValue)")
            }
            let temps = SensorGroup.allCases.compactMap { g in t.groups[g].map { "\(g.rawValue) \($0)°C" } }
            print("temps\t" + temps.joined(separator: "\t") + "\tthermalState \(ProcessInfo.processInfo.thermalState.rawValue)")
        }
        for p in ProjectGrouper.group(procs, includeSystem: all) {
            let ports = p.ports.map { ":\($0.port)\($0.loopbackOnly ? "" : "*")" }.joined(separator: " ")
            print("\(p.name)\t\(ports)\t\(ByteFormat.short(p.memoryBytes))\t\(p.processCount) proc\t\(p.directory ?? "-")")
        }
        let clis = PackageScanner.scanGlobalCliTools()
        let caches = PackageScanner.scanCacheRepositories()
        let totalCacheBytes = caches.reduce(0) { $0 + $1.fileSizeBytes }
        print("packages\t\(clis.count) CLI tools\t\(caches.count) caches (\(ByteFormat.disk(totalCacheBytes)))")
        let diagnosis = MemoryDoctor.diagnose(processes: procs)
        if diagnosis.hasBloat {
            print("bloat\treclaimable \(ByteFormat.short(diagnosis.reclaimableBytes))\t\(diagnosis.bloatedCount) daemons")
            for item in diagnosis.bloatedItems {
                print("daemon\t\(item.daemon.primaryName)\t\(ByteFormat.short(item.memoryBytes))\t\(item.status.rawValue)\t\(item.processCount) proc")
            }
        }
    }

    private static let helpText = """
    Pharos CLI

    Usage:
      pharos --mac status [options]   Show hardware, MDM/Activation Lock, Apple ID, battery, disk & network status
      pharos --check [--all]          Print system memory, ports, temps, and bloated daemons
      pharos --version                Print Pharos version
      pharos --help                   Show this help

    Options for --mac status:
      --json                          Output JSON instead of formatted table
      --zh / --en                     Force Simplified Chinese or English output
      --no-color                      Disable ANSI colors
      --width <cols>                  Override terminal column width
      --raw-account                   Show unmasked Apple ID account identifiers
    """
}
