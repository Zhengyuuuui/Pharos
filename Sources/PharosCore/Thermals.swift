import Foundation
import IOKit

/// One fan as the SMC reports it.
public struct FanReading: Identifiable, Hashable, Sendable, Codable {
    public enum Mode: String, Sendable, Codable {
        /// macOS (thermalmonitord) is in charge — the normal state.
        case system
        case auto
        case manual
        case unknown
    }

    public let index: Int
    public let actualRPM: Int
    public let targetRPM: Int
    public let minRPM: Int
    public let maxRPM: Int
    public let mode: Mode

    public init(index: Int, actualRPM: Int, targetRPM: Int, minRPM: Int, maxRPM: Int, mode: Mode) {
        self.index = index
        self.actualRPM = actualRPM
        self.targetRPM = targetRPM
        self.minRPM = minRPM
        self.maxRPM = maxRPM
        self.mode = mode
    }

    public var id: Int { index }
    /// Share of the fan's rated range, 0 when stopped.
    public var fraction: Double {
        guard maxRPM > 0, actualRPM > 0 else { return 0 }
        return min(1, Double(actualRPM) / Double(maxRPM))
    }

    public static func mode(_ raw: UInt8?) -> Mode {
        switch raw {
        case 0: return .auto
        case 1: return .manual
        case 3: return .system
        default: return .unknown
        }
    }
}

/// Temperature sensors grouped the way people think about them. SMC key names
/// differ between chip generations, so grouping is by prefix and a group shows
/// the hottest of its sensors.
public enum SensorGroup: String, CaseIterable, Sendable, Codable {
    case cpu, gpu, memory, ssd, battery, power, ambient

    /// Prefixes observed across Intel, Hackintosh (VirtualSMC/SMCRadeonGPU), & Apple Silicon (M1–M5).
    /// Case matters: `Tp` is Apple Silicon CPU, `TP` is power; `Tm`/`TM` are memory.
    /// Intel integrated graphics (`TCGC`/`TCGc`/`TC0G`) must precede `TC` (CPU).
    static let prefixes: [(String, SensorGroup)] = [
        ("TCGC", .gpu), ("TCGc", .gpu), ("TC0G", .gpu),
        ("TC", .cpu), ("Tp", .cpu), ("Te", .cpu),
        ("TG", .gpu), ("Tg", .gpu),
        ("Tm", .memory), ("TM", .memory), ("TRD", .memory), ("TMVR", .memory),
        ("TH", .ssd),
        ("TB", .battery),
        ("TP", .power),
        ("TA", .ambient), ("TaL", .ambient), ("TaR", .ambient), ("TS", .ambient), ("Ts", .ambient),
    ]

    public static func group(for key: String) -> SensorGroup? {
        prefixes.first { key.hasPrefix($0.0) }?.1
    }

    /// The groups that drive the overheat safety rule.
    public var isSafetyCritical: Bool { self == .cpu || self == .gpu }
}

public struct GPUTelemetry: Hashable, Sendable, Codable {
    public enum Source: String, Sendable, Codable {
        case smc
        case ioAccelerator
    }

    public let source: Source
    public let temperatureCelsius: Double?
    public let coreClockMHz: Int?
    public let memoryClockMHz: Int?
    public let utilizationPercent: Int?

    public init(
        source: Source = .ioAccelerator,
        temperatureCelsius: Double? = nil,
        coreClockMHz: Int? = nil,
        memoryClockMHz: Int? = nil,
        utilizationPercent: Int? = nil
    ) {
        self.source = source
        self.temperatureCelsius = temperatureCelsius
        self.coreClockMHz = coreClockMHz
        self.memoryClockMHz = memoryClockMHz
        self.utilizationPercent = utilizationPercent
    }
}

public struct ThermalSnapshot: Hashable, Sendable, Codable {
    public let fans: [FanReading]
    /// Hottest sensor per group, °C.
    public let groups: [SensorGroup: Double]
    /// Whether `Ftst` (diagnostic unlock) is currently set — i.e. something holds manual control.
    public let unlockEngaged: Bool
    /// Instantaneous whole-machine power draw in Watts (`PSTR` on Apple Silicon).
    public let systemPowerWatts: Double?
    /// Optional GPU live telemetry (SMC or IOKit `IOAccelerator` fallback for Hackintosh/dGPU).
    public let gpuTelemetry: GPUTelemetry?

    public init(
        fans: [FanReading],
        groups: [SensorGroup: Double],
        unlockEngaged: Bool = false,
        systemPowerWatts: Double? = nil,
        gpuTelemetry: GPUTelemetry? = nil
    ) {
        self.fans = fans
        self.groups = groups
        self.unlockEngaged = unlockEngaged
        self.systemPowerWatts = systemPowerWatts
        self.gpuTelemetry = gpuTelemetry
    }

    /// Filters implausible/sentinel SMC power readings and rounds to 0.1 W.
    public static func sanitizePowerWatts(_ raw: Float?) -> Double? {
        guard let raw, raw.isFinite, raw > 0.1, raw < 500 else { return nil }
        return (Double(raw) * 10).rounded() / 10
    }

