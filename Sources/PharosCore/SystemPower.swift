import Foundation

/// Pure calculation of whole-machine power draw and corresponding battery energy consumption.
/// Kept free of AppKit/SwiftUI/IOKit so all conversions and edge cases are unit-tested.
public struct SystemPowerSummary: Equatable, Sendable {
    public enum SourceKind: String, Sendable, Equatable {
        case smc
        case telemetry
        case batteryDischarge
    }

    public enum LoadLevel: String, Sendable, Equatable {
        case low
        case moderate
        case high
        case peak

        public static func classify(watts: Double?) -> LoadLevel {
            guard let watts else { return .low }
            if watts >= 60.0 { return .peak }
            if watts >= 35.0 { return .high }
            if watts >= 15.0 { return .moderate }
            return .low
        }
    }

    public let systemWatts: Double?
    public let sourceKind: SourceKind?
    public let loadLevel: LoadLevel
    public let hasBattery: Bool
    public let powerFlow: BatteryPowerFlow
    public let batteryPercent: Int
    public let fullCapacityWh: Double?
    public let remainingWh: Double?
    public let actualBatteryWatts: Double
    public let adapterWatts: Int?
    public let adapterInputWatts: Double?
    /// Equivalent battery percentage consumed per hour if sustaining `systemWatts` on battery.
    public let equivalentDrainPercentPerHour: Double?
    /// Actual battery charge/discharge rate in percentage points per hour (0 when passthrough).
    public let actualBatteryRatePercentPerHour: Double?
    /// Estimated battery runtime in minutes if sustaining `systemWatts` on remaining capacity.
    public let estimatedRuntimeMinutes: Int?
    /// Energy consumed per minute in mWh at `systemWatts`.
    public let milliWattHoursPerMinute: Double?

    /// Reference upper bound for visual power bars (connected adapter wattage when >= 30W, else 100W).
    public var referenceMaxWatts: Double {
        if let adapterWatts, adapterWatts >= 30, powerFlow != .onBattery {
            return Double(adapterWatts)
        }
        return max(100.0, systemWatts ?? 100.0)
    }

    public var loadFraction: Double {
        guard let systemWatts, systemWatts > 0, referenceMaxWatts > 0 else { return 0 }
        return min(1.0, max(0.0, systemWatts / referenceMaxWatts))
    }

    public static func evaluate(thermals: ThermalSnapshot?, battery: BatteryReading) -> SystemPowerSummary {
        let flow = BatteryPowerFlow.classify(battery)
        let hasBattery = battery.hasBattery

        let (resolvedWatts, sourceKind): (Double?, SourceKind?) = {
            if let smcWatts = thermals?.systemPowerWatts, smcWatts > 0.1 {
                return (roundTenth(smcWatts), .smc)
            }
            if let loadWatts = battery.systemLoadWatts, loadWatts > 0.1 {
                return (roundTenth(loadWatts), .telemetry)
            }
            if hasBattery, flow == .onBattery, battery.watts > 0.1 {
                return (roundTenth(battery.watts), .batteryDischarge)
            }
            return (nil, nil)
        }()

        let fullWh: Double? = {
            guard hasBattery, battery.maxCapacity > 0, battery.voltage > 1.0 else { return nil }
            return roundTenth(Double(battery.maxCapacity) * battery.voltage / 1000.0)
        }()

        let remWh: Double? = {
            guard hasBattery, battery.voltage > 1.0 else { return nil }
            if battery.remainingCapacity > 0 {
                return roundTenth(Double(battery.remainingCapacity) * battery.voltage / 1000.0)
            }
            if let fullWh {
                return roundTenth(fullWh * Double(max(0, min(100, battery.currentPercent))) / 100.0)
            }
            return nil
        }()

        let actualBatWatts: Double = {
            guard hasBattery else { return 0 }
            if flow == .passthrough { return 0 }
            return roundTenth(battery.watts)
        }()

        let equivPercentPerHour: Double? = {
            guard let w = resolvedWatts, w > 0, let fullWh, fullWh > 0 else { return nil }
            return roundTenth((w / fullWh) * 100.0)
        }()

        let actualBatRate: Double? = {
            guard hasBattery else { return nil }
            if flow == .passthrough { return 0.0 }
            guard actualBatWatts > 0.05, let fullWh, fullWh > 0 else { return nil }
            return roundTenth((actualBatWatts / fullWh) * 100.0)
        }()

        let runtimeMinutes: Int? = {
            guard let w = resolvedWatts, w > 0.5, let remWh, remWh > 0 else { return nil }
            let mins = Int((remWh / w * 60.0).rounded())
            return min(99 * 60, max(1, mins))
        }()

        let mwhPerMin: Double? = resolvedWatts.map { ($0 * 1000.0 / 60.0).rounded() }

        return SystemPowerSummary(
            systemWatts: resolvedWatts,
            sourceKind: sourceKind,
            loadLevel: LoadLevel.classify(watts: resolvedWatts),
            hasBattery: hasBattery,
            powerFlow: flow,
            batteryPercent: battery.currentPercent,
            fullCapacityWh: fullWh,
            remainingWh: remWh,
            actualBatteryWatts: actualBatWatts,
            adapterWatts: battery.adapterWatts,
            adapterInputWatts: battery.systemPowerInWatts.map(roundTenth),
            equivalentDrainPercentPerHour: equivPercentPerHour,
            actualBatteryRatePercentPerHour: actualBatRate,
            estimatedRuntimeMinutes: runtimeMinutes,
            milliWattHoursPerMinute: mwhPerMin
        )
    }

    private static func roundTenth(_ value: Double) -> Double {
        (value * 10).rounded() / 10
    }
}
