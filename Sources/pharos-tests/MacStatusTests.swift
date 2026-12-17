import Foundation
import PharosCore

func testMacStatus() {
    testMacStatusSystemProfilerParsing()
    testMacStatusNVMeSMARTBufferParsing()
    testMacStatusEnrollmentAndSecurityParsers()
    testMacStatusAppleIDMaskingAndParsing()
    testMacStatusFormatterWidthAndJSON()
    testMacStatusLiveCollectSmoke()
}

private func testMacStatusNVMeSMARTBufferParsing() {
    var buf = [UInt8](repeating: 0, count: 512)
    // Temperature: 306 K => 33°C (little-endian UInt16 at bytes 1..2)
    buf[1] = UInt8(306 & 0xFF)
    buf[2] = UInt8(306 >> 8)
    buf[3] = 100 // Available spare 100%
    buf[5] = 3   // Percentage used 3% => 97% health remaining

    func writeUInt64(_ value: UInt64, at offset: Int) {
        for i in 0..<8 {
            buf[offset + i] = UInt8((value >> (8 * i)) & 0xFF)
        }
    }

    // 20_000_000 units * 512_000 = 10.24 TB read; 40_000_000 * 512_000 = 20.48 TB written
    writeUInt64(20_000_000, at: 32)
    writeUInt64(40_000_000, at: 48)
    writeUInt64(120, at: 112)   // power cycles
    writeUInt64(1052, at: 128)  // power-on hours
    writeUInt64(4, at: 144)     // unsafe shutdowns
    writeUInt64(0, at: 160)     // media errors

    let parsed = MacStatusReader.parseNVMeSMARTBuffer(buf)
    expect(parsed != nil, "NVMe SMART 512-byte log parses cleanly")
    expectEq(parsed?.healthRemainingPercent, 97, "health remaining = 100 - percentageUsed")
    expectEq(parsed?.availableSparePercent, 100, "available spare")
    expectEq(parsed?.temperatureCelsius, 33, "temp Celsius converted from Kelvin")
    expectEq(parsed?.dataReadBytes, 20_000_000 * 512_000, "data read bytes exact")
    expectEq(parsed?.dataWrittenBytes, 40_000_000 * 512_000, "data written bytes exact")
    expectEq(parsed?.powerCycles, 120, "power cycles")
    expectEq(parsed?.powerOnHours, 1052, "power-on hours")
    expectEq(parsed?.unsafeShutdowns, 4, "unsafe shutdowns")
    expectEq(parsed?.mediaErrors, 0, "media errors")
}