    /// Hottest CPU/GPU reading, the value the safety rule watches.
    public var peakChipTemperature: Double? {
        groups.filter { $0.key.isSafetyCritical }.values.max()
    }

    public var isSystemControlled: Bool { fans.allSatisfy { $0.mode == .system || $0.mode == .auto } && !unlockEngaged }

    /// Keeps only plausible readings and reduces them to one value per group.
    /// Some keys report 0, negatives or sentinel values; those aren't real temperatures.
    public static func groupTemperatures(_ raw: [String: Float]) -> [SensorGroup: Double] {
        var out: [SensorGroup: Double] = [:]
        for (key, value) in raw where value > 5 && value < 130 {
            guard let g = SensorGroup.group(for: key) else { continue }
            out[g] = max(out[g] ?? 0, (Double(value) * 10).rounded() / 10)
        }
        return out
    }
}

/// Abstraction over SMC key reads for deterministic cross-architecture unit testing.
public protocol SMCReaderProtocol {
    func read(_ key: String) -> SMCClient.Value?
    func exists(_ key: String) -> Bool
    func keyCount() -> Int
    func key(at index: Int) -> String?
    func readFloat(_ key: String) -> Float?
    func readUInt8(_ key: String) -> UInt8?
    func readInt(_ key: String) -> Int?
}

extension SMCClient: SMCReaderProtocol {}

/// Read-only access to fans and temperatures. Safe for any user.
public enum Thermals {
    /// Discovered once per process: enumerating all ~2300 keys takes ~300 ms,
    /// re-reading the temperature subset afterwards ~50 ms.
    private static let cache = KeyCache()

    /// Curated fallback list when `#KEY` / `keyAtIndex` enumeration is blocked or returns 0 keys.
    public static let knownTemperatureKeys: [String] = [
        // Intel CPU
        "TC0P", "TC0D", "TC0E", "TC0F", "TC0H", "TC0C", "TC1C", "TC2C", "TC3C", "TCXC", "TCXc",
        // Apple Silicon CPU
        "Tp01", "Tp05", "Tp09", "Tp0D", "Tp0H", "Tp0L", "Tp0P", "Tp0T", "Te05", "Te0S", "TCMz", "TCMS",
        // Intel iGPU & Discrete GPU / Hackintosh SMCRadeonGPU
        "TCGC", "TCGc", "TC0G", "TG0D", "TG0P", "TG0H", "TG0E", "TG0F", "TG0T", "TG1D", "TGDD", "Tg05", "Tg0D", "Tg0L", "Tg0T",
        // Memory
        "TM0P", "TM0S", "TM1P", "Tm0P", "TRDX", "TMVR",
        // SSD / Drive
        "TH0P", "TH0a", "TH0b", "TH0x", "TH1P", "THSP",
        // Battery
        "TB0T", "TB1T", "TB2T",
        // Power / VRM
        "TP0P", "TPCD", "TPD0", "TP0D",
        // Ambient / Palm Rest
        "TA0P", "TA0V", "TA1P", "Ts0P", "Ts1P", "TS0P", "TaLP", "TaRP",
    ]

    public static func read(using smc: SMCClient? = SMCClient()) -> ThermalSnapshot? {
        let accelTelemetry = readIOAcceleratorTelemetry()
        guard let smc else {
            guard let gpuTemp = accelTelemetry?.temperatureCelsius else { return nil }
            return ThermalSnapshot(fans: [], groups: [.gpu: gpuTemp], gpuTelemetry: accelTelemetry)
        }
        return readSnapshot(
            from: smc,
            cachedKeysProvider: { cache.temperatureKeys(smc) },
            ioAcceleratorTelemetry: accelTelemetry
        )
    }

