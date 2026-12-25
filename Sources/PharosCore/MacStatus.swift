import Darwin
import Foundation
import IOKit

// MARK: - Snapshot Models

public struct MacHardwareSummary: Equatable, Codable, Sendable {
    public var machineName: String
    public var machineModel: String
    public var chip: String
    public var architecture: String
    public var cpuTotalCores: Int
    public var cpuPerformanceCores: Int?
    public var cpuEfficiencyCores: Int?
    public var cpuLogicalCores: Int
    public var gpuName: String?
    public var gpuCores: Int?
    public var metalVersion: String?
    public var firmwareVersion: String?
    public var osVersion: String
    public var osBuild: String

    public init(
        machineName: String = "Mac",
        machineModel: String = "",
        chip: String = "",
        architecture: String = "",
        cpuTotalCores: Int = 0,
        cpuPerformanceCores: Int? = nil,
        cpuEfficiencyCores: Int? = nil,
        cpuLogicalCores: Int = 0,
        gpuName: String? = nil,
        gpuCores: Int? = nil,
        metalVersion: String? = nil,
        firmwareVersion: String? = nil,
        osVersion: String = "",
        osBuild: String = ""
    ) {
        self.machineName = machineName
        self.machineModel = machineModel
        self.chip = chip
        self.architecture = architecture
        self.cpuTotalCores = cpuTotalCores
        self.cpuPerformanceCores = cpuPerformanceCores
        self.cpuEfficiencyCores = cpuEfficiencyCores
        self.cpuLogicalCores = cpuLogicalCores
        self.gpuName = gpuName
        self.gpuCores = gpuCores
        self.metalVersion = metalVersion
        self.firmwareVersion = firmwareVersion
        self.osVersion = osVersion
        self.osBuild = osBuild
    }
}

public struct MacMemorySummary: Equatable, Codable, Sendable {
    public var totalBytes: UInt64
    public var usedBytes: UInt64
    public var availableBytes: UInt64
    public var swapUsedBytes: UInt64
    public var pressure: String

    public init(
        totalBytes: UInt64,
        usedBytes: UInt64,
        availableBytes: UInt64,
        swapUsedBytes: UInt64,
        pressure: String
    ) {
        self.totalBytes = totalBytes
        self.usedBytes = usedBytes
        self.availableBytes = availableBytes
        self.swapUsedBytes = swapUsedBytes
        self.pressure = pressure
    }

    public var availablePercent: Int {
        guard totalBytes > 0 else { return 0 }
        return Int((Double(availableBytes) / Double(totalBytes) * 100.0).rounded())
    }
}

public struct MacVolumeBrief: Equatable, Codable, Sendable {
    public var name: String
    public var kind: String
    public var totalBytes: UInt64
    public var usedBytes: UInt64
    public var availableBytes: UInt64
    public var connection: String?

    public init(
        name: String,
        kind: String,
        totalBytes: UInt64,
        usedBytes: UInt64,
        availableBytes: UInt64,
        connection: String? = nil
    ) {
        self.name = name
        self.kind = kind
        self.totalBytes = totalBytes
        self.usedBytes = usedBytes
        self.availableBytes = availableBytes
        self.connection = connection
    }
}

public struct MacNVMeSMART: Equatable, Codable, Sendable {
    public var healthRemainingPercent: Int
    public var availableSparePercent: Int
    public var percentageUsed: Int
    public var temperatureCelsius: Int?
    public var dataReadBytes: UInt64
    public var dataWrittenBytes: UInt64
    public var powerOnHours: UInt64
    public var powerCycles: UInt64
    public var unsafeShutdowns: UInt64
    public var mediaErrors: UInt64

    public init(
        healthRemainingPercent: Int,
        availableSparePercent: Int,
        percentageUsed: Int,
        temperatureCelsius: Int? = nil,
        dataReadBytes: UInt64 = 0,
        dataWrittenBytes: UInt64 = 0,
        powerOnHours: UInt64 = 0,
        powerCycles: UInt64 = 0,
        unsafeShutdowns: UInt64 = 0,
        mediaErrors: UInt64 = 0
    ) {
        self.healthRemainingPercent = healthRemainingPercent
        self.availableSparePercent = availableSparePercent
        self.percentageUsed = percentageUsed
        self.temperatureCelsius = temperatureCelsius
        self.dataReadBytes = dataReadBytes
        self.dataWrittenBytes = dataWrittenBytes
        self.powerOnHours = powerOnHours
        self.powerCycles = powerCycles
        self.unsafeShutdowns = unsafeShutdowns
        self.mediaErrors = mediaErrors
    }
}

public struct MacStorageSummary: Equatable, Codable, Sendable {
    public var startupName: String
    public var totalBytes: UInt64
    public var usedBytes: UInt64
    public var availableBytes: UInt64
    public var physicalModel: String?
    public var protocolName: String?
    public var smartStatus: String?
    public var smart: MacNVMeSMART?
    public var isInternalSSD: Bool
    public var extraVolumes: [MacVolumeBrief]

    public init(
        startupName: String = "Macintosh HD",
        totalBytes: UInt64 = 0,
        usedBytes: UInt64 = 0,
        availableBytes: UInt64 = 0,
        physicalModel: String? = nil,
        protocolName: String? = nil,
        smartStatus: String? = nil,
        smart: MacNVMeSMART? = nil,
        isInternalSSD: Bool = true,
        extraVolumes: [MacVolumeBrief] = []
    ) {
        self.startupName = startupName
        self.totalBytes = totalBytes
        self.usedBytes = usedBytes
        self.availableBytes = availableBytes
        self.physicalModel = physicalModel
        self.protocolName = protocolName
        self.smartStatus = smartStatus
        self.smart = smart
        self.isInternalSSD = isInternalSSD
        self.extraVolumes = extraVolumes
    }
}

