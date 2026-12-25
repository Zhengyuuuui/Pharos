import Foundation
import PharosCore

func testSMCCodec() {
    expectEq(SMCCodec.fourCC("FNum"), 0x464E_756D, "fourCC")
    expectEq(SMCCodec.string(0x464E_756D), "FNum", "fourCC back to string")
    expectEq(SMCCodec.float([0x00, 0x00, 0x48, 0x42]), 50, "flt little-endian 50.0")
    expectEq(SMCCodec.bytes(2317), [0x00, 0xD0, 0x10, 0x45], "float → bytes")
    expectEq(SMCCodec.float(SMCCodec.bytes(6800)), 6800, "float round-trip")
    expectEq(SMCCodec.ioft([0x00, 0x80, 0x2D, 0x00, 0, 0, 0, 0]), 45.5, "ioft 16.16")
    expectEq(SMCCodec.fpe2([0x1A, 0x90]), 1700.0, "fpe2 14.2 fixed point (1700 RPM)")
    expectEq(SMCCodec.sp78([0x2D, 0x80]), 45.5, "sp78 signed 7.8 positive (45.5°C)")
    expectEq(SMCCodec.sp78([0xFD, 0x00]), -3.0, "sp78 signed 7.8 negative (-3.0°C)")
    expectEq(SMCCodec.float(SMCClient.Value(type: "sp78", bytes: [0x44, 0x40])), 68.25, "SMCCodec.float dispatches sp78")
    expectEq(SMCCodec.float(SMCClient.Value(type: "sp4b", bytes: [0x20, 0x00])), 4.0, "SMCCodec.float dispatches sp4b")
    expectEq(SMCCodec.float(SMCClient.Value(type: "fp88", bytes: [0x14, 0x80])), 20.5, "SMCCodec.float dispatches fp88")
    expectEq(SMCCodec.float(SMCClient.Value(type: "ui8 ", bytes: [2])), 2.0, "SMCCodec.float dispatches ui8")
    expectEq(SMCCodec.float(SMCClient.Value(type: "ui16", bytes: [0x00, 0x03])), 3.0, "SMCCodec.float dispatches ui16")
    expectEq(SMCCodec.encode(1700, type: "fpe2", size: 2), [0x1A, 0x90], "encode fpe2 target RPM")
    expectEq(SMCCodec.encode(2317, type: "flt ", size: 4), [0x00, 0xD0, 0x10, 0x45], "encode flt target RPM")
    expectEq(SMCCodec.float([1, 2, 3]), nil, "wrong size → nil")
}

private struct MockIntelSMC: SMCReaderProtocol {
    let values: [String: SMCClient.Value]
    let enumeratedKeys: [String]?

    func read(_ key: String) -> SMCClient.Value? { values[key] }
    func exists(_ key: String) -> Bool { values[key] != nil }
    func keyCount() -> Int { enumeratedKeys?.count ?? 0 }
    func key(at index: Int) -> String? {
        guard let enumeratedKeys, index >= 0, index < enumeratedKeys.count else { return nil }
        return enumeratedKeys[index]
    }
    func readFloat(_ key: String) -> Float? { values[key].flatMap(SMCCodec.float) }
    func readUInt8(_ key: String) -> UInt8? { values[key]?.bytes.first }
    func readInt(_ key: String) -> Int? { values[key].flatMap(SMCCodec.int) }
}