private func testMacStatusSystemProfilerParsing() {
    let json = """
    {
      "SPHardwareDataType": [
        {
          "machine_name": "Mac Studio",
          "machine_model": "Mac15,14",
          "chip_type": "Apple M3 Ultra",
          "number_processors": "proc 32:24:8",
          "os_loader_version": "18000.161.10",
          "activation_lock_status": "activation_lock_enabled"
        }
      ],
      "SPDisplaysDataType": [
        {
          "sppci_model": "Apple M3 Ultra",
          "sppci_cores": "80",
          "spdisplays_mtlgpufamilysupport": "spdisplays_metal4",
          "spdisplays_ndrvs": [
            {
              "_name": "DELL U2723QE",
              "_spdisplays_resolution": "1920 x 1080 @ 60.00Hz",
              "spdisplays_pixelresolution": "spdisplays_1920x1080",
              "spdisplays_connection_type": "spdisplays_displayport",
              "spdisplays_main": "spdisplays_yes",
              "spdisplays_online": "spdisplays_yes"
            }
          ]
        }
      ],
      "SPNVMeDataType": [
        {
          "_items": [
            {
              "device_model": "APPLE SSD AP8192Z",
              "size_in_bytes": 8000000000000,
              "smart_status": "Verified",
              "detachable_drive": "no",
              "removable_media": "no"
            }
          ]
        }
      ],
      "SPNetworkDataType": [
        {
          "_name": "Ethernet",
          "interface": "en0",
          "hardware": "Ethernet",
          "IPv6": { "ConfigMethod": "Automatic" }
        },
        {
          "_name": "USB 10/100/1000 LAN",
          "interface": "en8",
          "hardware": "Ethernet",
          "IPv6": { "ConfigMethod": "Automatic" }
        }
      ]
    }
    """
    let parsed = MacStatusReader.parseSystemProfiler(jsonData: Data(json.utf8))
    expect(parsed != nil, "profiler JSON parses cleanly")
    expectEq(parsed?.machineName, "Mac Studio", "machine name")
    expectEq(parsed?.machineModel, "Mac15,14", "machine model")
    expectEq(parsed?.chip, "Apple M3 Ultra", "chip name")
    expectEq(parsed?.cpuCounts?.total, 32, "total CPU cores")
    expectEq(parsed?.cpuCounts?.performance, 24, "P-cores")
    expectEq(parsed?.cpuCounts?.efficiency, 8, "E-cores")
    expectEq(parsed?.gpuCores, 80, "GPU cores")
    expectEq(parsed?.metalVersion, "Metal 4", "Metal version normalized")
    expectEq(parsed?.firmwareVersion, "18000.161.10", "firmware version")
    expectEq(parsed?.activationLockEnabled, true, "activation lock enabled")
    expectEq(parsed?.displays.count, 1, "one online display")
    expectEq(parsed?.displays.first?.isBuiltIn, false, "external display detected")
    expectEq(parsed?.nvmePrimary?.model, "APPLE SSD AP8192Z", "NVMe model")
    expectEq(parsed?.nvmePrimary?.smartStatus, "Verified", "NVMe SMART status")
    expectEq(parsed?.networks.count, 2, "two network interfaces parsed")
    expectEq(parsed?.networks.first?.ipv6AutoConfigured, true, "IPv6 Automatic parsed")

    expectEq(MacStatusReader.parseMetalSupport("spdisplays_metal3"), "Metal 3", "Metal 3 string")
    expectEq(MacStatusReader.parseCPUString("proc 12:6:6")?.performance, 6, "proc string P-cores")
}

private func testMacStatusEnrollmentAndSecurityParsers() {
    let cleanProfiles = """
    Enrolled via DEP: No
    MDM enrollment: No
    """
    let cleanRes = MacStatusReader.parseProfilesEnrollment(output: cleanProfiles)
    expectEq(cleanRes.depEnrolled, false, "DEP not enrolled")
    expectEq(cleanRes.mdmEnrolled, false, "MDM not enrolled")
    expectEq(cleanRes.mdmUserApproved, nil, "MDM user approved nil when unenrolled")

    let managedProfiles = """
    Enrolled via DEP: Yes
    MDM enrollment: Yes (User Approved)
    """
    let managedRes = MacStatusReader.parseProfilesEnrollment(output: managedProfiles)
    expectEq(managedRes.depEnrolled, true, "DEP enrolled")
    expectEq(managedRes.mdmEnrolled, true, "MDM enrolled")
    expectEq(managedRes.mdmUserApproved, true, "MDM user approved")

    expectEq(MacStatusReader.parseCSRUtilStatus(output: "System Integrity Protection status: enabled.\n"), true, "SIP enabled")
    expectEq(MacStatusReader.parseCSRUtilStatus(output: "System Integrity Protection status: disabled.\n"), false, "SIP disabled")
    expectEq(MacStatusReader.parseFDESetupStatus(output: "FileVault is On.\n"), true, "FileVault on")
    expectEq(MacStatusReader.parseFDESetupStatus(output: "FileVault is Off.\n"), false, "FileVault off")
}