public struct MacBatterySummary: Equatable, Codable, Sendable {
    public var hasBattery: Bool
    public var percent: Int
    public var powerSource: String
    public var isCharging: Bool
    public var isCharged: Bool
    public var health: String
    public var healthPercent: Int
    public var cycleCount: Int
    public var remainingCapacityMah: Int
    public var maxCapacityMah: Int
    public var designCapacityMah: Int
    public var temperatureCelsius: Double
    public var voltage: Double
    public var amperageMa: Int
    public var watts: Double
    public var adapterWatts: Int?
    public var adapterName: String?
    public var systemLoadWatts: Double?
    public var systemChargeLimit: Int?
    public var optimizedChargingEngaged: Bool
    public var timeRemainingMinutes: Int?

    public init(
        hasBattery: Bool = false,
        percent: Int = 0,
        powerSource: String = "unknown",
        isCharging: Bool = false,
        isCharged: Bool = false,
        health: String = "unknown",
        healthPercent: Int = 0,
        cycleCount: Int = 0,
        remainingCapacityMah: Int = 0,
        maxCapacityMah: Int = 0,
        designCapacityMah: Int = 0,
        temperatureCelsius: Double = 0,
        voltage: Double = 0,
        amperageMa: Int = 0,
        watts: Double = 0,
        adapterWatts: Int? = nil,
        adapterName: String? = nil,
        systemLoadWatts: Double? = nil,
        systemChargeLimit: Int? = nil,
        optimizedChargingEngaged: Bool = false,
        timeRemainingMinutes: Int? = nil
    ) {
        self.hasBattery = hasBattery
        self.percent = percent
        self.powerSource = powerSource
        self.isCharging = isCharging
        self.isCharged = isCharged
        self.health = health
        self.healthPercent = healthPercent
        self.cycleCount = cycleCount
        self.remainingCapacityMah = remainingCapacityMah
        self.maxCapacityMah = maxCapacityMah
        self.designCapacityMah = designCapacityMah
        self.temperatureCelsius = temperatureCelsius
        self.voltage = voltage
        self.amperageMa = amperageMa
        self.watts = watts
        self.adapterWatts = adapterWatts
        self.adapterName = adapterName
        self.systemLoadWatts = systemLoadWatts
        self.systemChargeLimit = systemChargeLimit
        self.optimizedChargingEngaged = optimizedChargingEngaged
        self.timeRemainingMinutes = timeRemainingMinutes
    }
}

public struct MacNetworkInterface: Equatable, Codable, Sendable {
    public var interface: String
    public var serviceName: String
    public var hardwareType: String
    public var isActive: Bool
    public var ipv4Address: String?
    public var ipv6Address: String?
    public var ipv6AutoConfigured: Bool

    public init(
        interface: String,
        serviceName: String,
        hardwareType: String,
        isActive: Bool,
        ipv4Address: String? = nil,
        ipv6Address: String? = nil,
        ipv6AutoConfigured: Bool = false
    ) {
        self.interface = interface
        self.serviceName = serviceName
        self.hardwareType = hardwareType
        self.isActive = isActive
        self.ipv4Address = ipv4Address
        self.ipv6Address = ipv6Address
        self.ipv6AutoConfigured = ipv6AutoConfigured
    }
}

public struct MacDisplaySummary: Equatable, Codable, Sendable {
    public var name: String
    public var resolution: String?
    public var pixelResolution: String?
    public var isBuiltIn: Bool
    public var isMain: Bool
    public var displayType: String?

    public init(
        name: String,
        resolution: String? = nil,
        pixelResolution: String? = nil,
        isBuiltIn: Bool = false,
        isMain: Bool = false,
        displayType: String? = nil
    ) {
        self.name = name
        self.resolution = resolution
        self.pixelResolution = pixelResolution
        self.isBuiltIn = isBuiltIn
        self.isMain = isMain
        self.displayType = displayType
    }
}

public struct AppleIDAccountSummary: Equatable, Codable, Sendable {
    public var accountDisplay: String
    public var isManaged: Bool
    public var findMyMacEnabled: Bool
    public var enabledServiceCount: Int

    public init(
        accountDisplay: String,
        isManaged: Bool = false,
        findMyMacEnabled: Bool = false,
        enabledServiceCount: Int = 0
    ) {
        self.accountDisplay = accountDisplay
        self.isManaged = isManaged
        self.findMyMacEnabled = findMyMacEnabled
        self.enabledServiceCount = enabledServiceCount
    }
}

public struct MacSecuritySummary: Equatable, Codable, Sendable {
    public var activationLockEnabled: Bool?
    public var findMyBound: Bool?
    public var depEnrolled: Bool?
    public var mdmEnrolled: Bool?
    public var mdmUserApproved: Bool?
    public var sipEnabled: Bool?
    public var fileVaultEnabled: Bool?
    public var appleIDAccounts: [AppleIDAccountSummary]
    public var appleIDReadStatus: AppleIDReadStatus

    public enum AppleIDReadStatus: String, Codable, Sendable {
        case signedIn
        case signedOut
        case unavailable
    }

    public init(
        activationLockEnabled: Bool? = nil,
        findMyBound: Bool? = nil,
        depEnrolled: Bool? = nil,
        mdmEnrolled: Bool? = nil,
        mdmUserApproved: Bool? = nil,
        sipEnabled: Bool? = nil,
        fileVaultEnabled: Bool? = nil,
        appleIDAccounts: [AppleIDAccountSummary] = [],
        appleIDReadStatus: AppleIDReadStatus = .unavailable
    ) {
        self.activationLockEnabled = activationLockEnabled
        self.findMyBound = findMyBound
        self.depEnrolled = depEnrolled
        self.mdmEnrolled = mdmEnrolled
        self.mdmUserApproved = mdmUserApproved
        self.sipEnabled = sipEnabled
        self.fileVaultEnabled = fileVaultEnabled
        self.appleIDAccounts = appleIDAccounts
        self.appleIDReadStatus = appleIDReadStatus
    }
}