func testIntelSMCFallbacks() {
    // Classic Intel sensor prefixes
    expectEq(SensorGroup.group(for: "TM0P"), .memory, "Intel memory proximity TM0P")
    expectEq(SensorGroup.group(for: "TPCD"), .power, "Intel power TPCD")
    expectEq(SensorGroup.group(for: "TP0P"), .power, "Intel VRM power TP0P")
    expectEq(SensorGroup.group(for: "TH1P"), .ssd, "Intel SSD bay TH1P")
    expectEq(SensorGroup.group(for: "Ts0P"), .ambient, "Intel palm rest Ts0P")

    // 1. Classic Intel Mac: FNum + fpe2 fans + FS! bitmask + sp78 temps + PDTR watts
    let intelMac = MockIntelSMC(
        values: [
            "FNum": SMCClient.Value(type: "ui8 ", bytes: [2]),
            "FS! ": SMCClient.Value(type: "ui16", bytes: [0x00, 0x02]), // fan 0 system, fan 1 manual
            "F0Ac": SMCClient.Value(type: "fpe2", bytes: [0x1F, 0x40]), // 2000 RPM
            "F0Tg": SMCClient.Value(type: "fpe2", bytes: [0x1F, 0x40]),
            "F0Mn": SMCClient.Value(type: "fpe2", bytes: [0x14, 0x50]), // 1300 RPM
            "F0Mx": SMCClient.Value(type: "fpe2", bytes: [0x5D, 0xC0]), // 6000 RPM
            "F1Ac": SMCClient.Value(type: "fpe2", bytes: [0x2E, 0xE0]), // 3000 RPM
            "F1Tg": SMCClient.Value(type: "fpe2", bytes: [0x2E, 0xE0]),
            "F1Mn": SMCClient.Value(type: "fpe2", bytes: [0x13, 0x88]), // 1250 RPM
            "F1Mx": SMCClient.Value(type: "fpe2", bytes: [0x55, 0xF0]), // 5500 RPM
            "TC0P": SMCClient.Value(type: "sp78", bytes: [0x46, 0x80]), // 70.5°C
            "TG0D": SMCClient.Value(type: "sp78", bytes: [0x3E, 0x00]), // 62.0°C
            "TM0P": SMCClient.Value(type: "sp78", bytes: [0x31, 0x00]), // 49.0°C
            "TH0P": SMCClient.Value(type: "sp78", bytes: [0x29, 0x00]), // 41.0°C
            "TB0T": SMCClient.Value(type: "sp78", bytes: [0x21, 0x80]), // 33.5°C
            "TPCD": SMCClient.Value(type: "sp78", bytes: [0x34, 0x00]), // 52.0°C
            "TA0P": SMCClient.Value(type: "sp78", bytes: [0x1E, 0x00]), // 30.0°C
            "PDTR": SMCClient.Value(type: "sp78", bytes: [0x23, 0x80]), // 35.5 W
        ],
        enumeratedKeys: ["TC0P", "TG0D", "TM0P", "TH0P", "TB0T", "TPCD", "TA0P"]
    )
    let intelSnap = Thermals.readSnapshot(from: intelMac)
    expect(intelSnap != nil, "classic Intel Mac produces snapshot")
    expectEq(intelSnap?.fans.count, 2, "2 Intel fans parsed")
    expectEq(intelSnap?.fans.first?.actualRPM, 2000, "fan 0 fpe2 RPM parsed")
    expectEq(intelSnap?.fans.first?.mode, .system, "FS! bit 0 clear -> .system")
    expectEq(intelSnap?.fans.last?.mode, .manual, "FS! bit 1 set -> .manual")
    expectEq(intelSnap?.groups[.cpu], 70.5, "Intel sp78 CPU temperature parsed")
    expectEq(intelSnap?.groups[.gpu], 62.0, "Intel sp78 GPU temperature parsed")
    expectEq(intelSnap?.groups[.memory], 49.0, "Intel sp78 Memory temperature parsed")
    expectEq(intelSnap?.groups[.ssd], 41.0, "Intel sp78 SSD temperature parsed")
    expectEq(intelSnap?.groups[.battery], 33.5, "Intel sp78 Battery temperature parsed")
    expectEq(intelSnap?.groups[.power], 52.0, "Intel sp78 Power temperature parsed")
    expectEq(intelSnap?.groups[.ambient], 30.0, "Intel sp78 Ambient temperature parsed")
    expectEq(intelSnap?.systemPowerWatts, 35.5, "Intel PDTR power watts parsed")

    // 2. Fanless Intel Mac / missing FNum + blocked #KEY enumeration still reads fallback sensors
    let fanlessNoKeyEnum = MockIntelSMC(
        values: [
            "TC0P": SMCClient.Value(type: "sp78", bytes: [0x40, 0x00]), // 64.0°C
            "TB0T": SMCClient.Value(type: "sp78", bytes: [0x20, 0x00]), // 32.0°C
        ],
        enumeratedKeys: nil
    )
    let fanlessSnap = Thermals.readSnapshot(from: fanlessNoKeyEnum)
    expect(fanlessSnap != nil, "fanless Intel Mac without FNum still returns temperatures")
    expectEq(fanlessSnap?.fans.count, 0, "fanless Mac has 0 fans")
    expectEq(fanlessSnap?.groups[.cpu], 64.0, "fallback key probing reads sp78 CPU temp")
    expectEq(fanlessSnap?.groups[.battery], 32.0, "fallback key probing reads sp78 Battery temp")

    // 3. Empty SMC still returns nil cleanly
    let emptySMC = MockIntelSMC(values: [:], enumeratedKeys: nil)
    expect(Thermals.readSnapshot(from: emptySMC) == nil, "empty SMC returns nil")

    // 4. Intel Mac mini integrated GPU (TCGC / TCGc / TC0G) routes to .gpu instead of .cpu
    expectEq(SensorGroup.group(for: "TCGC"), .gpu, "TCGC routes to .gpu")
    expectEq(SensorGroup.group(for: "TCGc"), .gpu, "TCGc routes to .gpu")
    expectEq(SensorGroup.group(for: "TC0G"), .gpu, "TC0G routes to .gpu")
    expectEq(SensorGroup.group(for: "TC0C"), .cpu, "TC0C remains .cpu")
    let macMiniSMC = MockIntelSMC(
        values: [
            "FNum": SMCClient.Value(type: "ui8 ", bytes: [1]),
            "F0Ac": SMCClient.Value(type: "fpe2", bytes: [0x1A, 0x90]),
            "TC0C": SMCClient.Value(type: "sp78", bytes: [0x45, 0x00]), // 69.0°C CPU
            "TCGC": SMCClient.Value(type: "sp78", bytes: [0x3D, 0x80]), // 61.5°C iGPU
        ],
        enumeratedKeys: nil
    )
    let macMiniSnap = Thermals.readSnapshot(from: macMiniSMC)
    expectEq(macMiniSnap?.groups[.cpu], 69.0, "Mac mini CPU core temp")
    expectEq(macMiniSnap?.groups[.gpu], 61.5, "Mac mini iGPU TCGC routed to GPU tile")
    expectEq(macMiniSnap?.gpuTelemetry?.source, .smc, "TCGC counted as SMC GPU source")

    // 5. Hackintosh AMD dGPU fallback via IOAccelerator when SMC lacks TG* keys
    let hackintoshSMC = MockIntelSMC(
        values: [
            "FNum": SMCClient.Value(type: "ui8 ", bytes: [1]),
            "F0Ac": SMCClient.Value(type: "fpe2", bytes: [0x17, 0x70]),
            "TC0P": SMCClient.Value(type: "sp78", bytes: [0x38, 0x00]), // 56.0°C
        ],
        enumeratedKeys: ["TC0P"]
    )
    let accelGPU = GPUTelemetry(
        source: .ioAccelerator,
        temperatureCelsius: 59.4,
        coreClockMHz: 1820,
        memoryClockMHz: 1000,
        utilizationPercent: 34
    )
    let hackSnap = Thermals.readSnapshot(from: hackintoshSMC, ioAcceleratorTelemetry: accelGPU)
    expectEq(hackSnap?.groups[.gpu], 59.4, "Hackintosh IOAccelerator GPU temp populates .gpu")
    expectEq(hackSnap?.gpuTelemetry?.source, .ioAccelerator, "GPU telemetry source reflects ioAccelerator")
    expectEq(hackSnap?.gpuTelemetry?.coreClockMHz, 1820, "GPU core clock retained")

    // 6. Multi-GPU + DIMM Memory + cleanCPUBrand parsing for detail popovers
    expectEq(
        ThermalHardwareProfile.cleanCPUBrand("Intel(R) Core(TM) i7-8700B CPU @ 3.20GHz"),
        "Intel Core i7-8700B @ 3.20GHz",
        "cleanCPUBrand normalizes Intel brand string"
    )
    let intelProfilerJSON = Data("""
    {
      "SPHardwareDataType": [
        {
          "machine_name": "Mac mini",
          "machine_model": "Macmini8,1",
          "cpu_type": "6-Core Intel Core i7",
          "number_processors": "6"
        }
      ],
      "SPDisplaysDataType": [
        {
          "sppci_model": "Intel UHD Graphics 630",
          "spdisplays_vram_shared": "1536 MB",
          "spdisplays_mtlgpufamilysupport": "spdisplays_metal3",
          "spdisplays_vendor": "sppci_vendor_Intel",
          "sppci_bus": "spdisplays_builtin"
        },
        {
          "sppci_model": "AMD Radeon RX 6800 XT",
          "spdisplays_vram": "16 GB",
          "spdisplays_mtlgpufamilysupport": "spdisplays_metal3",
          "spdisplays_vendor": "sppci_vendor_AMD",
          "sppci_bus": "spdisplays_pcie"
        }
      ],
      "SPMemoryDataType": [
        {
          "_items": [
            { "dimm_size": "16 GB", "dimm_type": "DDR4", "dimm_speed": "2667 MHz", "dimm_manufacturer": "Micron" },
            { "dimm_size": "16 GB", "dimm_type": "DDR4", "dimm_speed": "2667 MHz", "dimm_manufacturer": "Micron" }
          ]
        }
      ]
    }
    """.utf8)
    let parsedIntel = MacStatusReader.parseSystemProfiler(jsonData: intelProfilerJSON)
    expectEq(parsedIntel?.gpus.count, 2, "parses both iGPU and Hackintosh/eGPU dGPU")
    expectEq(parsedIntel?.gpus.last?.vram, "16 GB", "parses dGPU VRAM")
    expectEq(parsedIntel?.memoryDetail?.dimmType, "DDR4", "parses Intel/Hackintosh DIMM type")
    expectEq(parsedIntel?.memoryDetail?.speed, "2667 MHz", "parses Intel/Hackintosh DIMM speed")
    expectEq(parsedIntel?.memoryDetail?.slotSummary, "2/2 (16 GB + 16 GB)", "parses populated DIMM slots")

    let builtProfile = ThermalHardwareProfile.buildProfile(
        fast: ThermalHardwareProfile(
            machineName: "Mac",
            machineModel: "Macmini8,1",
            chipName: "Intel Core i7-8700B @ 3.20GHz",
            architecture: "x86_64",
            smcEnvironment: .virtualSMC,
            cpuTotalCores: 6,
            cpuLogicalCores: 12,
            osVersion: "15.2.0",
            osBuild: "24C101"
        ),
        profiler: parsedIntel,
        smart: nil
    )
    expectEq(builtProfile.chipName, "Intel Core i7-8700B @ 3.20GHz", "prefers full x86_64 CPU model")
    expectEq(builtProfile.isHackintosh, true, "VirtualSMC flagged as Hackintosh")
    expectEq(builtProfile.gpus.count, 2, "multi-GPU carried into ThermalHardwareProfile")
}

