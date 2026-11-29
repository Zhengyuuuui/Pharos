import Foundation

/// General health reported by AppleSmartBattery / IOPS.
public enum BatteryHealth: String, Codable, Sendable {
    case normal
    case replaceSoon
    case replaceNow
    case serviceBattery
    case unknown

    public static func from(raw: String) -> BatteryHealth {
        let lower = raw.lowercased()
        if lower.contains("normal") || lower.contains("good") { return .normal }
        if lower.contains("replacesoon") || lower.contains("replace soon") || lower.contains("fair") { return .replaceSoon }
        if lower.contains("replacenow") || lower.contains("replace now") || lower.contains("poor") { return .replaceNow }
        if lower.contains("service") || lower.contains("check battery") || lower.contains("permanent failure") {
            return .serviceBattery
        }
        return .unknown
    }

    /// Reconciles IOPS health strings against AppleSmartBattery hardware status.
    /// macOS IOPS temporarily reports `"Check Battery"` for `kIOPSBatteryHealthKey` while
    /// charging is hardware-inhibited via SMC, even when `BatteryHealthCondition` is empty,
    /// `PermanentFailureStatus == 0`, and capacity is healthy (>= 80%).
    public static func resolve(
        iopsHealth: String?,
        iopsCondition: String?,
        permanentFailureStatus: Int?,
        healthPercent: Int?
    ) -> BatteryHealth {
        if let pfs = permanentFailureStatus, pfs != 0 {
            return .serviceBattery
        }
        let cond = iopsCondition?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !cond.isEmpty {
            let parsedCond = from(raw: cond)
            if parsedCond != .unknown { return parsedCond }
        }
        let rawHealth = iopsHealth?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !rawHealth.isEmpty {
            let parsedHealth = from(raw: rawHealth)
            if parsedHealth == .serviceBattery, cond.isEmpty, (permanentFailureStatus ?? 0) == 0,
               (healthPercent ?? 100) >= 80 {
                return .normal
            }
            if parsedHealth != .unknown { return parsedHealth }
        }
        if let pct = healthPercent {
            return pct < 80 ? .serviceBattery : .normal
        }
        return .unknown
    }
}

/// Power source state (AC adapter, battery, or UPS).
public enum PowerSourceState: String, Codable, Sendable {
    case battery
    case acPower
    case ups
    case unknown

    public static func from(raw: String) -> PowerSourceState {
        let lower = raw.lowercased()
        if lower.contains("ac") || lower.contains("charger") || lower.contains("adapter") { return .acPower }
        if lower.contains("battery") { return .battery }
        if lower.contains("ups") { return .ups }
        return .unknown
    }
}

/// Hardware SMC capabilities detected on this Mac.
public struct BatteryHardwareCapabilities: Equatable, Sendable, Codable {
    /// Apple Silicon primary charge inhibit key (`CHTE`, ui32).
    public var hasCHTE: Bool
    /// Fallback charge inhibit key (`CH0C`, hex_).
    public var hasCH0C: Bool
    /// External power adapter bypass key (`CHIE`, hex_).
    public var hasCHIE: Bool
    /// Secondary external power adapter key (`CH0J`, ui8).
    public var hasCH0J: Bool
    /// MagSafe LED color control key (`ACLC`, ui8).
    public var hasACLC: Bool

    public init(hasCHTE: Bool = false, hasCH0C: Bool = false, hasCHIE: Bool = false, hasCH0J: Bool = false, hasACLC: Bool = false) {
        self.hasCHTE = hasCHTE
        self.hasCH0C = hasCH0C
        self.hasCHIE = hasCHIE
        self.hasCH0J = hasCH0J
        self.hasACLC = hasACLC
    }

    /// Whether this Mac supports hardware-level battery charging inhibition.
    public var isSupported: Bool { hasCHTE || hasCH0C }

    /// Whether this Mac supports forced discharge / adapter bypass.
    public var supportsAdapterBypass: Bool { hasCHIE || hasCH0J }
}

/// Snapshot of the battery state gathered from IOKit and AppleSmartBattery.
public struct BatteryReading: Equatable, Sendable, Codable {
    /// Current State of Charge (0 ... 100).
    public var currentPercent: Int
    /// Remaining capacity in mAh.
    public var remainingCapacity: Int
    /// Maximum capacity at full charge in mAh.
    public var maxCapacity: Int
    /// Original factory design capacity in mAh.
    public var designCapacity: Int
    /// Cycle count.
    public var cycleCount: Int
    /// Temperature in degrees Celsius.
    public var temperatureCelsius: Double
    /// Instantaneous amperage in mA (positive = charging, negative = discharging, 0 = idle).
    public var amperage: Int
    /// Voltage in Volts.
    public var voltage: Double
    /// Instantaneous power in Watts (|amperage * voltage / 1000|).
    public var watts: Double
    /// Whether current is flowing to charge the cells.
    public var isCharging: Bool
    /// Whether battery has reached 100% capacity.
    public var isCharged: Bool
    /// Current power source.
    public var powerSource: PowerSourceState
    /// Connected adapter rated wattage (e.g. 70W, 96W, 140W).
    public var adapterWatts: Int?
    /// Connected adapter descriptive name (e.g. "70W USB-C Power Adapter").
    public var adapterName: String?
    /// Estimated minutes remaining (-1 or nil if calculating / not applicable).
    public var timeRemainingMinutes: Int?
    /// Battery health assessment.
    public var health: BatteryHealth
    /// Health condition percent (maxCapacity * 100 / designCapacity, clamped 0 ... 100).
    public var healthPercent: Int
    /// Whether Apple's Optimized Battery Charging is currently reported as engaged.
    public var optimizedChargingEngaged: Bool
    /// macOS native battery charge limit percentage if enforced by system (e.g. 80 in macOS Sequoia).
    public var systemChargeLimit: Int?
    /// macOS native battery charge limit reason (e.g. "optimizedChargeLimit").
    public var systemChargeLimitReason: String?
    /// Raw NotChargingReason bitmask from AppleSmartBattery (Bit 24 / 16777216 = software limit holding).
    public var notChargingReason: Int?
    /// Physical settling delay in seconds reported by the PMU (typically 120s).
    public var postChargeWaitSeconds: Int?
    /// Whole-machine load reported by AppleSmartBattery PowerTelemetryData (Watts).
    public var systemLoadWatts: Double?
    /// Adapter power input reported by AppleSmartBattery PowerTelemetryData (Watts).
    public var systemPowerInWatts: Double?