public struct MacStatusSnapshot: Equatable, Codable, Sendable {
    public var collectedAt: Date
    public var hardware: MacHardwareSummary
    public var memory: MacMemorySummary?
    public var storage: MacStorageSummary
    public var battery: MacBatterySummary
    public var networks: [MacNetworkInterface]
    public var displays: [MacDisplaySummary]
    public var security: MacSecuritySummary

    public init(
        collectedAt: Date = Date(),
        hardware: MacHardwareSummary = MacHardwareSummary(),
        memory: MacMemorySummary? = nil,
        storage: MacStorageSummary = MacStorageSummary(),
        battery: MacBatterySummary = MacBatterySummary(),
        networks: [MacNetworkInterface] = [],
        displays: [MacDisplaySummary] = [],
        security: MacSecuritySummary = MacSecuritySummary()
    ) {
        self.collectedAt = collectedAt
        self.hardware = hardware
        self.memory = memory
        self.storage = storage
        self.battery = battery
        self.networks = networks
        self.displays = displays
        self.security = security
    }
}

// MARK: - Live Collector & Pure Parsers

public enum MacStatusReader {
    /// Collects a full read-only hardware, OS, lock, Apple ID, battery, storage, network, and display snapshot.
    public static func collect(includeRawAccount: Bool = false) -> MacStatusSnapshot {
        var profilerData: Data?
        var profilesText: String?
        var csrutilText: String?
        var fdesetupText: String?
        var nvramHasFMM: Bool?

        let group = DispatchGroup()
        let queue = DispatchQueue.global(qos: .userInitiated)

        group.enter()
        queue.async {
            profilerData = runReadOnlyCommand(
                executable: "/usr/sbin/system_profiler",
                arguments: ["SPHardwareDataType", "SPDisplaysDataType", "SPNVMeDataType", "SPNetworkDataType", "-json"],
                timeout: 6.0
            ).data
            group.leave()
        }

        group.enter()
        queue.async {
            profilesText = runReadOnlyCommand(
                executable: "/usr/bin/profiles",
                arguments: ["status", "-type", "enrollment"],
                timeout: 3.0
            ).text
            group.leave()
        }

        group.enter()
        queue.async {
            csrutilText = runReadOnlyCommand(
                executable: "/usr/bin/csrutil",
                arguments: ["status"],
                timeout: 3.0
            ).text
            group.leave()
        }

        group.enter()
        queue.async {
            fdesetupText = runReadOnlyCommand(
                executable: "/usr/bin/fdesetup",
                arguments: ["status"],
                timeout: 3.0
            ).text
            group.leave()
        }

        group.enter()
        queue.async {
            let res = runReadOnlyCommand(
                executable: "/usr/sbin/nvram",
                arguments: ["fmm-mobileme-token-FMM"],
                timeout: 2.0
            )
            // Exit 0 means the NVRAM key exists; never read or expose its token bytes.
            nvramHasFMM = (res.exitCode == 0)
            group.leave()
        }

        let liveMemory = SystemMemory.read()
        let liveVolumes = DiskVolumes.read()
        let liveBattery = BatteryScanner.read()
        let liveNVMeSMART = readNVMeSMART()
        let liveAddrs = readLiveInterfaceAddresses()

        group.wait()

        let parsedProfiler = profilerData.flatMap { parseSystemProfiler(jsonData: $0) }
        let enrollment = profilesText.map { parseProfilesEnrollment(output: $0) }
        let sipEnabled = csrutilText.flatMap { parseCSRUtilStatus(output: $0) }
        let fileVaultEnabled = fdesetupText.flatMap { parseFDESetupStatus(output: $0) }

        let mobileMeURL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Preferences/MobileMeAccounts.plist")
        let plistData = try? Data(contentsOf: mobileMeURL)
        let parsedAccounts = parseMobileMeAccounts(plistData: plistData, includeRawAccount: includeRawAccount)

        let hardware = buildHardwareSummary(from: parsedProfiler)
        let memory = liveMemory.map { stats in
            let pressureLabel: String
            switch stats.pressure {
            case .normal: pressureLabel = "normal"
            case .warning: pressureLabel = "warning"
            case .critical: pressureLabel = "critical"
            }
            return MacMemorySummary(
                totalBytes: stats.total,
                usedBytes: stats.used,
                availableBytes: stats.available,
                swapUsedBytes: stats.swapUsed,
                pressure: pressureLabel
            )
        }

        let storage = buildStorageSummary(
            volumes: liveVolumes,
            nvme: parsedProfiler?.nvmePrimary,
            smart: liveNVMeSMART
        )
        let battery = buildBatterySummary(from: liveBattery)
        let networks = mergeNetworks(profilerNetworks: parsedProfiler?.networks ?? [], liveAddrs: liveAddrs)
        let displays = parsedProfiler?.displays ?? []

        let anyAccountHasFMM = parsedAccounts.accounts.contains { $0.findMyMacEnabled }
        let findMyBound: Bool? = {
            if let nvramHasFMM, nvramHasFMM { return true }
            if anyAccountHasFMM { return true }
            if parsedAccounts.status == .signedOut { return false }
            if nvramHasFMM == false { return false }
            return nil
        }()

        let security = MacSecuritySummary(
            activationLockEnabled: parsedProfiler?.activationLockEnabled,
            findMyBound: findMyBound,
            depEnrolled: enrollment?.depEnrolled,
            mdmEnrolled: enrollment?.mdmEnrolled,
            mdmUserApproved: enrollment?.mdmUserApproved,
            sipEnabled: sipEnabled,
            fileVaultEnabled: fileVaultEnabled,
            appleIDAccounts: parsedAccounts.accounts,
            appleIDReadStatus: parsedAccounts.status
        )

        return MacStatusSnapshot(
            collectedAt: Date(),
            hardware: hardware,
            memory: memory,
            storage: storage,
            battery: battery,
            networks: networks,
            displays: displays,
            security: security
        )
    }

    // MARK: - Pure Parsers (Unit-Testable)

    public struct MacGPUSummary: Equatable, Codable, Sendable {
        public var name: String
        public var cores: Int?
        public var vram: String?
        public var metalVersion: String?
        public var vendor: String?
        public var isBuiltIn: Bool