private func testMacStatusAppleIDMaskingAndParsing() {
    expectEq(MacStatusReader.maskAppleID("alice@icloud.com"), "a***@icloud.com", "standard email masked")
    expectEq(MacStatusReader.maskAppleID("z@b.com"), "z***@b.com", "single-char email masked")
    expectEq(MacStatusReader.maskAppleID("+8613800138000"), "+8***00", "phone handle masked")

    let plistXML = """
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0">
    <dict>
        <key>Accounts</key>
        <array>
            <dict>
                <key>AccountID</key>
                <string>geeker@icloud.com</string>
                <key>isManagedAppleID</key>
                <false/>
                <key>Services</key>
                <array>
                    <dict>
                        <key>ServiceID</key>
                        <string>FIND_MY_MAC</string>
                        <key>Enabled</key>
                        <true/>
                    </dict>
                    <dict>
                        <key>ServiceID</key>
                        <string>ICLOUD_DRIVE</string>
                        <key>Enabled</key>
                        <true/>
                    </dict>
                </array>
            </dict>
        </array>
    </dict>
    </plist>
    """
    let masked = MacStatusReader.parseMobileMeAccounts(plistData: Data(plistXML.utf8), includeRawAccount: false)
    expectEq(masked.status, .signedIn, "signed in detected")
    expectEq(masked.accounts.count, 1, "one account parsed")
    expectEq(masked.accounts.first?.accountDisplay, "g***@icloud.com", "account masked by default")
    expectEq(masked.accounts.first?.findMyMacEnabled, true, "Find My Mac service detected")
    expectEq(masked.accounts.first?.enabledServiceCount, 2, "two enabled services")

    let raw = MacStatusReader.parseMobileMeAccounts(plistData: Data(plistXML.utf8), includeRawAccount: true)
    expectEq(raw.accounts.first?.accountDisplay, "geeker@icloud.com", "raw account shown only when requested")

    let emptyPlist = """
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0"><dict><key>Accounts</key><array/></dict></plist>
    """
    let signedOut = MacStatusReader.parseMobileMeAccounts(plistData: Data(emptyPlist.utf8))
    expectEq(signedOut.status, .signedOut, "empty Accounts array means signed out")
    expectEq(MacStatusReader.parseMobileMeAccounts(plistData: nil).status, .unavailable, "missing plist means unavailable")
}