    public init(
        currentPercent: Int = 100,
        remainingCapacity: Int = 0,
        maxCapacity: Int = 0,
        designCapacity: Int = 0,
        cycleCount: Int = 0,
        temperatureCelsius: Double = 25.0,
        amperage: Int = 0,
        voltage: Double = 0.0,
        watts: Double = 0.0,
        isCharging: Bool = false,
        isCharged: Bool = true,
        powerSource: PowerSourceState = .acPower,
        adapterWatts: Int? = nil,
        adapterName: String? = nil,
        timeRemainingMinutes: Int? = nil,
        health: BatteryHealth = .normal,
        healthPercent: Int = 100,
        optimizedChargingEngaged: Bool = false,
        systemChargeLimit: Int? = nil,
        systemChargeLimitReason: String? = nil,
        notChargingReason: Int? = nil,
        postChargeWaitSeconds: Int? = nil,
        systemLoadWatts: Double? = nil,
        systemPowerInWatts: Double? = nil
    ) {
        self.currentPercent = currentPercent
        self.remainingCapacity = remainingCapacity
        self.maxCapacity = maxCapacity
        self.designCapacity = designCapacity
        self.cycleCount = cycleCount
        self.temperatureCelsius = temperatureCelsius
        self.amperage = amperage
        self.voltage = voltage
        self.watts = watts
        self.isCharging = isCharging
        self.isCharged = isCharged
        self.powerSource = powerSource
        self.adapterWatts = adapterWatts
        self.adapterName = adapterName
        self.timeRemainingMinutes = timeRemainingMinutes
        self.health = health
        self.healthPercent = healthPercent
        self.optimizedChargingEngaged = optimizedChargingEngaged
        self.systemChargeLimit = systemChargeLimit
        self.systemChargeLimitReason = systemChargeLimitReason
        self.notChargingReason = notChargingReason
        self.postChargeWaitSeconds = postChargeWaitSeconds
        self.systemLoadWatts = systemLoadWatts
        self.systemPowerInWatts = systemPowerInWatts
    }

    /// Whether an internal battery is installed on this Mac (e.g. MacBook Pro / Air).
    public var hasBattery: Bool { designCapacity > 0 || maxCapacity > 0 }

    /// Whether macOS native power management (PowerUIAgent / battlimit) has active limits or holds that may conflict with Pharos.
    public var hasSystemLimitConflict: Bool {
        optimizedChargingEngaged || systemChargeLimit != nil || (notChargingReason == 16777216 && !isCharging)
    }

    /// Whether the battery is temporarily held by a software limit (Bit 24 = 16777216).
    public var isSoftwareInhibited: Bool {
        notChargingReason == 16777216
    }
}

/// User's requested charging mode.
public enum BatteryMode: Equatable, Sendable, Codable {
    /// macOS manages charging automatically (default 100%).
    case system
    /// Hold battery charge at maximum percentage (e.g. 80%) with hysteresis.
    case limit(maxPercent: Int)
    /// Temporary manual override: charge to 100% full now.
    case full
    /// Run on battery power even while connected to adapter (force discharge).
    case discharge
}

/// Visual progress representation matching macOS 15 style.
public enum ChargingProgress: Equatable, Sendable, Codable {
    /// Operating on battery power.
    case onBattery
    /// Connected to adapter and charging towards target percentage.
    case charging(target: Int)
    /// Connected to adapter, battery held at limit, not charging (Native "小插头").
    case holding(limit: Int)
    /// Connected to adapter, battery 100% full, not charging.
    case fullyCharged
}

/// Where power actually flows, judged from the measured cell current (AppleSmartBattery
/// `Amperage`) and the IOPS power-source state — never from the percentage alone.
public enum BatteryPowerFlow: Equatable, Sendable {
    /// Adapter connected and cell current ≈ 0 mA: adapter powers the logic board directly.
    case passthrough
    /// Adapter connected and current flowing into the cells.
    case charging
    /// Adapter connected but the cells are discharging (load exceeds adapter output).
    case supplementing
    /// Running on battery.
    case onBattery

    /// Sensor noise around 0 mA on Apple Silicon is a few mA; anything inside this band is idle.
    public static let idleToleranceMilliamps = 30

    public static func classify(_ r: BatteryReading) -> BatteryPowerFlow {
        guard r.powerSource == .acPower else { return .onBattery }
        if r.amperage > idleToleranceMilliamps { return .charging }
        if r.amperage < -idleToleranceMilliamps { return .supplementing }
        return .passthrough
    }
}