        public init(
            name: String,
            cores: Int? = nil,
            vram: String? = nil,
            metalVersion: String? = nil,
            vendor: String? = nil,
            isBuiltIn: Bool = true
        ) {
            self.name = name
            self.cores = cores
            self.vram = vram
            self.metalVersion = metalVersion
            self.vendor = vendor
            self.isBuiltIn = isBuiltIn
        }
    }

    public struct MacMemoryHardwareDetail: Equatable, Codable, Sendable {
        public var dimmType: String?
        public var speed: String?
        public var manufacturer: String?
        public var slotSummary: String?

        public init(
            dimmType: String? = nil,
            speed: String? = nil,
            manufacturer: String? = nil,
            slotSummary: String? = nil
        ) {
            self.dimmType = dimmType
            self.speed = speed
            self.manufacturer = manufacturer
            self.slotSummary = slotSummary
        }
    }

    public struct ParsedProfilerResult: Equatable, Sendable {
        public var machineName: String?
        public var machineModel: String?
        public var chip: String?
        public var cpuCounts: (total: Int, performance: Int?, efficiency: Int?)?
        public var firmwareVersion: String?
        public var activationLockEnabled: Bool?
        public var gpuName: String?
        public var gpuCores: Int?
        public var metalVersion: String?
        public var gpus: [MacGPUSummary]
        public var memoryDetail: MacMemoryHardwareDetail?
        public var displays: [MacDisplaySummary]
        public var nvmePrimary: (model: String?, sizeBytes: UInt64?, smartStatus: String?, isInternal: Bool)?
        public var networks: [ParsedProfilerNetwork]

        public static func == (lhs: ParsedProfilerResult, rhs: ParsedProfilerResult) -> Bool {
            lhs.machineName == rhs.machineName
                && lhs.machineModel == rhs.machineModel
                && lhs.chip == rhs.chip
                && lhs.cpuCounts?.total == rhs.cpuCounts?.total
                && lhs.cpuCounts?.performance == rhs.cpuCounts?.performance
                && lhs.cpuCounts?.efficiency == rhs.cpuCounts?.efficiency
                && lhs.firmwareVersion == rhs.firmwareVersion
                && lhs.activationLockEnabled == rhs.activationLockEnabled
                && lhs.gpuName == rhs.gpuName
                && lhs.gpuCores == rhs.gpuCores
                && lhs.metalVersion == rhs.metalVersion
                && lhs.gpus == rhs.gpus
                && lhs.memoryDetail == rhs.memoryDetail
                && lhs.displays == rhs.displays
                && lhs.nvmePrimary?.model == rhs.nvmePrimary?.model
                && lhs.nvmePrimary?.sizeBytes == rhs.nvmePrimary?.sizeBytes
                && lhs.nvmePrimary?.smartStatus == rhs.nvmePrimary?.smartStatus
                && lhs.nvmePrimary?.isInternal == rhs.nvmePrimary?.isInternal
                && lhs.networks == rhs.networks
        }
    }

    public struct ParsedProfilerNetwork: Equatable, Sendable {
        public var serviceName: String
        public var interface: String
        public var hardwareType: String
        public var ipv6AutoConfigured: Bool
    }

