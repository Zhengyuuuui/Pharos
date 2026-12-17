import Darwin
import Foundation

public enum MacStatusLanguage: Sendable {
    case zhHans
    case en

    public static func detect(arguments: [String] = CommandLine.arguments) -> MacStatusLanguage {
        if arguments.contains("--en") { return .en }
        if arguments.contains("--zh") { return .zhHans }
        let saved = UserDefaults.standard.string(forKey: "appLanguage")
            ?? UserDefaults(suiteName: "local.pharos")?.string(forKey: "appLanguage")
        if let saved, saved.hasPrefix("en") { return .en }
        if let saved, saved.hasPrefix("zh") { return .zhHans }
        if let preferred = Locale.preferredLanguages.first, preferred.hasPrefix("zh") {
            return .zhHans
        }
        return .en
    }
}

public enum MacStatusFormatter {
    private struct TableRow {
        let key: String
        let value: String
    }

    public static func detectTerminalColumns() -> Int {
        var ws = winsize()
        if ioctl(STDOUT_FILENO, TIOCGWINSZ, &ws) == 0, ws.ws_col > 0 {
            return Int(ws.ws_col)
        }
        if let raw = ProcessInfo.processInfo.environment["COLUMNS"], let cols = Int(raw), cols > 0 {
            return cols
        }
        return 80
    }

