import Foundation
import IOKit

/// Lightweight hardware profile backing the sensor detail popovers in `ThermalView`.
/// Works uniformly across Apple Silicon, Intel Macs, and Hackintosh (VirtualSMC/FakeSMC).
public struct ThermalHardwareProfile: Equatable, Sendable {
    public enum SMCEnvironment: String, Equatable, Sendable {
        case appleSMC
        case virtualSMC
        case fakeSMC
        case unavailable
    }

    public let machineName: String
    public let machineModel: String
    public let chipName: String
    public let architecture: String
    public let smcEnvironment: SMCEnvironment
    public let cpuTotalCores: Int
    public let cpuPerformanceCores: Int?
    public let cpuEfficiencyCores: Int?
    public let cpuLogicalCores: Int
    public let gpus: [MacStatusReader.MacGPUSummary]
    public let memoryDetail: MacStatusReader.MacMemoryHardwareDetail?
    public let storageModel: String?
    public let storageSmartStatus: String?
    public let nvmeSmart: MacNVMeSMART?
    public let osVersion: String
    public let osBuild: String

    public init(
        machineName: String,
        machineModel: String,
        chipName: String,
        architecture: String,
        smcEnvironment: SMCEnvironment,
        cpuTotalCores: Int,
        cpuPerformanceCores: Int? = nil,
        cpuEfficiencyCores: Int? = nil,
        cpuLogicalCores: Int,
        gpus: [MacStatusReader.MacGPUSummary] = [],
        memoryDetail: MacStatusReader.MacMemoryHardwareDetail? = nil,
        storageModel: String? = nil,
        storageSmartStatus: String? = nil,
        nvmeSmart: MacNVMeSMART? = nil,
        osVersion: String,
        osBuild: String
    ) {
        self.machineName = machineName
        self.machineModel = machineModel
        self.chipName = chipName
        self.architecture = architecture
        self.smcEnvironment = smcEnvironment
        self.cpuTotalCores = cpuTotalCores
        self.cpuPerformanceCores = cpuPerformanceCores
        self.cpuEfficiencyCores = cpuEfficiencyCores
        self.cpuLogicalCores = cpuLogicalCores
        self.gpus = gpus
        self.memoryDetail = memoryDetail
        self.storageModel = storageModel
        self.storageSmartStatus = storageSmartStatus
        self.nvmeSmart = nvmeSmart
        self.osVersion = osVersion
        self.osBuild = osBuild
    }

    public var isHackintosh: Bool {
        smcEnvironment == .virtualSMC || smcEnvironment == .fakeSMC
    }

    /// Instant sub-millisecond baseline using `sysctl` and IORegistry class probes (no subprocesses).
    public static func readFast() -> ThermalHardwareProfile {
        let model = MacStatusReader.sysctlString("hw.model") ?? "Mac"
        let brand = MacStatusReader.sysctlString("machdep.cpu.brand_string")
        let chip = cleanCPUBrand(brand) ?? model

        #if arch(arm64)
        let arch = "arm64"
        #elseif arch(x86_64)
        let arch = "x86_64"
        #else
        let arch = "unknown"
        #endif

        let perfCores = MacStatusReader.sysctlInt("hw.perflevel0.physicalcpu")
        let effCores = MacStatusReader.sysctlInt("hw.perflevel1.physicalcpu")
        let physCores = MacStatusReader.sysctlInt("hw.physicalcpu") ?? ProcessInfo.processInfo.processorCount
        let logicalCores = MacStatusReader.sysctlInt("hw.logicalcpu") ?? ProcessInfo.processInfo.processorCount
        let ver = ProcessInfo.processInfo.operatingSystemVersion

        return ThermalHardwareProfile(
            machineName: "Mac",
            machineModel: model,
            chipName: chip,
            architecture: arch,
            smcEnvironment: detectSMCEnvironment(),
            cpuTotalCores: physCores,
            cpuPerformanceCores: perfCores,
            cpuEfficiencyCores: effCores,
            cpuLogicalCores: logicalCores,
            osVersion: "\(ver.majorVersion).\(ver.minorVersion).\(ver.patchVersion)",
            osBuild: MacStatusReader.sysctlString("kern.osversion") ?? ""
        )
    }