    public static func parseSystemProfiler(jsonData: Data) -> ParsedProfilerResult? {
        guard let root = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else {
            return nil
        }

        var result = ParsedProfilerResult(gpus: [], displays: [], networks: [])

        if let hwList = root["SPHardwareDataType"] as? [[String: Any]], let hw = hwList.first {
            result.machineName = hw["machine_name"] as? String
            result.machineModel = hw["machine_model"] as? String
            result.chip = (hw["chip_type"] as? String) ?? (hw["cpu_type"] as? String)
            if let procStr = hw["number_processors"] as? String {
                result.cpuCounts = parseCPUString(procStr)
            }
            result.firmwareVersion = (hw["os_loader_version"] as? String) ?? (hw["boot_rom_version"] as? String)
            if let actStatus = hw["activation_lock_status"] as? String {
                if actStatus == "activation_lock_enabled" {
                    result.activationLockEnabled = true
                } else if actStatus == "activation_lock_disabled" {
                    result.activationLockEnabled = false
                }
            }
        }

        if let gpuList = root["SPDisplaysDataType"] as? [[String: Any]] {
            // Prefer built-in / primary GPU with core count, while recording all adapters (iGPU + dGPU / Hackintosh).
            for gpu in gpuList {
                let modelName = (gpu["sppci_model"] as? String) ?? (gpu["_name"] as? String)
                let cores: Int? = {
                    if let coresStr = gpu["sppci_cores"] as? String, let c = Int(coresStr) { return c }
                    if let coresNum = gpu["sppci_cores"] as? Int { return coresNum }
                    return nil
                }()
                let metal = (gpu["spdisplays_mtlgpufamilysupport"] as? String).map(parseMetalSupport)
                let vram = (gpu["spdisplays_vram"] as? String) ?? (gpu["spdisplays_vram_shared"] as? String)
                let rawVendor = gpu["spdisplays_vendor"] as? String
                let vendor = cleanGPUVendor(rawVendor)
                let isBuiltIn = (gpu["sppci_bus"] as? String) == "spdisplays_builtin"

                if let modelName, !modelName.isEmpty {
                    result.gpus.append(MacGPUSummary(
                        name: modelName,
                        cores: cores,
                        vram: vram,
                        metalVersion: metal,
                        vendor: vendor,
                        isBuiltIn: isBuiltIn
                    ))
                }
                if result.gpuName == nil { result.gpuName = modelName }
                if result.gpuCores == nil { result.gpuCores = cores }
                if result.metalVersion == nil { result.metalVersion = metal }
                if let ndrvs = gpu["spdisplays_ndrvs"] as? [[String: Any]] {
                    for d in ndrvs {
                        let online = (d["spdisplays_online"] as? String) != "spdisplays_no"
                        guard online else { continue }
                        let name = (d["_name"] as? String) ?? "Display"
                        let resolution = d["_spdisplays_resolution"] as? String
                        let pixelRes = cleanPixelResolution(d["spdisplays_pixelresolution"] as? String ?? (d["_spdisplays_pixels"] as? String))
                        let conn = d["spdisplays_connection_type"] as? String
                        let isBuiltIn = conn == "spdisplays_internal"
                        let isMain = (d["spdisplays_main"] as? String) == "spdisplays_yes"
                        let displayType = cleanDisplayType(d["spdisplays_display_type"] as? String)
                        result.displays.append(MacDisplaySummary(
                            name: name,
                            resolution: resolution,
                            pixelResolution: pixelRes,
                            isBuiltIn: isBuiltIn,
                            isMain: isMain,
                            displayType: displayType
                        ))
                    }
                }
            }
        }

        if let nvmeControllers = root["SPNVMeDataType"] as? [[String: Any]] {
            for ctrl in nvmeControllers {
                if let items = ctrl["_items"] as? [[String: Any]] {
                    for item in items {
                        let detachable = (item["detachable_drive"] as? String) == "yes"
                        let removable = (item["removable_media"] as? String) == "yes"
                        let isInternal = !detachable && !removable
                        let model = (item["device_model"] as? String) ?? (item["_name"] as? String)
                        let sizeBytes = (item["size_in_bytes"] as? NSNumber)?.uint64Value
                        let smart = item["smart_status"] as? String
                        if result.nvmePrimary == nil || isInternal {
                            result.nvmePrimary = (model, sizeBytes, smart, isInternal)
                            if isInternal { break }
                        }
                    }
                }
            }
        }

        if let netList = root["SPNetworkDataType"] as? [[String: Any]] {
            for net in netList {
                guard let iface = net["interface"] as? String, !iface.isEmpty else { continue }
                let service = (net["_name"] as? String) ?? iface
                let hwType = (net["hardware"] as? String) ?? (net["type"] as? String) ?? "Network"
                let ipv6Config = (net["IPv6"] as? [String: Any])?["ConfigMethod"] as? String
                let ipv6Auto = ipv6Config?.localizedCaseInsensitiveContains("Automatic") == true
                result.networks.append(ParsedProfilerNetwork(
                    serviceName: service,
                    interface: iface,
                    hardwareType: hwType,
                    ipv6AutoConfigured: ipv6Auto
                ))
            }
        }

        if let memList = root["SPMemoryDataType"] as? [[String: Any]], let memRoot = memList.first {
            if let items = memRoot["_items"] as? [[String: Any]], !items.isEmpty {
                let populated = items.filter { ($0["dimm_size"] as? String)?.lowercased() != "empty" }
                let sample = populated.first ?? items.first
                let dimmType = sample?["dimm_type"] as? String
                let speed = sample?["dimm_speed"] as? String
                let manufacturer = sample?["dimm_manufacturer"] as? String
                let sizes = populated.compactMap { $0["dimm_size"] as? String }
                let slotSummary: String? = sizes.isEmpty ? nil : "\(sizes.count)/\(items.count) (\(sizes.joined(separator: " + ")))"
                result.memoryDetail = MacMemoryHardwareDetail(
                    dimmType: dimmType,
                    speed: speed,
                    manufacturer: manufacturer,
                    slotSummary: slotSummary
                )
            } else {
                let dimmType = memRoot["dimm_type"] as? String
                let manufacturer = memRoot["dimm_manufacturer"] as? String
                if dimmType != nil || manufacturer != nil {
                    result.memoryDetail = MacMemoryHardwareDetail(
                        dimmType: dimmType,
                        speed: nil,
                        manufacturer: manufacturer,
                        slotSummary: nil
                    )
                }
            }
        }

        return result
    }