func testThermalGrouping() {
    // Keys and values seen on this M3 Pro, plus junk the SMC also returns.
    let raw: [String: Float] = [
        "Tp05": 55.2, "Tp0E": 62.4, "Te06": 56, "TCMz": 73.1,
        "Tg05": 47.7, "Tg0D": 46,
        "TRDX": 44, "TH0x": 32, "TB0T": 30.6, "TPD0": 41, "TaLP": 36.9,
        "Ta05": -3, "Tz11": 0, "TVHC": 7, "Tf16": 80,
    ]
    let g = ThermalSnapshot.groupTemperatures(raw)
    expectEq(g[.cpu], 73.1, "CPU = hottest of TC/Tp/Te")
    expectEq(g[.gpu], 47.7, "GPU")
    expectEq(g[.memory], 44, "memory")
    expectEq(g[.ssd], 32, "SSD")
    expectEq(g[.battery], 30.6, "battery")
    expectEq(g[.power], 41, "power (TP, not Tp)")
    expectEq(g[.ambient], 36.9, "ambient; negative Ta05 dropped")
    expectEq(SensorGroup.group(for: "Tz11"), nil, "unknown prefixes aren't guessed")
    expectEq(SensorGroup.group(for: "Tf16"), nil, "Tf isn't a known group")

    let snap = ThermalSnapshot(fans: [], groups: g)
    expectEq(snap.peakChipTemperature, 73.1, "peak chip temperature = max(CPU, GPU)")

    let fan = FanReading(index: 0, actualRPM: 3400, targetRPM: 3400, minRPM: 2317, maxRPM: 6800, mode: .system)
    expectEq(fan.fraction, 0.5, "fraction of max")
    expectEq(FanReading.mode(3), .system, "mode 3 = system")
    expectEq(FanReading.mode(1), .manual, "mode 1 = manual")
}