private func testMacStatusFormatterWidthAndJSON() {
    expectEq(MacStatusFormatter.displayWidth("芯片"), 4, "CJK two-char display width is 4")
    expectEq(MacStatusFormatter.displayWidth("\u{001B}[32m正常\u{001B}[0m"), 4, "ANSI escapes ignored in display width")

    let snapshot = MacStatusSnapshot(
        hardware: MacHardwareSummary(
            machineName: "MacBook Pro",
            machineModel: "Mac15,6",
            chip: "Apple M3 Pro",
            architecture: "arm64",
            cpuTotalCores: 12,
            cpuPerformanceCores: 6,
            cpuEfficiencyCores: 6,
            cpuLogicalCores: 12,
            gpuName: "Apple M3 Pro",
            gpuCores: 18,
            metalVersion: "Metal 3",
            firmwareVersion: "11881.140.96",
            osVersion: "15.6.1",
            osBuild: "24G90"
        ),
        memory: MacMemorySummary(
            totalBytes: 36 * 1024 * 1024 * 1024,
            usedBytes: 18 * 1024 * 1024 * 1024,
            availableBytes: 18 * 1024 * 1024 * 1024,
            swapUsedBytes: 0,
            pressure: "normal"
        ),
        storage: MacStorageSummary(
            startupName: "Macintosh HD",
            totalBytes: 4_000_000_000_000,
            usedBytes: 500_000_000_000,
            availableBytes: 3_500_000_000_000,
            physicalModel: "APPLE SSD AP4096Z",
            protocolName: "Apple Fabric",
            smartStatus: "Verified",
            smart: MacNVMeSMART(
                healthRemainingPercent: 99,
                availableSparePercent: 100,
                percentageUsed: 1,
                temperatureCelsius: 33,
                dataReadBytes: 37_000_000_000_000,
                dataWrittenBytes: 44_000_000_000_000,
                powerOnHours: 1052,
                powerCycles: 100,
                unsafeShutdowns: 6,
                mediaErrors: 0
            ),
            isInternalSSD: true
        ),
        battery: MacBatterySummary(
            hasBattery: true,
            percent: 85,
            powerSource: "acPower",
            isCharging: false,
            isCharged: false,
            health: "normal",
            healthPercent: 92,
            cycleCount: 110,
            remainingCapacityMah: 4880,
            maxCapacityMah: 5750,
            designCapacityMah: 6249,
            temperatureCelsius: 30.4,
            voltage: 12.15,
            amperageMa: 0,
            watts: 0,
            adapterWatts: 68
        ),
        security: MacSecuritySummary(
            activationLockEnabled: false,
            findMyBound: false,
            depEnrolled: false,
            mdmEnrolled: false,
            sipEnabled: true,
            fileVaultEnabled: true,
            appleIDAccounts: [AppleIDAccountSummary(accountDisplay: "g***@icloud.com", isManaged: false, findMyMacEnabled: false, enabledServiceCount: 3)],
            appleIDReadStatus: .signedIn
        )
    )

    let tableZh = MacStatusFormatter.formatTable(snapshot, language: .zhHans, useColor: false, terminalWidth: 100)
    expect(tableZh.contains("MacBook Pro (Mac15,6) — Apple M3 Pro"), "zh table title")
    expect(tableZh.contains("无监管锁 (DEP: 否 · MDM: 否)"), "zh MDM status")
    expect(tableZh.contains("g***@icloud.com"), "masked Apple ID appears")
    expect(tableZh.contains("110 次循环"), "battery cycles appear")
    expect(tableZh.contains("37 TB"), "SSD read telemetry appears")
    expect(tableZh.contains("44 TB"), "SSD written telemetry appears")
    expect(tableZh.contains("通电 1052 小时"), "SSD power-on hours appear")
    expect(tableZh.contains("4880 / 5750 mAh"), "battery remaining/max capacity appears")

    // Verify all table box lines have identical display width and fit inside terminal width across sizes.
    for width in [60, 80, 100, 120] {
        let rendered = MacStatusFormatter.formatTable(snapshot, language: .zhHans, useColor: true, terminalWidth: width)
        let lines = rendered.split(separator: "\n").map(String.init)
        for line in lines {
            expect(MacStatusFormatter.displayWidth(line) <= width, "line fits within terminal width \(width)")
        }
        let boxLines = lines.map { MacStatusFormatter.stripANSI($0) }
            .filter { $0.hasPrefix("┌") || $0.hasPrefix("│") || $0.hasPrefix("├") || $0.hasPrefix("└") }
        expect(!boxLines.isEmpty, "box frame present at terminalWidth=\(width)")
        let widths = Set(boxLines.map { MacStatusFormatter.displayWidth($0) })
        expectEq(widths.count, 1, "all box lines share identical display width at terminalWidth=\(width)")
    }

    // Ultra-narrow terminal switches to compact stacked layout without horizontal box corruption.
    let narrow = MacStatusFormatter.formatTable(snapshot, language: .zhHans, useColor: false, terminalWidth: 44)
    expect(!narrow.contains("┌"), "narrow terminal avoids wide box frame")
    for line in narrow.split(separator: "\n").map(String.init) {
        expect(MacStatusFormatter.displayWidth(line) <= 44, "narrow line fits within 44 cols")
    }

    let json = MacStatusFormatter.formatJSON(snapshot)
    expect(json.contains("\"machineModel\" : \"Mac15,6\""), "JSON contains machineModel")
    expect(json.contains("\"mdmEnrolled\" : false"), "JSON contains mdmEnrolled")
    expect(json.contains("\"powerOnHours\" : 1052"), "JSON contains NVMe powerOnHours")
}

private func testMacStatusLiveCollectSmoke() {
    let live = MacStatusReader.collect()
    expect(!live.hardware.chip.isEmpty, "live chip non-empty")
    expect(live.hardware.cpuTotalCores > 0, "live CPU cores > 0")
    expect(live.memory != nil, "live memory read succeeds")
    expect(live.storage.totalBytes > 0, "live storage total > 0")
}