    /// Parses `SPHardwareDataType.number_processors`, e.g. `"proc 12:6:6"` or `"proc 32:24:8"`.
    public static func parseCPUString(_ raw: String) -> (total: Int, performance: Int?, efficiency: Int?)? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let prefix = "proc "
        guard trimmed.hasPrefix(prefix) else {
            if let n = Int(trimmed) { return (n, nil, nil) }
            return nil
        }
        let parts = trimmed.dropFirst(prefix.count).split(separator: ":").compactMap { Int($0) }
        guard let total = parts.first else { return nil }
        if parts.count >= 3 {
            return (total, parts[1], parts[2])
        }
        return (total, nil, nil)
    }

    /// Normalizes `"spdisplays_metal3"` / `"spdisplays_metal4"` -> `"Metal 3"` / `"Metal 4"`.
    public static func parseMetalSupport(_ raw: String) -> String {
        let lower = raw.lowercased()
        if let range = lower.range(of: "metal") {
            let suffix = lower[range.upperBound...].trimmingCharacters(in: CharacterSet.decimalDigits.inverted)
            if !suffix.isEmpty {
                return "Metal \(suffix)"
            }
            return "Metal"
        }
        return raw
    }

    public static func parseProfilesEnrollment(output: String) -> (depEnrolled: Bool?, mdmEnrolled: Bool?, mdmUserApproved: Bool?) {
        var dep: Bool?
        var mdm: Bool?
        var userApproved: Bool?

        for line in output.split(whereSeparator: \.isNewline) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            let lower = trimmed.lowercased()
            if lower.contains("enrolled via dep:") {
                if lower.contains(": yes") { dep = true }
                else if lower.contains(": no") { dep = false }
            } else if lower.contains("mdm enrollment:") {
                if lower.contains(": yes") {
                    mdm = true
                    if lower.contains("user approved") {
                        userApproved = true
                    }
                } else if lower.contains(": no") {
                    mdm = false
                }
            }
        }
        return (dep, mdm, userApproved)
    }

    public static func parseCSRUtilStatus(output: String) -> Bool? {
        let lower = output.lowercased()
        if lower.contains("enabled") { return true }
        if lower.contains("disabled") { return false }
        return nil
    }

    public static func parseFDESetupStatus(output: String) -> Bool? {
        let lower = output.lowercased()
        if lower.contains("filevault is on") { return true }
        if lower.contains("filevault is off") { return false }
        return nil
    }

    public static func parseMobileMeAccounts(
        plistData: Data?,
        includeRawAccount: Bool = false
    ) -> (status: MacSecuritySummary.AppleIDReadStatus, accounts: [AppleIDAccountSummary]) {
        guard let plistData,
              let plist = try? PropertyListSerialization.propertyList(from: plistData, format: nil) as? [String: Any]
        else {
            return (.unavailable, [])
        }
        guard let rawAccounts = plist["Accounts"] as? [[String: Any]], !rawAccounts.isEmpty else {
            return (.signedOut, [])
        }
        var results: [AppleIDAccountSummary] = []
        for acc in rawAccounts {
            let rawID = (acc["AccountID"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !rawID.isEmpty else { continue }
            let isManaged = (acc["isManagedAppleID"] as? Bool) ?? false
            let services = (acc["Services"] as? [[String: Any]]) ?? []
            var findMyEnabled = false
            var enabledCount = 0
            for svc in services {
                let enabled = (svc["Enabled"] as? Bool) ?? false
                if enabled { enabledCount += 1 }
                let sid = (svc["ServiceID"] as? String) ?? (svc["Name"] as? String) ?? ""
                if sid == "FIND_MY_MAC", enabled {
                    findMyEnabled = true
                }
            }
            let display = includeRawAccount ? rawID : maskAppleID(rawID)
            results.append(AppleIDAccountSummary(
                accountDisplay: display,
                isManaged: isManaged,
                findMyMacEnabled: findMyEnabled,
                enabledServiceCount: enabledCount
            ))
        }
        if results.isEmpty {
            return (.signedOut, [])
        }
        return (.signedIn, results)
    }

    /// Masks an Apple ID email/phone so CLI output stays safe in shared terminal screenshots.
    public static func maskAppleID(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "***" }
        if let atIndex = trimmed.firstIndex(of: "@") {
            let local = String(trimmed[..<atIndex])
            let domain = String(trimmed[atIndex...])
            if local.count <= 1 {
                return "\(local)***\(domain)"
            }
            let head = local.prefix(1)
            return "\(head)***\(domain)"
        }
        if trimmed.count <= 4 {
            return String(repeating: "*", count: trimmed.count)
        }
        return "\(trimmed.prefix(2))***\(trimmed.suffix(2))"
    }

    // MARK: - Private Hardware / Network Builders

    private static func buildHardwareSummary(from profiler: ParsedProfilerResult?) -> MacHardwareSummary {
        let model = profiler?.machineModel ?? sysctlString("hw.model") ?? "Mac"
        let machineName = profiler?.machineName ?? "Mac"
        let chip = profiler?.chip ?? sysctlString("machdep.cpu.brand_string") ?? "Apple Mac"

        #if arch(arm64)
        let arch = "arm64"
        #elseif arch(x86_64)
        let arch = "x86_64"
        #else
        let arch = "unknown"
        #endif

        let perfCores = sysctlInt("hw.perflevel0.physicalcpu") ?? profiler?.cpuCounts?.performance
        let effCores = sysctlInt("hw.perflevel1.physicalcpu") ?? profiler?.cpuCounts?.efficiency
        let physCores = sysctlInt("hw.physicalcpu") ?? profiler?.cpuCounts?.total ?? ProcessInfo.processInfo.processorCount
        let logicalCores = sysctlInt("hw.logicalcpu") ?? ProcessInfo.processInfo.processorCount

        let ver = ProcessInfo.processInfo.operatingSystemVersion
        let osVersion = "\(ver.majorVersion).\(ver.minorVersion).\(ver.patchVersion)"
        let osBuild = sysctlString("kern.osversion") ?? ""

        return MacHardwareSummary(
            machineName: machineName,
            machineModel: model,
            chip: chip,
            architecture: arch,
            cpuTotalCores: physCores,
            cpuPerformanceCores: perfCores,
            cpuEfficiencyCores: effCores,
            cpuLogicalCores: logicalCores,
            gpuName: profiler?.gpuName,
            gpuCores: profiler?.gpuCores,
            metalVersion: profiler?.metalVersion,
            firmwareVersion: profiler?.firmwareVersion,
            osVersion: osVersion,
            osBuild: osBuild
        )
    }

    private static func buildStorageSummary(
        volumes: [DiskVolume],
        nvme: (model: String?, sizeBytes: UInt64?, smartStatus: String?, isInternal: Bool)?,
        smart: MacNVMeSMART?
    ) -> MacStorageSummary {
        let startup = volumes.first { $0.kind == .startup }
        let extras = volumes.filter { $0.kind != .startup && $0.kind != .diskImage }.map { vol in
            let kindStr: String
            switch vol.kind {
            case .startup: kindStr = "startup"
            case .internalDisk: kindStr = "internal"
            case .external: kindStr = "external"
            case .network: kindStr = "network"
            case .diskImage: kindStr = "diskImage"
            }
            return MacVolumeBrief(
                name: vol.name,
                kind: kindStr,
                totalBytes: vol.total,
                usedBytes: vol.used,
                availableBytes: vol.available,
                connection: vol.connection
            )
        }
        return MacStorageSummary(
            startupName: startup?.name ?? "Macintosh HD",
            totalBytes: startup?.total ?? nvme?.sizeBytes ?? 0,
            usedBytes: startup?.used ?? 0,
            availableBytes: startup?.available ?? 0,
            physicalModel: nvme?.model,
            protocolName: startup?.connection ?? (nvme != nil ? "NVMe" : nil),
            smartStatus: nvme?.smartStatus,
            smart: smart,
            isInternalSSD: nvme?.isInternal ?? true,
            extraVolumes: extras
        )
    }

    private static func buildBatterySummary(from reading: BatteryReading?) -> MacBatterySummary {
        guard let reading, reading.hasBattery else {
            return MacBatterySummary(hasBattery: false)
        }
        return MacBatterySummary(
            hasBattery: true,
            percent: reading.currentPercent,
            powerSource: reading.powerSource.rawValue,
            isCharging: reading.isCharging,
            isCharged: reading.isCharged,
            health: reading.health.rawValue,
            healthPercent: reading.healthPercent,
            cycleCount: reading.cycleCount,
            remainingCapacityMah: reading.remainingCapacity,
            maxCapacityMah: reading.maxCapacity,
            designCapacityMah: reading.designCapacity,
            temperatureCelsius: reading.temperatureCelsius,
            voltage: reading.voltage,
            amperageMa: reading.amperage,
            watts: reading.watts,
            adapterWatts: reading.adapterWatts,
            adapterName: reading.adapterName,
            systemLoadWatts: reading.systemLoadWatts,
            systemChargeLimit: reading.systemChargeLimit,
            optimizedChargingEngaged: reading.optimizedChargingEngaged,
            timeRemainingMinutes: reading.timeRemainingMinutes
        )
    }

    /// Reads 512-byte NVMe SMART log from Apple IOKit `NVMeSMARTLib.plugin` without root.
    public static func readNVMeSMART() -> MacNVMeSMART? {
        let typeUUID = CFUUIDGetConstantUUIDWithBytes(
            nil,
            0xAA, 0x0F, 0xA6, 0xF9, 0xC2, 0xD6, 0x45, 0x7F,
            0xB1, 0x0B, 0x59, 0xA1, 0x32, 0x53, 0x29, 0x2F
        )
        let cfPlugInUUID = CFUUIDGetConstantUUIDWithBytes(
            nil,
            0xC2, 0x44, 0xE8, 0x58, 0x10, 0x9C, 0x11, 0xD4,
            0x91, 0xD4, 0x00, 0x50, 0xE4, 0xC6, 0x42, 0x6F
        )
        let smartInterfaceUUID = CFUUIDGetConstantUUIDWithBytes(
            nil,
            0xCC, 0xD1, 0xDB, 0x19, 0xFD, 0x9A, 0x4D, 0xAF,
            0xBF, 0x95, 0x12, 0x45, 0x4B, 0x23, 0x0A, 0xB6
        )

        for className in ["IOEmbeddedNVMeBlockDevice", "IONVMeBlockStorageDevice"] {
            var iter: io_iterator_t = 0
            guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching(className), &iter) == kIOReturnSuccess else {
                continue
            }
            defer { IOObjectRelease(iter) }

            var service = IOIteratorNext(iter)
            while service != 0 {
                defer {
                    IOObjectRelease(service)
                    service = IOIteratorNext(iter)
                }

                var plugIn: UnsafeMutablePointer<UnsafeMutablePointer<IOCFPlugInInterface>?>?
                var score: Int32 = 0
                guard IOCreatePlugInInterfaceForService(service, typeUUID, cfPlugInUUID, &plugIn, &score) == kIOReturnSuccess,
                      let plugIn,
                      let vtbl = plugIn.pointee?.pointee
                else {
                    continue
                }
                defer { _ = vtbl.Release(plugIn) }

                var rawIface: UnsafeMutableRawPointer?
                guard vtbl.QueryInterface(plugIn, CFUUIDGetUUIDBytes(smartInterfaceUUID), &rawIface) == 0,
                      let rawIface
                else {
                    continue
                }

                // IONVMeSMARTInterface layout: IUNKNOWN_C_GUTS (4 pointers) + UInt16 version + UInt16 revision + SMARTReadData fn ptr.
                let vtblPtr = rawIface.assumingMemoryBound(to: UnsafeRawPointer.self).pointee
                typealias ReleaseFn = @convention(c) (UnsafeMutableRawPointer) -> UInt32
                typealias SMARTReadFn = @convention(c) (UnsafeMutableRawPointer, UnsafeMutableRawPointer) -> IOReturn
                let releaseFn = unsafeBitCast(
                    vtblPtr.load(fromByteOffset: 3 * MemoryLayout<UnsafeRawPointer>.size, as: UnsafeRawPointer.self),
                    to: ReleaseFn.self
                )
                defer { _ = releaseFn(rawIface) }

                let rawOffset = 4 * MemoryLayout<UnsafeRawPointer>.size + 4
                let ptrAlign = MemoryLayout<UnsafeRawPointer>.alignment
                let smartOffset = ((rawOffset + ptrAlign - 1) / ptrAlign) * ptrAlign
                let smartReadFn = unsafeBitCast(
                    vtblPtr.load(fromByteOffset: smartOffset, as: UnsafeRawPointer.self),
                    to: SMARTReadFn.self
                )

                var buffer = [UInt8](repeating: 0, count: 512)
                let readStatus = buffer.withUnsafeMutableBytes { bytes -> IOReturn in
                    guard let base = bytes.baseAddress else { return kIOReturnBadArgument }
                    return smartReadFn(rawIface, base)
                }
                if readStatus == kIOReturnSuccess, let parsed = parseNVMeSMARTBuffer(buffer) {
                    return parsed
                }
            }
        }
        return nil
    }

    /// Decodes a standard 512-byte NVMe SMART / Health Information log page (NVM Express 1.0c §5.10.1.2).
    public static func parseNVMeSMARTBuffer(_ buf: [UInt8]) -> MacNVMeSMART? {
        guard buf.count >= 176 else { return nil }

        func readUInt64LE(_ offset: Int) -> UInt64 {
            var value: UInt64 = 0
            for i in 0..<8 {
                value |= UInt64(buf[offset + i]) << (8 * i)
            }
            return value
        }

        let tempKelvin = Int(buf[1]) | (Int(buf[2]) << 8)
        let tempC: Int? = tempKelvin > 200 ? (tempKelvin - 273) : nil
        let availableSpare = Int(buf[3])
        let percentageUsed = Int(buf[5])
        let healthRemaining = max(0, 100 - percentageUsed)

        // NVMe Data Units are reported in units of 1,000 * 512 bytes = 512,000 bytes.
        let unitsRead = readUInt64LE(32)
        let unitsWritten = readUInt64LE(48)
        let dataReadBytes = unitsRead.multipliedReportingOverflow(by: 512_000).partialValue
        let dataWrittenBytes = unitsWritten.multipliedReportingOverflow(by: 512_000).partialValue

        let powerCycles = readUInt64LE(112)
        let powerOnHours = readUInt64LE(128)
        let unsafeShutdowns = readUInt64LE(144)
        let mediaErrors = readUInt64LE(160)

        return MacNVMeSMART(
            healthRemainingPercent: healthRemaining,
            availableSparePercent: availableSpare,
            percentageUsed: percentageUsed,
            temperatureCelsius: tempC,
            dataReadBytes: dataReadBytes,
            dataWrittenBytes: dataWrittenBytes,
            powerOnHours: powerOnHours,
            powerCycles: powerCycles,
            unsafeShutdowns: unsafeShutdowns,
            mediaErrors: mediaErrors
        )
    }

    private static func mergeNetworks(
        profilerNetworks: [ParsedProfilerNetwork],
        liveAddrs: [String: (ipv4: String?, ipv6: String?, isUp: Bool)]
    ) -> [MacNetworkInterface] {
        var seen = Set<String>()
        var result: [MacNetworkInterface] = []

        for item in profilerNetworks {
            guard !seen.contains(item.interface) else { continue }
            seen.insert(item.interface)
            let live = liveAddrs[item.interface]
            let isActive = (live?.isUp == true) && (live?.ipv4 != nil || live?.ipv6 != nil)
            result.append(MacNetworkInterface(
                interface: item.interface,
                serviceName: item.serviceName,
                hardwareType: item.hardwareType,
                isActive: isActive,
                ipv4Address: live?.ipv4,
                ipv6Address: live?.ipv6,
                ipv6AutoConfigured: item.ipv6AutoConfigured
            ))
        }
        return result
    }

    private static func readLiveInterfaceAddresses() -> [String: (ipv4: String?, ipv6: String?, isUp: Bool)] {
        var map: [String: (ipv4: String?, ipv6: String?, isUp: Bool)] = [:]
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return map }
        defer { freeifaddrs(ifaddr) }

        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let current = ptr {
            defer { ptr = current.pointee.ifa_next }
            let name = String(cString: current.pointee.ifa_name)
            guard name.hasPrefix("en") else { continue }
            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0 && (flags & IFF_RUNNING) != 0
            var entry = map[name] ?? (nil, nil, isUp)
            entry.isUp = entry.isUp || isUp

            guard let addr = current.pointee.ifa_addr else {
                map[name] = entry
                continue
            }
            let family = Int32(addr.pointee.sa_family)
            if family == AF_INET || family == AF_INET6 {
                var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                let addrLen = socklen_t(addr.pointee.sa_len)
                if getnameinfo(addr, addrLen, &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 {
                    let ip = String(cString: host)
                    if family == AF_INET, !ip.hasPrefix("169.254.") {
                        if entry.ipv4 == nil { entry.ipv4 = ip }
                    } else if family == AF_INET6, !ip.hasPrefix("fe80:") {
                        if entry.ipv6 == nil { entry.ipv6 = ip }
                    }
                }
            }
            map[name] = entry
        }
        return map
    }

    private static func cleanPixelResolution(_ raw: String?) -> String? {
        guard var s = raw, !s.isEmpty else { return nil }
        if s.hasPrefix("spdisplays_") {
            s = String(s.dropFirst("spdisplays_".count))
        }
        if s.hasSuffix("Retina") {
            s = String(s.dropLast("Retina".count)) + " Retina"
        }
        return s.replacingOccurrences(of: "x", with: " × ")
    }

    private static func cleanDisplayType(_ raw: String?) -> String? {
        guard let raw, !raw.isEmpty else { return nil }
        if raw.contains("built-in-liquid-retina-xdr") { return "Liquid Retina XDR" }
        if raw.contains("built-in-retina") { return "Built-in Retina" }
        if raw.contains("built-in") { return "Built-in" }
        return nil
    }

    private static func cleanGPUVendor(_ raw: String?) -> String? {
        guard let raw, !raw.isEmpty else { return nil }
        if raw.hasPrefix("sppci_vendor_") {
            return String(raw.dropFirst("sppci_vendor_".count))
        }
        return raw
    }

    public static func sysctlString(_ name: String) -> String? {
        var size: size_t = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buf = [CChar](repeating: 0, count: Int(size))
        guard sysctlbyname(name, &buf, &size, nil, 0) == 0 else { return nil }
        return String(cString: buf)
    }

    public static func sysctlInt(_ name: String) -> Int? {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { return nil }
        return Int(value)
    }

    static func runReadOnlyCommand(
        executable: String,
        arguments: [String],
        timeout: TimeInterval
    ) -> (exitCode: Int32, data: Data?, text: String?) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: executable)
        proc.arguments = arguments

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        proc.standardOutput = stdoutPipe
        proc.standardError = stderrPipe

        let done = DispatchSemaphore(value: 0)
        proc.terminationHandler = { _ in done.signal() }

        do {
            try proc.run()
        } catch {
            return (-1, nil, nil)
        }

        // Drain stdout concurrently on a short queue wait to avoid pipe-buffer deadlock on large JSON.
        var outData = Data()
        let readGroup = DispatchGroup()
        readGroup.enter()
        DispatchQueue.global(qos: .utility).async {
            outData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
            _ = stderrPipe.fileHandleForReading.readDataToEndOfFile()
            readGroup.leave()
        }

        if done.wait(timeout: .now() + timeout) == .timedOut {
            proc.terminate()
            _ = readGroup.wait(timeout: .now() + 0.5)
            return (-2, nil, nil)
        }
        _ = readGroup.wait(timeout: .now() + 1.0)
        let text = String(data: outData, encoding: .utf8)
        return (proc.terminationStatus, outData, text)
    }
}