func testThermalsLive() {
    // Read-only; skipped silently on machines without an SMC (CI VMs).
    guard let snap = Thermals.read() else { return }
    expect(snap.fans.allSatisfy { $0.maxRPM >= $0.minRPM }, "live: fan ranges are sane")
    expect((snap.peakChipTemperature ?? 50) > 5, "live: chip temperature is plausible")
    if let watts = snap.systemPowerWatts {
        expect(watts > 0.1 && watts < 500, "live: system power watts is plausible (\(watts) W)")
    }
}

func testSystemPowerSummary() {
    expectEq(ThermalSnapshot.sanitizePowerWatts(nil), nil, "nil power returns nil")
    expectEq(ThermalSnapshot.sanitizePowerWatts(0.05), nil, "sub-noise power filtered out")
    expectEq(ThermalSnapshot.sanitizePowerWatts(650.0), nil, "implausible high power filtered out")
    expectEq(ThermalSnapshot.sanitizePowerWatts(.nan), nil, "NaN power filtered out")
    expectEq(ThermalSnapshot.sanitizePowerWatts(23.46), 23.5, "power rounded to 0.1W")

    // 1. SMC PSTR + AC passthrough (0W actual battery drain, valid equivalent rate)
    let smcSnap = ThermalSnapshot(fans: [], groups: [.cpu: 58.0], systemPowerWatts: 20.0)
    let passthroughBattery = BatteryReading(
        currentPercent: 80,
        remainingCapacity: 4800,
        maxCapacity: 6000,
        designCapacity: 6249,
        amperage: 0,
        voltage: 12.5, // full = 75.0 Wh, rem = 60.0 Wh
        watts: 0.0,
        isCharging: false,
        isCharged: false,
        powerSource: .acPower,
        adapterWatts: 70,
        systemLoadWatts: 18.0,
        systemPowerInWatts: 20.2
    )
    let passthroughSummary = SystemPowerSummary.evaluate(thermals: smcSnap, battery: passthroughBattery)
    expectEq(passthroughSummary.systemWatts, 20.0, "SMC PSTR overrides telemetry fallback")
    expectEq(passthroughSummary.sourceKind, .smc, "source kind is smc")
    expectEq(passthroughSummary.loadLevel, .moderate, "20W is moderate load")
    expectEq(passthroughSummary.powerFlow, .passthrough, "0mA on AC is passthrough")
    expectEq(passthroughSummary.fullCapacityWh, 75.0, "6000mAh * 12.5V = 75.0 Wh")
    expectEq(passthroughSummary.remainingWh, 60.0, "4800mAh * 12.5V = 60.0 Wh")
    expectEq(passthroughSummary.actualBatteryWatts, 0.0, "passthrough drains 0W from battery")
    expectEq(passthroughSummary.actualBatteryRatePercentPerHour, 0.0, "passthrough drains 0%/h")
    expectEq(passthroughSummary.equivalentDrainPercentPerHour, 26.7, "20W / 75Wh * 100 = 26.7%/h")
    expectEq(passthroughSummary.estimatedRuntimeMinutes, 180, "60Wh / 20W = 180 min")
    expectEq(passthroughSummary.milliWattHoursPerMinute, 333.0, "20W = 333 mWh/min")
    expectEq(passthroughSummary.adapterInputWatts, 20.2, "adapter input rounded")

    // 2. Fallback to PMU PowerTelemetryData when SMC PSTR is absent
    let noPowerSnap = ThermalSnapshot(fans: [], groups: [.cpu: 62.0], systemPowerWatts: nil)
    let telemetrySummary = SystemPowerSummary.evaluate(thermals: noPowerSnap, battery: passthroughBattery)
    expectEq(telemetrySummary.systemWatts, 18.0, "falls back to PowerTelemetryData.SystemLoad")
    expectEq(telemetrySummary.sourceKind, .telemetry, "source kind is telemetry")

    // 3. On battery discharging fallback (no SMC, no PowerTelemetryData)
    let onBattery = BatteryReading(
        currentPercent: 60,
        remainingCapacity: 3600,
        maxCapacity: 6000,
        designCapacity: 6249,
        amperage: -3000,
        voltage: 12.0, // full = 72.0 Wh, rem = 43.2 Wh
        watts: 36.0,
        isCharging: false,
        isCharged: false,
        powerSource: .battery
    )
    let batSummary = SystemPowerSummary.evaluate(thermals: nil, battery: onBattery)
    expectEq(batSummary.systemWatts, 36.0, "on-battery discharge fallback = 36.0W")
    expectEq(batSummary.sourceKind, .batteryDischarge, "source kind is batteryDischarge")
    expectEq(batSummary.loadLevel, .high, "36W is high load")
    expectEq(batSummary.powerFlow, .onBattery, "battery power source")
    expectEq(batSummary.actualBatteryWatts, 36.0, "actual battery draw 36W")
    expectEq(batSummary.actualBatteryRatePercentPerHour, 50.0, "36W / 72Wh = 50.0%/h")
    expectEq(batSummary.equivalentDrainPercentPerHour, 50.0, "equivalent rate matches on battery")
    expectEq(batSummary.estimatedRuntimeMinutes, 72, "43.2Wh / 36W = 1.2h = 72 min")

    // 4. Desktop Mac without battery
    let desktopSnap = ThermalSnapshot(fans: [], groups: [.cpu: 55.0], systemPowerWatts: 68.4)
    let desktopBattery = BatteryReading(designCapacity: 0)
    let desktopSummary = SystemPowerSummary.evaluate(thermals: desktopSnap, battery: desktopBattery)
    expectEq(desktopSummary.hasBattery, false, "desktop has no battery")
    expectEq(desktopSummary.systemWatts, 68.4, "desktop SMC PSTR read")
    expectEq(desktopSummary.loadLevel, .peak, "68.4W is peak load")
    expectEq(desktopSummary.equivalentDrainPercentPerHour, nil, "desktop has no battery percent rate")
    expectEq(desktopSummary.estimatedRuntimeMinutes, nil, "desktop has no battery runtime")
}