    public static func readSnapshot(
        from smc: any SMCReaderProtocol,
        cachedKeysProvider: (() -> [String])? = nil,
        ioAcceleratorTelemetry: GPUTelemetry? = nil
    ) -> ThermalSnapshot? {
        let reportedFanCount = smc.readInt("FNum")
        let fanCount: Int
        if let reported = reportedFanCount {
            fanCount = max(0, min(reported, 16))
        } else {
            // Fanless Macs or controllers omitting `FNum`: probe `F0Ac`..`F3Ac` if present.
            var probed = 0
            while probed < 4, smc.exists("F\(probed)Ac") {
                probed += 1
            }
            fanCount = probed
        }

        let modeTemplate: String? = smc.exists("F0md") ? "F%dmd" : (smc.exists("F0Md") ? "F%dMd" : nil)
        let forceMask: Int? = modeTemplate == nil ? smc.readInt("FS! ") : nil

        let fans = (0..<fanCount).map { i -> FanReading in
            func rpm(_ suffix: String) -> Int {
                guard let f = smc.readFloat("F\(i)\(suffix)"),
                      f.isFinite, f >= 0, f < 100_000 else { return 0 }
                return Int(f.rounded())
            }
            let mode: FanReading.Mode
            if let modeTemplate {
                mode = FanReading.mode(smc.readUInt8(String(format: modeTemplate, i)))
            } else if let forceMask {
                mode = (forceMask & (1 << i)) != 0 ? .manual : .system
            } else {
                mode = .unknown
            }
            return FanReading(
                index: i,
                actualRPM: rpm("Ac"),
                targetRPM: rpm("Tg"),
                minRPM: rpm("Mn"),
                maxRPM: rpm("Mx"),
                mode: mode
            )
        }

        let tempKeys = cachedKeysProvider?() ?? discoverTemperatureKeys(smc)
        var raw: [String: Float] = [:]
        for key in tempKeys {
            if let v = smc.read(key), let f = SMCCodec.float(v) { raw[key] = f }
        }
        var groups = ThermalSnapshot.groupTemperatures(raw)
        let smcHadGPU = groups[.gpu] != nil
        if !smcHadGPU, let gpuTemp = ioAcceleratorTelemetry?.temperatureCelsius, gpuTemp > 5, gpuTemp < 130 {
            groups[.gpu] = (gpuTemp * 10).rounded() / 10
        }
        let resolvedGPUTelemetry: GPUTelemetry? = {
            if let accel = ioAcceleratorTelemetry {
                return GPUTelemetry(
                    source: smcHadGPU ? .smc : .ioAccelerator,
                    temperatureCelsius: groups[.gpu] ?? accel.temperatureCelsius,
                    coreClockMHz: accel.coreClockMHz,
                    memoryClockMHz: accel.memoryClockMHz,
                    utilizationPercent: accel.utilizationPercent
                )
            }
            if let smcGPU = groups[.gpu] {
                return GPUTelemetry(source: .smc, temperatureCelsius: smcGPU)
            }
            return nil
        }()
        let powerWatts = ThermalSnapshot.sanitizePowerWatts(smc.readFloat("PSTR") ?? smc.readFloat("PDTR"))

        if reportedFanCount == nil && fans.isEmpty && groups.isEmpty && powerWatts == nil {
            return nil
        }

        return ThermalSnapshot(
            fans: fans,
            groups: groups,
            unlockEngaged: (smc.readUInt8("Ftst") ?? 0) != 0 || ((forceMask ?? 0) != 0),
            systemPowerWatts: powerWatts,
            gpuTelemetry: resolvedGPUTelemetry
        )
    }

    /// Reads live GPU temperature and clocks from IOKit `IOAccelerator` `PerformanceStatistics`.
    /// Covers AMD Radeon / Intel dGPUs and Hackintoshes that do not inject SMC `TG*` keys.
    public static func readIOAcceleratorTelemetry() -> GPUTelemetry? {
        var iter: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iter) == kIOReturnSuccess else {
            return nil
        }
        defer { IOObjectRelease(iter) }

        var bestTemp: Double?
        var coreClock: Int?
        var memClock: Int?
        var utilization: Int?

        var service = IOIteratorNext(iter)
        while service != 0 {
            defer {
                IOObjectRelease(service)
                service = IOIteratorNext(iter)
            }
            guard let cfProps = IORegistryEntryCreateCFProperty(service, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0),
                  let stats = cfProps.takeRetainedValue() as? [String: Any]
            else { continue }

            if let tempNum = stats["Temperature(C)"] as? NSNumber {
                let t = tempNum.doubleValue
                if t.isFinite, t > 5, t < 130 {
                    bestTemp = max(bestTemp ?? 0, (t * 10).rounded() / 10)
                }
            }
            if let clk = (stats["Core Clock(MHz)"] as? NSNumber)?.intValue, clk > 0 {
                coreClock = max(coreClock ?? 0, clk)
            }
            if let mclk = (stats["Memory Clock(MHz)"] as? NSNumber)?.intValue, mclk > 0 {
                memClock = max(memClock ?? 0, mclk)
            }
            if let util = (stats["Device Utilization %"] as? NSNumber)?.intValue, (0...100).contains(util) {
                utilization = max(utilization ?? 0, util)
            }
        }

        if bestTemp == nil && coreClock == nil && memClock == nil && utilization == nil {
            return nil
        }
        return GPUTelemetry(
            source: .ioAccelerator,
            temperatureCelsius: bestTemp,
            coreClockMHz: coreClock,
            memoryClockMHz: memClock,
            utilizationPercent: utilization
        )
    }

    static func discoverTemperatureKeys(_ smc: any SMCReaderProtocol) -> [String] {
        let count = smc.keyCount()
        if count > 0 {
            let enumerated = (0..<count).compactMap { smc.key(at: $0) }
                .filter { SensorGroup.group(for: $0) != nil }
            if !enumerated.isEmpty {
                return enumerated
            }
        }
        return knownTemperatureKeys.filter { smc.exists($0) }
    }

    private final class KeyCache: @unchecked Sendable {
        private let lock = NSLock()
        private var keys: [String]?

        func temperatureKeys(_ smc: SMCClient) -> [String] {
            lock.lock()
            defer { lock.unlock() }
            if let keys { return keys }
            let found = Thermals.discoverTemperatureKeys(smc)
            if !found.isEmpty {
                keys = found
            }
            return found
        }
    }
}