    public static func formatJSON(_ snapshot: MacStatusSnapshot) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(snapshot),
              let text = String(data: data, encoding: .utf8)
        else {
            return "{}"
        }
        return text
    }

    public static func formatTable(
        _ snapshot: MacStatusSnapshot,
        language: MacStatusLanguage = .detect(),
        useColor: Bool = true,
        terminalWidth: Int? = nil
    ) -> String {
        let zh = (language == .zhHans)
        let columns = max(32, terminalWidth ?? detectTerminalColumns())
        let titleRaw = buildTitleRaw(snapshot.hardware)
        let titleLines = wrapPreservingANSI(titleRaw, maxWidth: columns).map {
            useColor ? "\u{001B}[1m\($0)\u{001B}[0m" : $0
        }
        let rows = buildRows(snapshot, zh: zh, useColor: useColor)

        if columns < 54 {
            return formatCompactStacked(titleLines: titleLines, rows: rows, columns: columns, useColor: useColor)
        }

        let keyHeader = zh ? "项目" : "Item"
        let valueHeader = zh ? "配置" : "Status / Spec"

        let keyColWidth = max(
            displayWidth(keyHeader),
            rows.map { displayWidth($0.key) }.max() ?? 4
        )
        // Table line syntax: "│ " (2) + key + " │ " (3) + value + " │" (2) => keyColWidth + 7 overhead.
        let availableValueWidth = max(22, min(columns - (keyColWidth + 7), 104))

        var wrappedRows: [(key: String, lines: [String])] = []
        var valueColWidth = min(availableValueWidth, max(displayWidth(valueHeader), 22))
        for row in rows {
            let lines = wrapPreservingANSI(row.value, maxWidth: availableValueWidth)
            for line in lines {
                valueColWidth = max(valueColWidth, displayWidth(line))
            }
            wrappedRows.append((row.key, lines))
        }
        valueColWidth = min(valueColWidth, availableValueWidth)

        let borderColor = useColor ? "\u{001B}[38;5;242m" : ""
        let bold = useColor ? "\u{001B}[1m" : ""
        let reset = useColor ? "\u{001B}[0m" : ""

        func borderLine(_ left: String, _ mid: String, _ right: String) -> String {
            let kBar = String(repeating: "─", count: keyColWidth + 2)
            let vBar = String(repeating: "─", count: valueColWidth + 2)
            return "\(borderColor)\(left)\(kBar)\(mid)\(vBar)\(right)\(reset)"
        }

        func formatRow(_ key: String, _ val: String, isHeader: Bool = false) -> String {
            let kPadded = padRight(key, to: keyColWidth)
            let vPadded = padRight(val, to: valueColWidth)
            let sep = "\(borderColor)│\(reset)"
            if isHeader {
                return "\(sep) \(bold)\(kPadded)\(reset) \(sep) \(bold)\(vPadded)\(reset) \(sep)"
            }
            return "\(sep) \(kPadded) \(sep) \(vPadded) \(sep)"
        }

        var out: [String] = [""]
        out.append(contentsOf: titleLines)
        out.append("")
        out.append(borderLine("┌", "┬", "┐"))
        out.append(formatRow(keyHeader, valueHeader, isHeader: true))
        out.append(borderLine("├", "┼", "┤"))

        for (index, item) in wrappedRows.enumerated() {
            for (lineIdx, vLine) in item.lines.enumerated() {
                let kText = lineIdx == 0 ? item.key : ""
                out.append(formatRow(kText, vLine))
            }
            if index < wrappedRows.count - 1 {
                out.append(borderLine("├", "┼", "┤"))
            }
        }

        out.append(borderLine("└", "┴", "┘"))
        return out.joined(separator: "\n")
    }

    private static func formatCompactStacked(
        titleLines: [String],
        rows: [TableRow],
        columns: Int,
        useColor: Bool
    ) -> String {
        let bold = useColor ? "\u{001B}[1m" : ""
        let dim = useColor ? "\u{001B}[38;5;244m" : ""
        let reset = useColor ? "\u{001B}[0m" : ""

        var out: [String] = [""]
        out.append(contentsOf: titleLines)
        out.append(dim + String(repeating: "─", count: min(columns, 48)) + reset)
        let indentWidth = max(16, columns - 2)
        for row in rows {
            out.append("\(bold)\(row.key)\(reset)")
            for line in wrapPreservingANSI(row.value, maxWidth: indentWidth) {
                out.append("  \(line)")
            }
        }
        return out.joined(separator: "\n")
    }

    // MARK: - Row Builders

    private static func buildTitleRaw(_ hw: MacHardwareSummary) -> String {
        let modelPart = hw.machineModel.isEmpty ? "" : " (\(hw.machineModel))"
        return "\(hw.machineName)\(modelPart) — \(hw.chip)"
    }

    private static func buildRows(_ s: MacStatusSnapshot, zh: Bool, useColor: Bool) -> [TableRow] {
        var rows: [TableRow] = []

        // 1. Chip
        let archSuffix = s.hardware.architecture == "arm64"
            ? (zh ? "一体式 SoC" : "Apple Silicon SoC")
            : s.hardware.architecture
        rows.append(TableRow(
            key: zh ? "芯片" : "Chip",
            value: "\(s.hardware.chip) (\(archSuffix))"
        ))

        // 2. CPU
        let cpuVal: String
        if let p = s.hardware.cpuPerformanceCores, let e = s.hardware.cpuEfficiencyCores {
            cpuVal = zh
                ? "\(s.hardware.cpuTotalCores) 核 = \(p) 性能核 + \(e) 能效核"
                : "\(s.hardware.cpuTotalCores) cores (\(p)P + \(e)E)"
        } else {
            cpuVal = zh
                ? "\(s.hardware.cpuTotalCores) 核 (\(s.hardware.cpuLogicalCores) 线程)"
                : "\(s.hardware.cpuTotalCores) cores (\(s.hardware.cpuLogicalCores) threads)"
        }
        rows.append(TableRow(key: "CPU", value: cpuVal))

        // 3. GPU
        var gpuParts: [String] = []
        if let cores = s.hardware.gpuCores {
            gpuParts.append(zh ? "\(cores) 核" : "\(cores)-core")
        } else if let name = s.hardware.gpuName {
            gpuParts.append(name)
        }
        if let metal = s.hardware.metalVersion {
            gpuParts.append(zh ? "支持 \(metal)" : "\(metal) supported")
        }
        if !gpuParts.isEmpty {
            rows.append(TableRow(key: "GPU", value: gpuParts.joined(separator: ", ")))
        }

        // 4. Unified Memory
        if let mem = s.memory {
            let totalStr = ByteFormat.short(mem.totalBytes).replacingOccurrences(of: "G", with: " GB")
            let usedStr = ByteFormat.short(mem.usedBytes)
            let pressureText = localizedPressure(mem.pressure, zh: zh)
            var detail = zh
                ? "空闲率 \(mem.availablePercent)%, 已用 \(usedStr), 压力 \(pressureText)"
                : "\(mem.availablePercent)% free, \(usedStr) used, \(pressureText) pressure"
            if mem.swapUsedBytes > 0 {
                detail += ", Swap \(ByteFormat.short(mem.swapUsedBytes))"
            }
            rows.append(TableRow(
                key: zh ? "统一内存" : "Memory",
                value: "\(totalStr) (\(detail))"
            ))
        }

        // 5. Storage Capacity
        let storagePrefix = s.storage.isInternalSSD
            ? (zh ? "内置 SSD " : "Internal SSD ")
            : (zh ? "启动盘 " : "Startup Disk ")
        var storageVal = "\(storagePrefix)\(ByteFormat.disk(s.storage.totalBytes)), "
        storageVal += zh
            ? "已用 \(ByteFormat.disk(s.storage.usedBytes)), 剩余 \(ByteFormat.disk(s.storage.availableBytes))"
            : "\(ByteFormat.disk(s.storage.usedBytes)) used, \(ByteFormat.disk(s.storage.availableBytes)) free"
        var hwHints: [String] = []
        if let model = s.storage.physicalModel { hwHints.append(model) }
        if s.storage.smart == nil, let smart = s.storage.smartStatus {
            hwHints.append("SMART \(formatSmartStatus(smart, zh: zh, useColor: useColor))")
        }
        if !hwHints.isEmpty {
            storageVal += " (\(hwHints.joined(separator: " · ")))"
        }
        if !s.storage.extraVolumes.isEmpty {
            let extras = s.storage.extraVolumes.prefix(2).map {
                "\($0.name) \(ByteFormat.disk($0.availableBytes))/\(ByteFormat.disk($0.totalBytes))"
            }.joined(separator: ", ")
            storageVal += zh ? "; 另挂载: \(extras)" : "; Other: \(extras)"
        }
        rows.append(TableRow(key: zh ? "硬盘存储" : "Storage", value: storageVal))

        // 6. SSD Health & Lifetime Telemetry (NVMe SMART)
        if let smart = s.storage.smart {
            let smartHealthBadge = colorize(
                "\(smart.healthRemainingPercent)%",
                code: smart.healthRemainingPercent >= 80 ? "32" : "33",
                useColor: useColor
            )
            let readStr = ByteFormat.disk(smart.dataReadBytes)
            let writeStr = ByteFormat.disk(smart.dataWrittenBytes)
            let smartLabel = s.storage.smartStatus.map { formatSmartStatus($0, zh: zh, useColor: useColor) }
            var parts: [String] = []
            if let smartLabel {
                parts.append(zh ? "健康度 \(smartHealthBadge) (SMART \(smartLabel) · 备用块 \(smart.availableSparePercent)%)"
                                : "Health \(smartHealthBadge) (SMART \(smartLabel) · Spare \(smart.availableSparePercent)%)")
            } else {
                parts.append(zh ? "健康度 \(smartHealthBadge) (备用块 \(smart.availableSparePercent)%)"
                                : "Health \(smartHealthBadge) (Spare \(smart.availableSparePercent)%)")
            }
            parts.append(zh ? "通电 \(smart.powerOnHours) 小时 (\(smart.powerCycles) 次)"
                            : "Power-on \(smart.powerOnHours)h (\(smart.powerCycles) cycles)")
            parts.append(zh ? "累计读 \(readStr) / 写 \(writeStr)" : "Read \(readStr) / Written \(writeStr)")
            if let tempC = smart.temperatureCelsius {
                parts.append("\(tempC)°C")
            }
            if smart.mediaErrors > 0 {
                parts.append(colorize(zh ? "媒体错误 \(smart.mediaErrors)" : "\(smart.mediaErrors) media errors", code: "31", useColor: useColor))
            }
            rows.append(TableRow(key: zh ? "硬盘健康" : "SSD Health", value: parts.joined(separator: " · ")))
        }

        // 7. Battery & Power
        if s.battery.hasBattery {
            let healthLabel = localizedBatteryHealth(s.battery.health, zh: zh)
            let healthColored = colorHealth(
                "\(healthLabel) \(s.battery.healthPercent)%",
                isGood: s.battery.health == "normal" && s.battery.healthPercent >= 80,
                useColor: useColor
            )
            let sourceText: String
            if s.battery.powerSource == "acPower" {
                sourceText = s.battery.isCharging ? (zh ? "充电中" : "Charging") : (zh ? "外接供电" : "AC Power")
            } else {
                sourceText = zh ? "电池供电" : "On Battery"
            }
            let tempStr = String(format: "%.1f°C", s.battery.temperatureCelsius)
            var statusParts = [
                zh ? "\(s.battery.percent)% (\(sourceText))" : "\(s.battery.percent)% (\(sourceText))",
                zh ? "健康度 \(healthColored)" : "Health \(healthColored)",
                zh ? "\(s.battery.cycleCount) 次循环" : "\(s.battery.cycleCount) cycles",
                tempStr
            ]
            if let mins = s.battery.timeRemainingMinutes, mins > 0 {
                let h = mins / 60
                let m = mins % 60
                let timeStr = h > 0 ? "\(h)h\(m)m" : "\(m)m"
                statusParts.append(zh ? "预计 \(timeStr)" : "ETA \(timeStr)")
            }
            rows.append(TableRow(key: zh ? "电池状态" : "Battery", value: statusParts.joined(separator: " · ")))

            // Extra geeker cell & adapter detail row
            var detailParts: [String] = []
            if s.battery.designCapacityMah > 0 {
                if s.battery.remainingCapacityMah > 0 {
                    detailParts.append(zh
                        ? "容量 \(s.battery.remainingCapacityMah) / \(s.battery.maxCapacityMah) mAh (原厂 \(s.battery.designCapacityMah))"
                        : "Cap \(s.battery.remainingCapacityMah)/\(s.battery.maxCapacityMah) mAh (Design \(s.battery.designCapacityMah))")
                } else {
                    detailParts.append(zh
                        ? "容量 \(s.battery.maxCapacityMah) / \(s.battery.designCapacityMah) mAh"
                        : "Cap \(s.battery.maxCapacityMah)/\(s.battery.designCapacityMah) mAh")
                }
            }
            if s.battery.voltage > 0 {
                let vStr = String(format: "%.2fV", s.battery.voltage)
                if s.battery.watts > 0.2 {
                    let wStr = String(format: "%.1fW", s.battery.watts)
                    detailParts.append("\(vStr) · \(wStr) (\(s.battery.amperageMa) mA)")
                } else {
                    detailParts.append(vStr)
                }
            }
            if let adapterW = s.battery.adapterWatts {
                if let adapterName = s.battery.adapterName, !adapterName.isEmpty {
                    detailParts.append(zh ? "适配器 \(adapterW)W (\(adapterName))" : "Adapter \(adapterW)W (\(adapterName))")
                } else {
                    detailParts.append(zh ? "适配器 \(adapterW)W" : "Adapter \(adapterW)W")
                }
            }
            if let sysLoad = s.battery.systemLoadWatts {
                detailParts.append(zh ? String(format: "整机负载 %.1fW", sysLoad) : String(format: "System %.1fW", sysLoad))
            }
            if let sysLimit = s.battery.systemChargeLimit {
                detailParts.append(zh ? "系统充电上限 \(sysLimit)%" : "System Cap \(sysLimit)%")
            } else if s.battery.optimizedChargingEngaged {
                detailParts.append(zh ? "优化电池充电生效中" : "Optimized Charging Active")
            }
            if !detailParts.isEmpty {
                rows.append(TableRow(key: zh ? "电池详情" : "Battery Info", value: detailParts.joined(separator: " · ")))
            }
        } else {
            rows.append(TableRow(
                key: zh ? "电源电池" : "Power",
                value: zh ? "桌面机型 (无内置电池，AC 供电)" : "Desktop Mac (AC Power, no battery)"
            ))
        }

        // 8. System & Firmware
        var sysVal = "macOS \(s.hardware.osVersion)"
        if !s.hardware.osBuild.isEmpty {
            sysVal += " (Build \(s.hardware.osBuild))"
        }
        if let fw = s.hardware.firmwareVersion {
            sysVal += zh ? ", 固件 \(fw)" : ", Firmware \(fw)"
        }
        rows.append(TableRow(key: zh ? "系统" : "System", value: sysVal))

        // 9. Network
        let activeNets = s.networks.filter { $0.isActive }
        let inactiveCount = s.networks.count - activeNets.count
        let netVal: String
        if activeNets.isEmpty {
            netVal = zh ? "无活跃网络连接 (共 \(s.networks.count) 个接口)" : "No active network (\(s.networks.count) interfaces)"
        } else {
            let mainSummary = activeNets.prefix(2).map { net in
                var details: [String] = []
                if let v4 = net.ipv4Address { details.append(v4) }
                if net.ipv6Address != nil {
                    details.append("IPv6 ✓")
                } else if net.ipv6AutoConfigured {
                    details.append(zh ? "IPv6 自动" : "IPv6 Auto")
                }
                let suffix = details.isEmpty ? "" : " (\(details.joined(separator: ", ")))"
                return "\(net.interface) \(net.serviceName)\(suffix)"
            }.joined(separator: "; ")
            if inactiveCount > 0 {
                netVal = mainSummary + (zh ? " (另有 \(inactiveCount) 个待机接口)" : " (+\(inactiveCount) standby)")
            } else {
                netVal = mainSummary
            }
        }
        rows.append(TableRow(key: zh ? "网络" : "Network", value: netVal))

        // 10. Displays
        if !s.displays.isEmpty {
            let dispVal = s.displays.map { d in
                var resLabel = d.pixelResolution ?? d.resolution ?? ""
                if let res = d.resolution, let atIdx = res.firstIndex(of: "@") {
                    let hz = res[atIdx...].trimmingCharacters(in: .whitespaces)
                        .replacingOccurrences(of: ".00Hz", with: "Hz")
                    if !resLabel.isEmpty {
                        resLabel += " \(hz)"
                    } else {
                        resLabel = hz
                    }
                }
                let loc = d.isBuiltIn ? (zh ? "内置" : "Built-in") : (zh ? "外接" : "External")
                let parts = [d.name, resLabel, loc].filter { !$0.isEmpty }
                return parts.joined(separator: " · ")
            }.joined(separator: " / ")
            rows.append(TableRow(key: zh ? "显示器" : "Display", value: dispVal))
        }

        // 11. MDM / DEP Enrollment
        let mdmVal = formatMDMStatus(s.security, zh: zh, useColor: useColor)
        rows.append(TableRow(key: zh ? "MDM 监管锁" : "MDM / DEP", value: mdmVal))

        // 12. Activation Lock & Find My
        let lockVal = formatActivationLock(s.security, zh: zh, useColor: useColor)
        rows.append(TableRow(key: zh ? "激活锁" : "Activation", value: lockVal))

        // 13. Apple ID Login
        let appleIDVal = formatAppleIDStatus(s.security, zh: zh, useColor: useColor)
        rows.append(TableRow(key: "Apple ID", value: appleIDVal))

        // 14. Security (SIP & FileVault)
        let sipText = formatBoolState(s.security.sipEnabled, on: zh ? "已开启" : "On", off: zh ? "已关闭" : "Off", unknown: zh ? "未知" : "Unknown")
        let fvText = formatBoolState(s.security.fileVaultEnabled, on: zh ? "已开启" : "On", off: zh ? "未开启" : "Off", unknown: zh ? "未知" : "Unknown")
        rows.append(TableRow(
            key: zh ? "系统防护" : "Protection",
            value: "SIP: \(sipText) · FileVault: \(fvText)"
        ))

        return rows
    }

    // MARK: - Field Formatters

    private static func formatMDMStatus(_ sec: MacSecuritySummary, zh: Bool, useColor: Bool) -> String {
        let depStr = formatBoolState(sec.depEnrolled, on: zh ? "是" : "Yes", off: zh ? "否" : "No", unknown: zh ? "未知" : "Unknown")
        let mdmStr = formatBoolState(sec.mdmEnrolled, on: zh ? "是" : "Yes", off: zh ? "否" : "No", unknown: zh ? "未知" : "Unknown")

        if sec.depEnrolled == false && sec.mdmEnrolled == false {
            let label = zh ? "无监管锁 (DEP: 否 · MDM: 否)" : "Clean (DEP: No · MDM: No)"
            return colorize(label, code: "32", useColor: useColor)
        }
        if sec.depEnrolled == true || sec.mdmEnrolled == true {
            let approved = sec.mdmUserApproved == true ? (zh ? " · 已用户批准" : " · User Approved") : ""
            let label = zh ? "受监管/有锁 (DEP: \(depStr) · MDM: \(mdmStr)\(approved))" : "Enrolled (DEP: \(depStr) · MDM: \(mdmStr)\(approved))"
            return colorize(label, code: "33", useColor: useColor)
        }
        return "DEP: \(depStr) · MDM: \(mdmStr)"
    }

    private static func formatActivationLock(_ sec: MacSecuritySummary, zh: Bool, useColor: Bool) -> String {
        let fmmStr: String
        switch sec.findMyBound {
        case .some(true): fmmStr = zh ? "Find My 已绑定" : "Find My Bound"
        case .some(false): fmmStr = zh ? "Find My 未绑定" : "Find My Unbound"
        case .none: fmmStr = zh ? "Find My 未知" : "Find My Unknown"
        }

        switch sec.activationLockEnabled {
        case .some(true):
            let label = zh ? "已开启 (\(fmmStr))" : "Enabled (\(fmmStr))"
            return colorize(label, code: "33", useColor: useColor)
        case .some(false):
            let label = zh ? "未开启 (\(fmmStr))" : "Disabled (\(fmmStr))"
            return colorize(label, code: "32", useColor: useColor)
        case .none:
            return zh ? "未知 (\(fmmStr))" : "Unknown (\(fmmStr))"
        }
    }

    private static func formatAppleIDStatus(_ sec: MacSecuritySummary, zh: Bool, useColor: Bool) -> String {
        switch sec.appleIDReadStatus {
        case .signedOut:
            return colorize(zh ? "未登录" : "Signed Out", code: "32", useColor: useColor)
        case .unavailable:
            return zh ? "受保护/无法读取" : "Protected / Unavailable"
        case .signedIn:
            let names = sec.appleIDAccounts.map { acc in
                var tags: [String] = []
                if acc.isManaged { tags.append("Managed") }
                if acc.findMyMacEnabled { tags.append("FindMy") }
                return tags.isEmpty ? acc.accountDisplay : "\(acc.accountDisplay) [\(tags.joined(separator: ","))]"
            }.joined(separator: ", ")
            return zh
                ? "已登录 \(sec.appleIDAccounts.count) 个账号 (\(names))"
                : "Signed In (\(names))"
        }
    }

    private static func formatSmartStatus(_ raw: String, zh: Bool, useColor: Bool) -> String {
        let lower = raw.lowercased()
        if lower.contains("verified") {
            return colorize(zh ? "正常" : "Verified", code: "32", useColor: useColor)
        }
        if lower.contains("failing") || lower.contains("failed") {
            return colorize(zh ? "异常!" : "Failing!", code: "31", useColor: useColor)
        }
        return raw
    }

    private static func formatBoolState(_ value: Bool?, on: String, off: String, unknown: String) -> String {
        switch value {
        case .some(true): return on
        case .some(false): return off
        case .none: return unknown
        }
    }

    private static func localizedPressure(_ raw: String, zh: Bool) -> String {
        switch raw {
        case "normal": return zh ? "正常" : "Normal"
        case "warning": return zh ? "较高" : "Warning"
        case "critical": return zh ? "高压" : "Critical"
        default: return raw
        }
    }

    private static func localizedBatteryHealth(_ raw: String, zh: Bool) -> String {
        switch raw {
        case "normal": return zh ? "正常" : "Normal"
        case "replaceSoon": return zh ? "建议更换" : "Replace Soon"
        case "replaceNow": return zh ? "需尽快更换" : "Replace Now"
        case "serviceBattery": return zh ? "建议维修" : "Service"
        default: return zh ? "未知" : "Unknown"
        }
    }

    private static func colorHealth(_ text: String, isGood: Bool, useColor: Bool) -> String {
        colorize(text, code: isGood ? "32" : "33", useColor: useColor)
    }

    private static func colorize(_ text: String, code: String, useColor: Bool) -> String {
        guard useColor else { return text }
        return "\u{001B}[\(code)m\(text)\u{001B}[0m"
    }

    // MARK: - Terminal Display Width & Word-Safe ANSI Wrapping

    public static func displayWidth(_ text: String) -> Int {
        let stripped = stripANSI(text)
        var width = 0
        for scalar in stripped.unicodeScalars {
            width += scalarDisplayWidth(scalar)
        }
        return width
    }

    public static func stripANSI(_ text: String) -> String {
        var result = ""
        result.reserveCapacity(text.count)
        var idx = text.startIndex
        while idx < text.endIndex {
            if text[idx] == "\u{001B}" {
                let next = text.index(after: idx)
                if next < text.endIndex, text[next] == "[" {
                    var scan = text.index(after: next)
                    while scan < text.endIndex {
                        let ch = text[scan]
                        scan = text.index(after: scan)
                        if ch >= "@" && ch <= "~" { break }
                    }
                    idx = scan
                    continue
                }
            }
            result.append(text[idx])
            idx = text.index(after: idx)
        }
        return result
    }

    private static func padRight(_ text: String, to targetWidth: Int) -> String {
        let current = displayWidth(text)
        guard current < targetWidth else { return text }
        return text + String(repeating: " ", count: targetWidth - current)
    }

    /// Word-aware wrapping that preserves active ANSI SGR color sequences across line breaks.
    public static func wrapPreservingANSI(_ text: String, maxWidth: Int) -> [String] {
        guard maxWidth > 0 else { return [text] }
        if displayWidth(text) <= maxWidth {
            return [text]
        }

        enum Segment {
            case ansi(String)
            case space(String)
            case word(String, width: Int)
            case wideChar(String, width: Int)
        }

        // Tokenize preserving ANSI SGR sequences and grouping ASCII words together so they don't split mid-word.
        var segments: [Segment] = []
        var idx = text.startIndex
        while idx < text.endIndex {
            if text[idx] == "\u{001B}" {
                let next = text.index(after: idx)
                if next < text.endIndex, text[next] == "[" {
                    var scan = text.index(after: next)
                    while scan < text.endIndex {
                        let ch = text[scan]
                        scan = text.index(after: scan)
                        if ch >= "@" && ch <= "~" { break }
                    }
                    segments.append(.ansi(String(text[idx..<scan])))
                    idx = scan
                    continue
                }
            }

            let ch = text[idx]
            if ch == " " {
                var scan = text.index(after: idx)
                while scan < text.endIndex, text[scan] == " " {
                    scan = text.index(after: scan)
                }
                segments.append(.space(String(text[idx..<scan])))
                idx = scan
                continue
            }

            let cw = ch.unicodeScalars.reduce(0) { $0 + scalarDisplayWidth($1) }
            if cw > 1 {
                segments.append(.wideChar(String(ch), width: cw))
                idx = text.index(after: idx)
            } else {
                // Accumulate contiguous non-space narrow token (e.g. "AP4096Z", "Verified").
                var scan = text.index(after: idx)
                var widthSum = cw
                while scan < text.endIndex {
                    let nextCh = text[scan]
                    if nextCh == " " || nextCh == "\u{001B}" { break }
                    let ncw = nextCh.unicodeScalars.reduce(0) { $0 + scalarDisplayWidth($1) }
                    if ncw > 1 { break }
                    widthSum += ncw
                    scan = text.index(after: scan)
                }
                segments.append(.word(String(text[idx..<scan]), width: widthSum))
                idx = scan
            }
        }

        var lines: [String] = []
        var currentLine = ""
        var currentWidth = 0
        var activeSGR: String? = nil

        func flushLine() {
            var lineOut = currentLine
            while lineOut.hasSuffix(" ") { lineOut.removeLast() }
            if activeSGR != nil {
                lineOut += "\u{001B}[0m"
            }
            lines.append(lineOut)
            currentLine = activeSGR ?? ""
            currentWidth = 0
        }

        for seg in segments {
            switch seg {
            case .ansi(let seq):
                if seq == "\u{001B}[0m" {
                    activeSGR = nil
                } else {
                    activeSGR = seq
                }
                currentLine += seq

            case .space(let sp):
                if currentWidth == 0 { continue }
                let sw = sp.count
                if currentWidth + sw <= maxWidth {
                    currentLine += sp
                    currentWidth += sw
                } else {
                    flushLine()
                }

            case .wideChar(let s, let w):
                if currentWidth + w > maxWidth, currentWidth > 0 {
                    flushLine()
                }
                currentLine += s
                currentWidth += w

            case .word(let wStr, let w):
                if currentWidth + w <= maxWidth {
                    currentLine += wStr
                    currentWidth += w
                } else if w <= maxWidth {
                    if currentWidth > 0 { flushLine() }
                    currentLine += wStr
                    currentWidth += w
                } else {
                    // Single token exceeds full column width: split cleanly across lines.
                    for ch in wStr {
                        let cw = ch.unicodeScalars.reduce(0) { $0 + scalarDisplayWidth($1) }
                        if currentWidth + cw > maxWidth, currentWidth > 0 {
                            flushLine()
                        }
                        currentLine.append(ch)
                        currentWidth += cw
                    }
                }
            }
        }

        if currentWidth > 0 || lines.isEmpty {
            var tail = currentLine
            while tail.hasSuffix(" ") { tail.removeLast() }
            if activeSGR != nil && !tail.hasSuffix("\u{001B}[0m") {
                tail += "\u{001B}[0m"
            }
            lines.append(tail)
        }
        return lines
    }

    private static func scalarDisplayWidth(_ scalar: Unicode.Scalar) -> Int {
        if scalar.properties.generalCategory == .nonspacingMark ||
            scalar.properties.generalCategory == .enclosingMark ||
            scalar.properties.generalCategory == .format {
            return 0
        }
        let v = scalar.value
        let isWide =
            (0x1100...0x115F).contains(v) ||
            (0x2E80...0x303E).contains(v) ||
            (0x3041...0x33FF).contains(v) ||
            (0x3400...0x4DBF).contains(v) ||
            (0x4E00...0x9FFF).contains(v) ||
            (0xA960...0xA97C).contains(v) ||
            (0xAC00...0xD7A3).contains(v) ||
            (0xF900...0xFAFF).contains(v) ||
            (0xFE10...0xFE19).contains(v) ||
            (0xFE30...0xFE6F).contains(v) ||
            (0xFF01...0xFF60).contains(v) ||
            (0xFFE0...0xFFE6).contains(v) ||
            (0x1F300...0x1FAFF).contains(v) ||
            (0x20000...0x2FFFD).contains(v)
        return isWide ? 2 : 1
    }
}