func testFanGaugeScale() {
    let scale = FanGaugeScale(minRPM: 2317, maxRPM: 6800)
    expectEq(scale.maxScale, 7000, "6800 rounded to next 1000 = 7000")
    expectEq(scale.redlineRPM, 5700, "85% of 6800 = 5780 rounded to 5700")
    expectEq(scale.startAngle, 225.0, "startAngle default 225 (7:30 bottom-left)")
    expectEq(scale.sweepAngle, 270.0, "sweepAngle default 270")
    expectEq(scale.circleRotationAngle, 135.0, "circleRotationAngle = 225 - 90 = 135")

    // Progress fractions
    expectEq(scale.fraction(for: 0), 0.0, "fraction 0 RPM = 0")
    expectEq(scale.fraction(for: 3500), 0.5, "fraction 3500 RPM on 7000 = 0.5")
    expectEq(scale.fraction(for: 7000), 1.0, "fraction 7000 RPM = 1.0")
    expectEq(scale.fraction(for: 8000), 1.0, "fraction over maxScale clamped to 1.0")

    // Angles: 225° (7:30 0 RPM) -> 360° (12:00 Top Dead Center) -> 495° (4:30 Max RPM)
    expectEq(scale.angle(for: 0), 225.0, "angle at 0 RPM = 225 deg (7:30 start)")
    expectEq(scale.angle(for: 3500), 360.0, "angle at 3500 RPM = 360 deg (top dead center, 12 o'clock)")
    expectEq(scale.angle(for: 7000), 495.0, "angle at 7000 RPM = 495 deg (4:30 finish)")

    // Redline checking
    expect(!scale.isRedline(rpm: 3000), "3000 RPM not redline")
    expect(!scale.isRedline(rpm: 5699), "5699 RPM not redline")
    expect(scale.isRedline(rpm: 5700), "5700 RPM is redline")
    expect(scale.isRedline(rpm: 6800), "6800 RPM is redline")

    // Ticks
    expectEq(scale.majorTicks.count, 8, "8 major ticks: 0k to 7k")
    expectEq(scale.majorTicks.first, 0, "first major tick is 0")
    expectEq(scale.majorTicks.last, 7000, "last major tick is 7000")
    expectEq(scale.mediumTicks.count, 7, "7 medium ticks: 500 to 6500")
    expectEq(scale.minorTicksCount, 70, "70 minor ticks at 100-rpm increments")
    expectEq(scale.minorTickRPM(at: 10), 1000, "minor tick index 10 is 1000 RPM")

    // Single-fan / desktop Mac RPM ranges (Mac mini ~1700-4900, Mac Studio ~1300-3500)
    let miniScale = FanGaugeScale(minRPM: 1700, maxRPM: 4900)
    expectEq(miniScale.maxScale, 5000, "Mac mini 4900 maxRPM scales dial to 5000")
    expectEq(miniScale.fraction(for: 4900), 0.98, "4900 RPM reaches 98% of Mac mini dial")
    let studioScale = FanGaugeScale(minRPM: 1300, maxRPM: 3500)
    expectEq(studioScale.maxScale, 4000, "Mac Studio 3500 maxRPM scales dial to 4000")
    expectEq(studioScale.redlineRPM, 2900, "Mac Studio redline at 85% of 3500 = 2900 RPM")

    // Single-fan desktop silent lag detection (Mac mini pinned at 1700 RPM min while hot)
    let miniThermals = ThermalSnapshot(
        fans: [FanReading(index: 0, actualRPM: 1720, targetRPM: 1700, minRPM: 1700, maxRPM: 4900, mode: .system)],
        groups: [.cpu: 82.0, .gpu: 70.0]
    )
    let miniReport = ThermalDoctor.diagnose(
        thermals: miniThermals,
        thermalState: .fair,
        processes: [],
        battery: nil
    )
    expectEq(miniReport.isFanLagging, true, "desktop Mac mini fan pinned near 1700 RPM min at 82°C flags fan lag")
}