    /// Enriches `readFast()` with GPU, Memory DIMM/LPDDR type, and NVMe SMART metadata.
    public static func readFull() -> ThermalHardwareProfile {
        let fast = readFast()
        let smart = MacStatusReader.readNVMeSMART()
        let res = MacStatusReader.runReadOnlyCommand(
            executable: "/usr/sbin/system_profiler",
            arguments: ["-json", "SPHardwareDataType", "SPDisplaysDataType", "SPMemoryDataType", "SPNVMeDataType"],
            timeout: 4.0
        )
        let parsed = res.data.flatMap { MacStatusReader.parseSystemProfiler(jsonData: $0) }
        return buildProfile(fast: fast, profiler: parsed, smart: smart)
    }

    public static func buildProfile(
        fast: ThermalHardwareProfile,
        profiler: MacStatusReader.ParsedProfilerResult?,
        smart: MacNVMeSMART?
    ) -> ThermalHardwareProfile {
        let chipName: String = {
            if fast.architecture == "x86_64", !fast.chipName.isEmpty, fast.chipName != fast.machineModel {
                return fast.chipName
            }
            if let profilerChip = profiler?.chip, !profilerChip.isEmpty {
                return profilerChip
            }
            return fast.chipName
        }()

        let gpus: [MacStatusReader.MacGPUSummary] = {
            if let list = profiler?.gpus, !list.isEmpty {
                return list
            }
            if let name = profiler?.gpuName, !name.isEmpty {
                return [MacStatusReader.MacGPUSummary(
                    name: name,
                    cores: profiler?.gpuCores,
                    metalVersion: profiler?.metalVersion
                )]
            }
            return []
        }()

        return ThermalHardwareProfile(
            machineName: profiler?.machineName ?? fast.machineName,
            machineModel: profiler?.machineModel ?? fast.machineModel,
            chipName: chipName,
            architecture: fast.architecture,
            smcEnvironment: fast.smcEnvironment,
            cpuTotalCores: fast.cpuTotalCores > 0 ? fast.cpuTotalCores : (profiler?.cpuCounts?.total ?? 0),
            cpuPerformanceCores: fast.cpuPerformanceCores ?? profiler?.cpuCounts?.performance,
            cpuEfficiencyCores: fast.cpuEfficiencyCores ?? profiler?.cpuCounts?.efficiency,
            cpuLogicalCores: fast.cpuLogicalCores,
            gpus: gpus,
            memoryDetail: profiler?.memoryDetail,
            storageModel: profiler?.nvmePrimary?.model,
            storageSmartStatus: profiler?.nvmePrimary?.smartStatus,
            nvmeSmart: smart,
            osVersion: fast.osVersion,
            osBuild: fast.osBuild
        )
    }

    public static func detectSMCEnvironment() -> SMCEnvironment {
        for (driver, env) in [
            ("VirtualSMC", SMCEnvironment.virtualSMC),
            ("FakeSMC", SMCEnvironment.fakeSMC),
            ("AppleSMC", SMCEnvironment.appleSMC),
        ] {
            let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(driver))
            if service != 0 {
                IOObjectRelease(service)
                return env
            }
        }
        return .unavailable
    }

    public static func cleanCPUBrand(_ raw: String?) -> String? {
        guard var s = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty else { return nil }
        for token in ["(R)", "(TM)", "(r)", "(tm)", " CPU "] {
            s = s.replacingOccurrences(of: token, with: token == " CPU " ? " " : "")
        }
        while s.contains("  ") {
            s = s.replacingOccurrences(of: "  ", with: " ")
        }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
