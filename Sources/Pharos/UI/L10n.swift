import Foundation
import SwiftUI
import PharosCore

enum AppLanguage: String, CaseIterable, Identifiable {
    case english = "en"
    case simplifiedChinese = "zh-Hans"
    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .english: return "English"
        case .simplifiedChinese: return "简体中文"
        }
    }

    var locale: Locale {
        switch self {
        case .english: return Locale(identifier: "en_US")
        case .simplifiedChinese: return Locale(identifier: "zh_CN")
        }
    }
}

/// App-wide UI strings for en / zh-Hans. Live-switchable: views observe `L10n.shared`.
final class L10n: ObservableObject {
    static let shared = L10n()

    @Published var language: AppLanguage {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: "appLanguage") }
    }

    private init() {
        if let saved = UserDefaults.standard.string(forKey: "appLanguage"),
           let lang = AppLanguage(rawValue: saved) {
            language = lang
        } else {
            language = Self.systemDefaultLanguage()
        }
    }

    private static func systemDefaultLanguage() -> AppLanguage {
        let preferred = Locale.preferredLanguages.first ?? "en"
        return preferred.hasPrefix("zh") ? .simplifiedChinese : .english
    }

    func resetLanguage() {
        UserDefaults.standard.removeObject(forKey: "appLanguage")
        language = Self.systemDefaultLanguage()
    }

    private var en: Bool { language == .english }
    public var isChinese: Bool { language == .simplifiedChinese }

    // MARK: - Popover / shared
    // MARK: - Shared

    var appTitle: String { en ? "Dev Ports" : "开发端口" }
    var loading: String { en ? "Scanning…" : "扫描中…" }
    var refreshNow: String { en ? "Refresh Now" : "立即刷新" }
    var settings: String { en ? "Settings" : "设置" }
    var settingsEllipsis: String { en ? "Settings…" : "设置…" }
    var mainWindow: String { en ? "Main Window…" : "主窗口…" }
    var quit: String { en ? "Quit" : "退出" }
    var back: String { en ? "Back" : "返回" }
    var projects: String { en ? "Projects" : "项目" }
    var languageTitle: String { en ? "Language" : "语言" }

    var noProjects: String { en ? "No listening projects" : "没有正在监听端口的项目" }
    var noProjectsDesc: String {
        en ? "Start a dev server (npm run dev, python -m http.server…) and it will show up here."
           : "启动一个开发服务（npm run dev、python -m http.server…）后会显示在这里。"
    }
    var selectProject: String { en ? "Select a project" : "选择一个项目" }
    var selectProjectDesc: String {
        en ? "Choose a project in the sidebar to see its ports, processes and memory."
           : "在侧边栏选择项目，查看端口、进程与内存。"
    }

    func summary(projects: Int, memory: String) -> String {
        en ? "\(projects) project(s) · \(memory)" : "\(projects) 个项目 · \(memory)"
    }
    func processCount(_ n: Int) -> String { en ? "\(n) process(es)" : "\(n) 个进程" }
    func updated(_ age: String) -> String { en ? "Updated \(age)" : "更新于 \(age)" }
    var justNow: String { en ? "just now" : "刚刚" }
    func agoSeconds(_ n: Int) -> String { en ? "\(n)s ago" : "\(n) 秒前" }
    func agoMinutes(_ n: Int) -> String { en ? "\(n)m ago" : "\(n) 分钟前" }

    // MARK: - Project detail

    var ports: String { en ? "Ports" : "端口" }
    var memory: String { en ? "Memory" : "内存" }
    var processes: String { en ? "Processes" : "进程" }
    var directory: String { en ? "Directory" : "目录" }
    var listening: String { en ? "listening" : "监听" }
    var helper: String { en ? "child" : "子进程" }
    var localOnly: String { en ? "local only" : "仅本机" }
    var allInterfaces: String { en ? "all interfaces" : "所有网卡" }
    var localOnlyHelp: String { en ? "Bound to 127.0.0.1 — only this Mac can connect" : "绑定 127.0.0.1——仅本机可访问" }
    var allInterfacesHelp: String { en ? "Bound to 0.0.0.0 — reachable from your network" : "绑定 0.0.0.0——局域网可访问" }
    var pid: String { "PID" }
    var command: String { en ? "Command" : "命令" }

    // MARK: - Actions

    var openInBrowser: String { en ? "Open in Browser" : "在浏览器打开" }
    var revealInFinder: String { en ? "Show in Finder" : "在 Finder 中显示" }
    var stop: String { en ? "Stop" : "结束" }
    var stopProject: String { en ? "Stop Project" : "结束项目" }
    var forceKill: String { en ? "Force Kill" : "强制结束" }
    var stopConfirm: String { en ? "Confirm Stop" : "确认结束" }
    var stopping: String { en ? "Stopping…" : "正在结束…" }
    var quitConfirm: String { en ? "Confirm Quit" : "确认退出" }
    var quitting: String { en ? "Quitting…" : "正在退出…" }
    var removeConfirm: String { en ? "Confirm Remove" : "确认移除" }
    var moreActions: String { en ? "More Actions" : "更多操作" }
    var clearSearch: String { en ? "Clear" : "清除" }
    var cancel: String { en ? "Cancel" : "取消" }
    var confirm: String { en ? "Confirm" : "确认" }
    func confirmStopTitle(_ name: String) -> String { en ? "Stop \(name)?" : "结束「\(name)」？" }
    func confirmStopBody(_ n: Int) -> String {
        en ? "Sends SIGTERM to \(n) process(es). Unsaved state in those processes will be lost."
           : "将向 \(n) 个进程发送 SIGTERM，进程中未保存的状态会丢失。"
    }
    var stillRunning: String {
        en ? "Still running after SIGTERM." : "发送 SIGTERM 后仍在运行。"
    }

    // MARK: - Overview pages

    var dashboard: String { en ? "Dashboard" : "仪表盘" }
    var systemAndHardware: String { en ? "System & Hardware" : "系统与硬件" }
    var runtimeAndServices: String { en ? "Runtime & Services" : "环境与运行时" }
    var systemMaintenance: String { en ? "Maintenance" : "系统维护" }
    var appearance: String { en ? "Appearance" : "外观" }
    var overview: String { en ? "Overview" : "总览" }
    var systemMemory: String { en ? "System Memory" : "本机内存" }
    var portsOverview: String { en ? "Ports Overview" : "端口总览" }
    var memoryUsed: String { en ? "Memory Used" : "已用内存" }
    var appMemory: String { en ? "App" : "App 内存" }
    var wiredMemory: String { en ? "Wired" : "联动内存" }
    var compressedMemory: String { en ? "Compressed" : "已压缩" }
    var cachedFiles: String { en ? "Cached Files" : "缓存文件" }
    var freeMemory: String { en ? "Free" : "空闲" }
    var availableMemory: String { en ? "Available" : "可用" }
    var cachedReclaimable: String { en ? "Cached (reclaimable)" : "缓存（可回收）" }
    var swapUsed: String { en ? "Swap Used" : "已用交换" }
    var physicalMemory: String { en ? "Physical Memory" : "物理内存" }
    var pressure: String { en ? "Pressure" : "内存压力" }
    func pressureLabel(_ p: MemoryPressure) -> String {
        switch p {
        case .normal: return en ? "Normal" : "正常"
        case .warning: return en ? "Warning" : "警告"
        case .critical: return en ? "Critical" : "严重"
        }
    }
    var topApps: String { en ? "Top Apps by Memory" : "内存占用最高的应用" }
    var application: String { en ? "Application" : "应用" }
    var other: String { en ? "Other" : "其他" }
    var lastHour: String { en ? "Last hour" : "近 1 小时" }
    var memoryTrend: String { en ? "Memory Trend" : "内存趋势" }
    var devProjects: String { en ? "Dev Projects" : "开发项目" }
    var memoryByProject: String { en ? "Memory by Project" : "各项目内存" }
    var projectMemoryTreemapChoose: String { en ? "Choose a project" : "选择项目" }
    var projectMemoryTreemapEmpty: String { en ? "No project memory data" : "暂无项目内存数据" }
    func projectMemoryTreemapReadout(_ project: String, memory: String) -> String {
        "\(project) · \(memory)"
    }
    var portMap: String { en ? "Port Map" : "端口分布" }
    var portMapLocalOnly: String { en ? "Local only" : "仅本机" }
    var portMapNonLoopback: String { en ? "Non-loopback" : "非回环" }
    var portMapNonLoopbackHelp: String {
        en ? "Bound to at least one non-loopback address. Reachability depends on the address and firewall."
           : "至少绑定了一个非回环地址。实际可达性取决于监听地址和防火墙。"
    }
    var portMapAxis: String {
        en ? "Port numbers from 0 to 65535, with additional spacing between nearby ports"
           : "端口号从 0 到 65535，相邻端口适当拉开"
    }
    var portMapEmpty: String { en ? "No listening ports" : "没有正在监听的端口" }
    var portMapViewProject: String { en ? "View Project" : "查看项目" }
    func portMapPoint(_ port: UInt16, project: String) -> String {
        en ? "Port \(port), \(project)" : "端口 \(port)，\(project)"
    }
    func portMapGroup(_ port: UInt16, count: Int) -> String {
        en ? "\(count) ports near \(port)" : "端口 \(port) 附近的 \(count) 个端口"
    }
    func portMapPointSummary(_ memory: String?, count: Int) -> String {
        if en {
            let memoryLabel = memory.map { "Listener memory \($0)" } ?? "Listener memory unavailable"
            let portCount = count == 1 ? "1 project port" : "\(count) project ports"
            return "\(memoryLabel) · \(portCount)"
        }
        let memoryLabel = memory.map { "监听进程内存 \($0)" } ?? "监听进程内存不可用"
        return "\(memoryLabel) · 项目共 \(count) 个端口"
    }
    var project: String { en ? "Project" : "项目" }
    var port: String { en ? "Port" : "端口" }
    var exposed: String { en ? "Exposed" : "对外暴露" }
    var exposedHint: String {
        en ? "Ports bound to all interfaces are reachable from your local network."
           : "绑定到所有网卡的端口可被局域网访问。"
    }
    var copyURL: String { en ? "Copy Address" : "复制访问地址" }
    var copyPortNumber: String { en ? "Copy Port" : "复制端口号" }
    func closePortAction(_ port: UInt16) -> String {
        en ? "Release Port :\(port) (Terminate Process)" : "释放端口 :\(port) (结束进程)"
    }
    var shareOfSystem: String { en ? "of used memory" : "占已用内存" }
    var telemetryDevMemory: String { en ? "Dev Memory" : "开发内存" }
    var telemetryActiveServices: String { en ? "Active Ports" : "端口态势" }
    var telemetrySystemPulse: String { en ? "System Pulse" : "整机脉搏" }
    func telemetryProjectsPorts(_ projects: Int, _ ports: Int) -> String {
        en ? "\(projects) proj · \(ports) ports" : "\(projects) 项目 · \(ports) 端口"
    }
    func telemetryExposedCount(_ n: Int) -> String {
        en ? "\(n) exposed" : "\(n) 暴露"
    }
    var telemetryAllLocal: String { en ? "Local only" : "全本机" }
    func telemetryMemoryPressure(_ label: String) -> String {
        en ? "Mem \(label)" : "内存\(label)"
    }
    var telemetryClickSystemMemory: String { en ? "Open System Memory" : "查看系统内存" }
    var telemetryClickThermals: String { en ? "Open Fans & Temperature" : "查看风扇与温度" }
    var telemetryClickFilterExposed: String { en ? "Filter exposed services below" : "筛选下方对外暴露项目" }
    var collectingHistory: String {
        en ? "Collecting samples… the chart fills in over the next minutes."
           : "正在采集数据…图表会在接下来几分钟内逐渐填满。"
    }
    var time: String { en ? "Time" : "时间" }
    var used: String { en ? "Used" : "已用" }

    // MARK: - Settings

    var refreshEvery: String { en ? "Refresh every" : "刷新间隔" }
    func seconds(_ n: Int) -> String { en ? "\(n) s" : "\(n) 秒" }
    var showSystem: String { en ? "Show background apps" : "显示后台应用" }
    var showSystemHint: String {
        en ? "Include apps and system services that listen on ports (Spotify, AirPlay, Docker Desktop…)."
           : "同时显示监听端口的应用与系统服务（Spotify、AirPlay、Docker Desktop…）。"
    }
    var launchAtLogin: String { en ? "Launch at login" : "登录时启动" }
    var loginError: String {
        en ? "Only works from the installed app (/Applications)."
           : "仅在已安装的应用（/Applications）中可用。"
    }

    // Terminal
    var terminalTitle: String { en ? "Open projects in" : "项目启动终端" }
    var notInstalled: String { en ? "not installed" : "未安装" }
    func terminalFallback(_ app: String) -> String {
        en ? "\(app) couldn't open the launch script, so Terminal was used instead."
           : "\(app) 无法打开启动脚本，已改用「终端」。"
    }

    // Menu bar text & metrics
    var menuBarText: String { en ? "Menu bar shows" : "菜单栏显示" }
    func menuBarTextOption(_ o: MenuBarText) -> String {
        switch o {
        case .none: return en ? "Icon only" : "仅图标"
        case .projects: return en ? "Project count" : "项目数"
        case .ports: return en ? "Port count" : "端口数"
        case .memory: return en ? "Memory used %" : "内存占用 %"
        case .disk: return en ? "Startup disk used %" : "启动磁盘占用 %"
        case .battery: return en ? "Battery %" : "电池电量 %"
        }
    }
    func menuBarMetricName(_ m: MenuBarMetric) -> String {
        switch m {
        case .ports: return en ? "Listening Ports" : "监听端口"
        case .temperature: return en ? "Chip Temperature" : "芯片温度"
        case .memory: return en ? "System Memory" : "系统内存"
        case .projects: return en ? "Running Projects" : "运行项目"
        case .disk: return en ? "Startup Disk" : "系统磁盘"
        case .battery: return en ? "Battery Level" : "电池电量"
        }
    }
    var separatorDot: String { en ? "Dot ( · )" : "中点 ( · )" }
    var separatorPipe: String { en ? "Pipe ( | )" : "竖线 ( | )" }
    var separatorSpace: String { en ? "Space (   )" : "空格 (   )" }
    func separatorStyleName(_ s: MenuBarSeparator) -> String {
        switch s {
        case .dot: return separatorDot
        case .pipe: return separatorPipe
        case .space: return separatorSpace
        }
    }
    var menuBarComposerTitle: String { en ? "Menu Bar Composer" : "菜单栏多指标定制" }
    var menuBarComposerDesc: String {
        en ? "Freely combine, order and display real-time system metrics on the macOS menu bar"
           : "自由勾选、排序并在 macOS 顶部菜单栏实时组合展示"
    }
    var liveMenuBarPreview: String { en ? "1:1 Live Menu Bar Preview" : "菜单栏 1:1 实时预览" }
    var ringMetricTitle: String { en ? "Dynamic Ring Metric" : "动态圆环绑定指标" }
    var ringMetricHint: String {
        en ? "Determines which metric drives the status ring's fill percentage and health color."
           : "决定菜单栏左侧动态圆环反映哪个指标的负载比例与健康状态。"
    }
    var displayStyleTitle: String { en ? "Metric Display Style" : "指标展示样式" }
    var displayStyleHint: String {
        en ? "Choose between clean typography (minimal, zero visual noise), stacked gauges, or micro icons."
           : "选择纯净排版（推荐·极简无杂音）、双行硬件仪表或微缩图标。"
    }
    func displayStyleName(_ s: MenuBarDisplayStyle) -> String {
        switch s {
        case .valueOnly:
            return en ? "Clean Typography (Rec.)" : "纯净排版（推荐）"
        case .stacked:
            return en ? "Stacked Gauges" : "双行硬件仪表"
        case .iconAndValue:
            return en ? "Micro Icons + Values" : "微缩图标 + 数值"
        }
    }
    var ringBoundBadge: String { en ? "Linked to Ring" : "绑定圆环" }
    var activeOrderStripTitle: String { en ? "Display Order & Layout" : "菜单栏排列顺序" }
    var activeOrderStripHint: String {
        en ? "The first metric is linked to the status ring; click < > to reorder or × to hide."
           : "第 1 位指标与状态圆环直接绑定；点击 < > 调整顺序或 × 隐藏。"
    }
    var showMetricLabelsTitle: String { en ? "Show Metric Labels" : "显示微缩前缀标识" }
    var showMetricLabelsHint: String {
        en ? "Display short prefixes next to values (e.g. 8P · 52°C · MEM 68%)."
           : "在数字旁显示短前缀标识（如 8P · 52°C · MEM 68%）。"
    }
    var separatorStyleTitle: String { en ? "Separator Style" : "分隔符样式" }
    var presetProjectsMem: String { en ? "Projects + Mem" : "项目 + 内存" }
    var presetPortsTemp: String { en ? "Ports + Temp" : "端口 + 温度" }
    var presetTempMem: String { en ? "Temp + Memory" : "温度 + 内存" }
    var presetPortsTempMem: String { en ? "Ports + Temp + Mem" : "端口 + 温度 + 内存" }
    var presetIconOnly: String { en ? "Icon Only" : "仅图标" }
    var menuBarDisplayPreviewTipTitle: String { en ? "1:1 Status Bar Simulation" : "1:1 状态栏实时仿真" }
    var menuBarDisplayPreviewTipDesc: String {
        en ? "Simulates your macOS menu bar at actual pixel size. The dynamic progress ring is driven by the 1st metric."
           : "以真实像素 1:1 模拟 macOS 菜单栏。左侧动态圆环与列表第 1 位指标保持实时联动。"
    }
    var iconOnly: String { en ? "Icon Only" : "仅图标" }
    var openMenuBarComposer: String { en ? "Configure Menu Bar in Customize…" : "在「自定义」中配置菜单栏…" }

    var maxProjectsCapacity: String { en ? "Max projects capacity" : "最多项目数（容量上限）" }
    var maxPortsCapacity: String { en ? "Max ports capacity" : "最多端口数（容量上限）" }
    var capacityRingHint: String {
        en ? "Used to calculate the icon ring's fill percentage."
           : "用于计算菜单栏小图标环形进度的已用占比。"
    }

    // Global shortcut
    var hotkeyTitle: String { en ? "Open popover shortcut" : "打开菜单栏快捷键" }
    var hotkeyNone: String { en ? "Off" : "关闭" }
    var hotkeyFailed: String {
        en ? "That shortcut is already taken by another app." : "这个快捷键已被其他应用占用。"
    }

    // Notifications
    var notificationsTitle: String { en ? "Notifications" : "通知" }
    var notifyMemory: String { en ? "Memory usage or pressure alert" : "内存占用过载预警" }
    var notifyDisk: String { en ? "Startup disk space alert" : "磁盘快满预警" }
    var notifyFavoriteExit: String { en ? "A favorite project stops unexpectedly" : "常用项目意外停止时" }
    var notifyThermal: String { en ? "Chip temperature overheat alert" : "芯片高温过热预警" }
    var notifyBloat: String { en ? "Daemon memory bloat alert" : "守护进程内存异常膨胀预警" }
    var notifyAppUpdate: String { en ? "When an app update is available" : "发现应用新版本推送" }
    func notifyMemoryCaption(_ pct: Int) -> String {
        en ? "Alert when memory usage reaches ≥ \(pct)% or pressure turns critical"
           : "内存占用达 ≥ \(pct)% 或系统压力严重时触发提示"
    }
    func notifyThermalCaption(_ celsius: Int) -> String {
        en ? "Alert when peak CPU / GPU temperature reaches ≥ \(celsius)°C"
           : "CPU / GPU 峰值温度达 ≥ \(celsius)°C 时触发提示"
    }
    func notifyBloatCaption(_ mb: Int) -> String {
        en ? "Alert when reclaimable background daemon bloat reaches ≥ \(mb) MB"
           : "可回收的失控后台进程内存达 ≥ \(mb) MB 时触发提示"
    }
    func notifyDiskCaption(_ pct: Int) -> String {
        en ? "Alert when startup volume usage reaches ≥ \(pct)%"
           : "启动磁盘已用空间达 ≥ \(pct)% 时触发提示"
    }
    var autoSavedBadge: String { en ? "Auto-saved" : "已自动保存" }
    var notifyResetThresholds: String { en ? "Reset Thresholds" : "恢复默认阈值" }
    var notifyDiskThresholdTitle: String { en ? "Disk warning threshold" : "磁盘空间预警阈值" }
    func notifyDiskThresholdOption(_ t: Double) -> String {
        "\(Int((t * 100).rounded()))%"
    }
    var sendTestNotification: String { en ? "Send Test Notification" : "发送测试通知" }
    var enableAllNotifications: String { en ? "Enable All" : "全部开启" }
    var testNotificationSent: String { en ? "Test notification delivered" : "已发送测试通知" }
    var testNotificationTitle: String { en ? "Pharos Alert Test" : "Pharos 守护告警测试" }
    var testNotificationBody: String {
        en ? "Intelligent alert system is running. Foreground banners and sounds are active."
           : "智能告警系统运行正常，前台实时横幅与音效已就绪。"
    }
    var notifyThermalTitle: String { en ? "Chip Temperature Overheat" : "芯片温度过高告警" }
    func notifyThermalBody(_ temp: String, _ culprit: String?) -> String {
        if let culprit {
            return en ? "Peak temperature reached \(temp). Top load process: \(culprit)."
                      : "峰值温度达 \(temp)，当前高负载进程为 \(culprit)。"
        }
        return en ? "Peak temperature reached \(temp). Please inspect thermals and cooling."
                  : "峰值温度达 \(temp)，请注意散热与负载。"
    }
    var notifyBloatTitle: String { en ? "Daemon Memory Bloat" : "守护进程内存膨胀" }
    func notifyBloatBody(_ count: Int, _ reclaim: String, _ top: String) -> String {
        en ? "Detected \(count) bloated daemons (\(top)), reclaimable \(reclaim)."
           : "发现 \(count) 个失控后台守护进程（如 \(top)），可回收 \(reclaim) 内存。"
    }
    func notifyUpdateTitle(_ ver: String) -> String { en ? "Pharos v\(ver) Available" : "发现 Pharos 新版本 v\(ver)" }
    func notifyUpdateBody(_ ver: String) -> String {
        en ? "Click to open Settings and update in-app." : "点击立即前往设置进行应用内更新。"
    }
    var openSystemNotificationSettings: String {
        en ? "Open System Notification Settings" : "打开系统通知设置"
    }

    // In-App Active Alerts
    func inAppAlertThermalTitle(_ temp: Int) -> String {
        en ? "Chip Overheating (\(temp)°C)" : "芯片温度过高 (\(temp)°C)"
    }
    func inAppAlertThermalSub(_ culprit: String) -> String {
        en ? "Top process: \(culprit) · Click to inspect thermals" : "高负载进程: \(culprit) · 点击查看温控"
    }
    var inAppAlertMemoryTitle: String {
        en ? "High Memory Pressure" : "系统内存压力高"
    }
    func inAppAlertMemorySub(_ pct: Int) -> String {
        en ? "Memory used \(pct)% · Click to inspect memory" : "内存已用 \(pct)% · 点击治理高内存进程"
    }
    var inAppAlertBloatTitle: String {
        en ? "Daemon Memory Bloat" : "守护进程内存膨胀"
    }
    func inAppAlertBloatSub(_ bytes: String, _ top: String) -> String {
        en ? "Reclaimable \(bytes) (\(top)) · Click to reclaim" : "可回收 \(bytes)（\(top)）· 点击一键治理"
    }
    func inAppAlertDiskTitle(_ name: String) -> String {
        en ? "Low Disk Space (\(name))" : "\(name) 空间不足"
    }
    func inAppAlertDiskSub(_ free: String) -> String {
        en ? "Only \(free) free · Click to clean caches" : "仅剩 \(free) 可用 · 点击清理缓存"
    }
    func inAppAlertExitTitle(_ name: String) -> String {
        en ? "\(name) Stopped Unexpectedly" : "\(name) 异常退出"
    }
    var inAppAlertExitSub: String {
        en ? "Click to inspect services" : "点击查看服务端口"
    }
    var dismissAlert: String {
        en ? "Dismiss alert" : "忽略告警"
    }
    var viewDetailsAction: String {
        en ? "View Details" : "立即查看"
    }

    // Notification Center & Floating Pill
    var notificationCenterTitle: String { en ? "Notification Center" : "通知中心" }
    var notificationMarkAllRead: String { en ? "Mark All Read" : "全部已读" }
    var notificationClearAll: String { en ? "Clear" : "清空" }
    var notificationActiveSection: String { en ? "Active Alerts" : "当前活跃" }
    var notificationHistorySection: String { en ? "Recent Events" : "历史记录" }
    var notificationEmptyTitle: String { en ? "All Clear" : "暂无通知" }
    var notificationEmptySubtitle: String {
        en ? "System alerts and events will appear here."
           : "系统预警与关键事件将记录于此。"
    }
    func notificationMoreCount(_ n: Int) -> String {
        en ? "+\(n) more" : "+\(n) 条"
    }
    var notificationCollapseStack: String { en ? "Collapse" : "收起" }
    var notificationJustNow: String { en ? "Just now" : "刚刚" }
    var updateNowAction: String {
        en ? "Update Now" : "立即更新"
    }
    var dismissBanner: String {
        en ? "Dismiss" : "忽略"
    }
    var notificationsDenied: String {
        en ? "Notifications are turned off for Pharos in System Settings → Notifications."
           : "Pharos 的通知已在「系统设置 → 通知」中关闭。"
    }
    var notifyMemoryTitle: String { en ? "Memory pressure is high" : "内存压力较高" }
    func notifyMemoryBody(_ used: String, _ total: String) -> String {
        en ? "\(used) of \(total) in use. Quit apps or stop dev servers you don't need."
           : "已用 \(used) / \(total)。可以退出不用的应用或结束不需要的开发服务。"
    }
    func notifyDiskTitle(_ name: String) -> String { en ? "\(name) is almost full" : "\(name) 快满了" }
    func notifyDiskBody(_ free: String) -> String {
        en ? "Only \(free) available. Disk Cleanup can free temp files and caches."
           : "仅剩 \(free) 可用。可以用「磁盘清理」清理临时文件和缓存。"
    }
    func notifyExitTitle(_ name: String) -> String { en ? "\(name) stopped" : "\(name) 已停止" }
    func notifyExitBody(_ ports: String) -> String {
        en ? "It was listening on \(ports) and is no longer running." : "它之前监听 \(ports)，现在已不在运行。"
    }

    // Backup
    var backupTitle: String { en ? "Backup" : "备份" }
    var exportSettings: String { en ? "Export…" : "导出…" }
    var importSettings: String { en ? "Import…" : "导入…" }
    var backupHint: String {
        en ? "Favorite projects, browser presets and the popover layout as one JSON file. Importing adds new entries, skips ones you already have, and applies the saved popover layout."
           : "把常用项目、浏览器预设和下拉框布局导出为一个 JSON 文件。导入时只添加新的条目（已有的跳过），并应用备份里的下拉框布局。"
    }
    func exported(_ favorites: Int, _ presets: Int) -> String {
        en ? "Exported \(favorites) projects and \(presets) browser presets." : "已导出 \(favorites) 个常用项目和 \(presets) 个浏览器预设。"
    }
    func imported(_ favorites: Int, _ presets: Int, _ skipped: Int) -> String {
        en ? "Imported \(favorites) projects and \(presets) browser presets\(skipped > 0 ? ", skipped \(skipped) already present" : "")."
           : "已导入 \(favorites) 个常用项目和 \(presets) 个浏览器预设\(skipped > 0 ? "，跳过 \(skipped) 个已存在的" : "")。"
    }
    func backupFailed(_ reason: String) -> String { en ? "Backup failed: \(reason)" : "备份失败：\(reason)" }
    var backupInvalid: String { en ? "This file isn't a Pharos backup." : "这不是 Pharos 的备份文件。" }

    // MARK: - Favorites (saved workspaces)

    var favorites: String { en ? "Favorites" : "常用项目" }
    var runningProjects: String { en ? "Running" : "运行中的项目" }
    var folderFilterAll: String { en ? "All" : "全部" }
    var folderFilterExposed: String { en ? "Exposed" : "对外暴露" }
    var folderFilterPinned: String { en ? "Pinned" : "已收藏" }
    var folderSearchPlaceholder: String { en ? "Filter project or port…" : "搜项目或端口…" }
    var folderSearchEmpty: String { en ? "No matching running projects" : "没有匹配的运行中项目" }
    var folderOpenDetails: String { en ? "Details" : "详情" }
    func folderProcesses(_ n: Int) -> String {
        en ? "\(n) proc" : "\(n) 进程"
    }
    var addWorkspace: String { en ? "Add Workspace…" : "添加工作区…" }
    var addWorkspaceMessage: String {
        en ? "Choose project folders. Pharos reads package.json, Makefile, manage.py… to find the start command."
           : "选择项目文件夹。Pharos 会读取 package.json、Makefile、manage.py 等文件来识别启动命令。"
    }
    var favoritesEmpty: String {
        en ? "No favorites yet. Add a workspace folder, or click the star button on a running project to keep it here with its start command."
           : "还没有常用项目。添加一个工作区文件夹，或点击运行中项目的星标，把它连同启动命令保存到这里。"
    }
    var pinToFavorites: String { en ? "Add to Favorites" : "加入常用" }
    var pinned: String { en ? "In Favorites" : "已加入常用" }
    var pinHelp: String { en ? "Save to Favorites with the command it's running with" : "连同当前运行命令保存到常用项目" }
    var unpinHelp: String { en ? "Remove from Favorites" : "从常用项目移除" }
    var removeFavorite: String { en ? "Remove" : "移除" }
    var rename: String { en ? "Rename" : "重命名" }
    var notRunning: String { en ? "Not running" : "未运行" }
    var favoriteLauncherNoCommand: String { en ? "Start command not set" : "未配置启动命令" }
    var favoriteLauncherSetCommand: String { en ? "Set start command" : "设置启动命令" }
    var favoriteLauncherViewPorts: String { en ? "View ports" : "查看端口" }
    var favoriteLauncherDetails: String { en ? "Project details" : "项目详情" }
    func favoriteLauncherRunning(ports: String, memory: String) -> String {
        let running = en ? "Running" : "运行中"
        return ports.isEmpty ? "\(running) · \(memory)" : "\(running) · \(ports) · \(memory)"
    }
    var stoppedShort: String { en ? "off" : "未运行" }
    func notRunningLastPorts(_ ports: String) -> String { en ? "Not running · last seen on \(ports)" : "未运行 · 上次端口 \(ports)" }
    func runningSummary(ports: Int, memory: String) -> String {
        en ? "Running · \(ports) port(s) · \(memory)" : "运行中 · \(ports) 个端口 · \(memory)"
    }
    var startCommand: String { en ? "Start command" : "启动命令" }
    func commandSourceLabel(_ s: Favorite.CommandSource) -> String {
        switch s {
        case .detected: return en ? "detected from project files" : "从项目文件识别"
        case .running: return en ? "taken from the running process" : "取自正在运行的进程"
        case .custom: return en ? "set by you" : "手动设置"
        }
    }
    var noCommandSet: String { en ? "No start command — click edit to set one" : "没有启动命令——点编辑按钮设置" }
    var commandPlaceholder: String { en ? "e.g. pnpm run dev" : "例如 pnpm run dev" }
    var editCommand: String { en ? "Edit command" : "编辑命令" }
    var copyCommand: String { en ? "Copy cd + command" : "复制 cd + 命令" }
    var save: String { en ? "Save" : "保存" }
    var openInTerminal: String { en ? "Open in Terminal" : "在终端中启动" }
    var openInTerminalHint: String {
        en ? "Runs in a new Terminal window with your shell setup; Ctrl-C there stops it."
           : "在新的终端窗口里用你的 shell 环境运行；在那里按 Ctrl-C 即可停止。"
    }
    var alreadyRunningHint: String {
        en ? "Already running — starting again may fail with \"port in use\"."
           : "已在运行——再次启动可能会提示端口被占用。"
    }
    var detectedCommands: String { en ? "Other detected commands" : "识别到的其他命令" }
    var useThis: String { en ? "Use" : "使用" }
    var reviewScript: String { en ? "shell script — check it first" : "shell 脚本——请先确认内容" }
    var destructiveScript: String { en ? "discards changes" : "会丢弃改动" }
    var destructiveScriptHelp: String {
        en ? "This script runs commands like git reset --hard or rm -rf. Not offered as a one-click start command; type it yourself if you really want it."
           : "这个脚本含有 git reset --hard、rm -rf 等命令，不提供一键设为启动命令；确实需要请手动填写。"
    }
    var runningNow: String { en ? "Running now" : "当前运行" }
    var dismiss: String { en ? "Dismiss" : "关闭" }
    func folderMissing(_ dir: String) -> String { en ? "Folder not found: \(dir)" : "找不到文件夹：\(dir)" }
    func launchFailed(_ reason: String) -> String { en ? "Couldn't open Terminal: \(reason)" : "无法打开终端：\(reason)" }
    var favoritesLoadFailed: String {
        en ? "Saved favorites couldn't be read and were reset." : "已保存的常用项目无法读取，已重置。"
    }
    var favoritesSaveFailed: String { en ? "Couldn't save favorites." : "常用项目保存失败。" }

    // MARK: - Browser instances (Chromium-based)

    var chromeTitle: String { en ? "Browsers & Proxy" : "浏览器与代理网络" }
    var browsersAndNetwork: String { en ? "Browsers & Proxy" : "浏览器与代理网络" }
    var browsersAndNetworkSubtitle: String {
        en ? "Configure independent proxy routing per browser instance (Main Profile direct, Instance A on Proxy A, Instance B on Proxy B)"
           : "为不同浏览器配置独立的网络代理（常用主配置直连无代理、实例 A 走代理 A、实例 B 走代理 B）"
    }
    var mainProfileTitle: String { en ? "Main Profile (Default)" : "常用主配置 (Default)" }
    var mainProfileDirectDesc: String {
        en ? "Uses your daily bookmarks, logins, and extensions. Forced direct://, completely immune to proxy intercepts and localhost SSL errors."
           : "使用你的日常书签、登录状态与扩展。强制 direct:// 直连，免疫一切代理劫持与本地 SSL 异常。"
    }
    var proxyATitle: String { en ? "Isolated Instance · Proxy A" : "分流实例 A · 代理 A" }
    var proxyADesc: String {
        en ? "Isolated profile folder running through Proxy A (127.0.0.1:7890) for external AI and documentation."
           : "独立配置目录，走本地代理 A (127.0.0.1:7890)，用于海外 AI 接口、API 调试与文档检索。"
    }
    var proxyBTitle: String { en ? "Isolated Instance · Proxy B" : "分流实例 B · 代理 B" }
    var proxyBDesc: String {
        en ? "Isolated profile folder running through Proxy B (127.0.0.1:7897 / custom) for secondary network environments."
           : "独立配置目录，走备用代理 B (127.0.0.1:7897 或自定义)，满足多网络环境或不同节点需求。"
    }
    var launchMainDirect: String { en ? "Launch Main Direct" : "主配置直连启动" }
    var relaunchMainDirect: String { en ? "Relaunch Main Direct" : "主配置以直连重启" }
    var launchProxyA: String { en ? "Launch Proxy A" : "启动实例 A" }
    var launchProxyB: String { en ? "Launch Proxy B" : "启动实例 B" }
    var relaunchWithProxy: String { en ? "Relaunch with Proxy" : "以该代理重启" }
    var startWithProxy: String { en ? "Start with Proxy" : "以该代理启动" }
    var mainBadgeRunningDirect: String { en ? "Running · Direct" : "运行中 · 已直连" }
    var mainBadgeRunningSystem: String { en ? "Running · System" : "运行中 · 跟随系统" }
    var badgeNotRunning: String { en ? "Not Running" : "未运行" }
    func isolatedProxyAName(_ browser: String) -> String { en ? "\(browser) · Proxy A" : "\(browser) · 代理 A" }
    func isolatedProxyBName(_ browser: String) -> String { en ? "\(browser) · Proxy B" : "\(browser) · 代理 B" }
    var currentRunningProxy: String { en ? "Running with this proxy" : "当前已生效" }
    var proxyDirectPill: String { en ? "Direct" : "纯净直连" }
    var proxyClashPill: String { en ? "Clash Rule" : "Clash 规则" }
    var proxyAPill: String { en ? "Proxy A · 7890" : "代理 A · 7890" }
    var proxyBPill: String { en ? "Proxy B · 7897" : "代理 B · 7897" }
    var proxySystemPill: String { en ? "System" : "跟随系统" }
    var proxyCustomPill: String { en ? "Custom…" : "自定义…" }
    var proxySystemShort: String { en ? "System" : "系统" }
    var proxyDirectShort: String { en ? "Direct" : "直连" }
    var proxyClashShort: String { en ? "Clash" : "Clash" }
    var proxyNodeShort: String { en ? "Node" : "节点" }
    var proxyCustomShort: String { en ? "Custom" : "自定义" }
    var browserActiveChannels: String { en ? "Active Channels" : "在线信道" }
    var browserStandbyChannels: String { en ? "Standby Presets" : "待命预设" }
    var browserOnlineShort: String { en ? "LIVE" : "在线" }
    var browserStandbyShort: String { en ? "STANDBY" : "待命" }
    var browserRouteLabel: String { en ? "Routing" : "代理分流" }
    var browserSignalDirect: String { en ? "Local Direct" : "本机直连" }
    var browserSignalSystem: String { en ? "macOS System" : "系统网络" }
    var browserFinderShort: String { en ? "Finder" : "目录" }
    var browserDevToolsShort: String { en ? "DevTools" : "调试" }
    var browserEditShort: String { en ? "Edit" : "编辑" }
    var ticketPassCode: String { "PHAROS" }
    var ticketRouteCaption: String { en ? "SEA LANE" : "航线" }
    var ticketProfileCaption: String { en ? "PROFILE" : "配置" }
    var ticketMemoryCaption: String { en ? "LOAD" : "内存" }
    var ticketStatusLive: String { en ? "UNDERWAY" : "航行中" }
    var ticketStatusStandby: String { en ? "DOCKED" : "待发" }
    var ticketConfigTitle: String { en ? "Instance Configuration" : "端口与实例配置" }
    var createInstanceAction: String { en ? "Create Instance" : "创建实例" }
    var saveAsPresetAction: String { en ? "Save as Preset" : "保存为预设" }
    var ticketNoPortLabel: String { en ? "CONFIG" : "配置" }
    var clashCoreOffline: String { en ? "Proxy Core Offline" : "代理内核未运行" }
    func browserChannelsSummary(running: Int, presets: Int) -> String {
        en ? "\(running) running · \(presets) saved" : "\(running) 运行中 · \(presets) 预设"
    }
    var proxyFollowSystemDesc: String { en ? "Follow macOS System / TUN" : "跟随 macOS 系统网络 / TUN 代理" }
    var relaunchBrowserTitle: String { en ? "Relaunch Browser to Apply Proxy?" : "重启浏览器以应用新模式？" }
    func relaunchBrowserMessage(_ mode: String) -> String {
        en ? "Switching to “\(mode)” requires restarting this browser instance. Open tabs and unsaved pages will close."
           : "切换至「\(mode)」模式需要重启该浏览器实例。当前所有打开的页面和标签页将被关闭并重新载入。确定要继续吗？"
    }
    var relaunchNow: String { en ? "Relaunch & Apply" : "立即重启并应用" }
    func relaunchSuccessToast(_ mode: String) -> String {
        en ? "Relaunched with “\(mode)”" : "已以「\(mode)」模式重启"
    }
    var proxyDirectToast: String { en ? "Switched to Pure Direct" : "已切换至纯净直连" }
    var proxySystemToast: String { en ? "Switched to Follow System" : "已切换至跟随系统" }
    func proxyClashToast(_ port: Int) -> String {
        en ? "Switched to Clash Rule (:\(port))" : "已切换至 Clash 规则 (:\(port))"
    }
    var proxyNodeOption: String { en ? "Exit Node" : "指定出口节点" }
    var proxyModeBarTitle: String { en ? "Startup & Proxy Mode" : "启动与代理模式" }
    var clashControlHub: String { en ? "Clash / Mihomo Network Hub" : "Clash / Mihomo 实时网络控制中心" }
    var clashClientRunning: String { en ? "Running" : "运行中" }
    var clashClientStopped: String { en ? "No Running Client" : "未检测到运行中的客户端" }
    var clashClientStoppedHint: String {
        en ? "Supports automatic detection for Mihomo Party, Clash Verge Rev, Clash Nyanpasu, ClashX, and Mihomo Core"
           : "支持自动探测 Mihomo Party、Clash Verge Rev、Clash Nyanpasu、ClashX 及独立 Mihomo 内核"
    }
    var clashRoutingMode: String { en ? "Routing Mode" : "当前路由模式" }
    var clashModeRule: String { en ? "Rule" : "规则模式" }
    var clashModeDirect: String { en ? "Direct" : "直连模式" }
    var clashModeGlobal: String { en ? "Global" : "全局模式" }
    var clashModeScript: String { en ? "Script" : "脚本模式" }
    var clashModeRuleDesc: String { en ? "Smart split routing" : "智能海外分流" }
    var clashModeDirectDesc: String { en ? "100% direct" : "本地纯净无代理" }
    var clashModeGlobalDesc: String { en ? "Force proxy" : "强制全部代理" }
    var clashResetConnections: String { en ? "Close Connections" : "一键切断活跃连接" }
    var clashResetConnectionsHint: String {
        en ? "Close existing sockets to force traffic migration immediately"
           : "切模后立即切断旧长连接，确保新请求走新通道"
    }
    var clashCopyTerminalProxy: String { en ? "Copy Terminal Proxy" : "复制终端 export 代理" }
    var clashCopyTerminalUnset: String { en ? "Copy Terminal Unset" : "复制终端 unset 清除" }
    var clashMixedPort: String { en ? "Mixed Port" : "混合端口" }
    var clashSocksPort: String { en ? "SOCKS Port" : "SOCKS 端口" }
    var clashTunMode: String { en ? "TUN Mode" : "TUN 虚拟网卡" }
    var clashTunEnabled: String { en ? "Enabled" : "已开启" }
    var clashTunDisabled: String { en ? "Disabled" : "未开启" }
    var clashActiveConnections: String { en ? "Active Connections" : "活跃连接数" }
    var clashTrafficRate: String { en ? "Real-time Traffic" : "实时流量速率" }

    // Browser Proxy Isolation Matrix
    var browserProxyMatrix: String { en ? "Browser Proxy Isolation Matrix" : "浏览器代理策略快速矩阵" }
    var browserProxyMatrixSubtitle: String {
        en ? "Quickly launch isolated browser instances with dedicated proxy stacks"
           : "为不同的开发与调研场景一键启动带独立网络栈的浏览器实例"
    }
    var directNoProxyTitle: String { en ? "Local Dev Direct Browser" : "本地调试浏览器 (纯净直连)" }
    var directNoProxyDesc: String {
        en ? "Forced direct:// with no proxy. Completely immune to proxy intercepts and localhost SSL errors."
           : "强制 direct:// 直连，绝不走代理。彻底免疫代理劫持与本地 localhost/127.0.0.1 证书异常。"
    }
    var clashProxyTitle: String { en ? "AI & Research Browser" : "海外研报 / AI 浏览器 (代理)" }
    var clashProxyDesc: String {
        en ? "Forced through Clash proxy (7890). Enjoy smart rule routing for Claude, ChatGPT, and foreign docs."
           : "强制走 Clash 规则代理 (7890)。享受节点加速与智能分流，流畅访问海外文档与 AI 接口。"
    }
    var launchDirectBrowser: String { en ? "Launch Direct" : "一键直连启动" }
    var launchClashBrowser: String { en ? "Launch Proxy" : "一键代理启动" }
    func clashModeSwitchSuccess(_ mode: String) -> String {
        en ? "Switched to \(mode) mode successfully." : "已成功切换至 \(mode) 模式。"
    }
    var clashModeSwitchFailed: String { en ? "Failed to switch routing mode." : "切换路由模式失败。" }
    var clashConnectionsClosed: String { en ? "All active connections closed." : "已切断并重置所有活跃连接。" }
    var clashConfigCore: String { en ? "Configure Core" : "配置核心" }
    var clashConfigTitle: String { en ? "Proxy Core Settings" : "代理核心配置" }
    var clashConfigSubtitle: String {
        en ? "Configure external controller endpoint, authentication token, and mixed proxy port."
           : "设置外部控制器接口地址、密钥 Token 及混合代理端口。"
    }
    var clashModeAuto: String { en ? "Auto Detect" : "自动探测" }
    var clashModeManual: String { en ? "Manual Config" : "手动指定" }
    var clashAutoDetectHint: String {
        en ? "Automatically scans Mihomo Party, Clash Verge Rev, Clash Nyanpasu, ClashX.Meta, Sing-Box, Flclash, and Homebrew Mihomo."
           : "自动探测 Mihomo Party、Clash Verge Rev、Clash Nyanpasu、ClashX.Meta、Sing-Box、Flclash 及 Homebrew Mihomo。"
    }
    var clashEndpointLabel: String { en ? "Controller Endpoint" : "控制器接口 (Endpoint)" }
    var clashEndpointPlaceholder: String { en ? "http://127.0.0.1:9097 or unix:///tmp/..." : "http://127.0.0.1:9097 或 unix:///tmp/..." }
    var clashSecretLabel: String { en ? "Secret Token" : "密钥 Token" }
    var clashSecretPlaceholder: String { en ? "Leave empty if not set" : "未设置时留空" }
    var clashMixedPortLabel: String { en ? "Mixed Proxy Port" : "混合代理端口" }
    var clashClientNameLabel: String { en ? "Client Display Name" : "客户端显示名称" }
    var clashTestConnection: String { en ? "Test Connection" : "测试连接" }
    var clashTesting: String { en ? "Testing…" : "测试中…" }
    var clashSaveAndApply: String { en ? "Save & Apply" : "保存并生效" }
    var clashTestSuccess: String { en ? "Connection Successful" : "连接成功" }
    var clashTestFailed: String { en ? "Connection Failed" : "连接失败" }
    var clashTestFailedInvalidURL: String { en ? "Invalid endpoint address" : "无效的控制器接口地址" }
    var clashManualModeBadge: String { en ? "Manual" : "手动指定" }
    func clashNodesCount(_ count: Int) -> String {
        en ? "\(count) proxies loaded" : "已加载 \(count) 个节点"
    }
    var clashRefreshNodes: String { en ? "Refresh Proxies" : "刷新节点" }
    var noProxyNodesFound: String { en ? "No proxies detected" : "未发现可用节点" }
    var proxyExitNode: String { en ? "Exit Node" : "出口节点" }
    func regionDisplayName(_ region: ProxyNodeRegion) -> String {
        switch region {
        case .all: return en ? "All" : "全部"
        case .hongKong: return en ? "HK · Hong Kong" : "HK · 香港"
        case .japan: return en ? "JP · Japan" : "JP · 日本"
        case .singapore: return en ? "SG · Singapore" : "SG · 新加坡"
        case .unitedStates: return en ? "US · United States" : "US · 美国"
        case .taiwan: return en ? "TW · Taiwan" : "TW · 台湾"
        case .korea: return en ? "KR · Korea" : "KR · 韩国"
        case .europe: return en ? "EU · Europe" : "EU · 欧洲"
        case .other: return en ? "Other" : "其他"
        }
    }
    func regionShortName(_ region: ProxyNodeRegion) -> String {
        switch region {
        case .all: return en ? "All" : "全部"
        case .hongKong: return en ? "Hong Kong" : "香港"
        case .japan: return en ? "Japan" : "日本"
        case .singapore: return en ? "Singapore" : "新加坡"
        case .unitedStates: return en ? "United States" : "美国"
        case .taiwan: return en ? "Taiwan" : "台湾"
        case .korea: return en ? "Korea" : "韩国"
        case .europe: return en ? "Europe" : "欧洲"
        case .other: return en ? "Other" : "其他"
        }
    }
    var searchNodePlaceholder: String { en ? "Search nodes (e.g. hk, 01, iplc)…" : "搜索节点或地区 (例如 hk, 01, 专线)…" }
    var noMatchingNodes: String { en ? "No matching proxy nodes" : "未找到匹配的代理节点" }
    var recentNodesTitle: String { en ? "Recent Nodes" : "最近使用" }
    var allRegionsTitle: String { en ? "All Nodes" : "全部节点" }
    var sortByLatency: String { en ? "Sort by Latency" : "延迟排序" }
    var hideOfflineNodes: String { en ? "Hide Offline" : "隐藏不可用" }
    func proxyNodeSwitchedToast(_ node: String, _ port: Int) -> String {
        if port > 0 {
            return en ? "Switched to \(node) (Port :\(port))" : "已实时切换至 \(node) (端口 :\(port))"
        }
        return en ? "Switched to \(node)" : "已实时切换至 \(node)"
    }
    var customProxy: String { en ? "Custom Proxy…" : "自定义外部代理…" }
    var customProxyPrompt: String { en ? "Enter Proxy Server Address" : "输入自定义代理地址" }
    var customProxyHint: String {
        en ? "e.g. socks5://127.0.0.1:1080 or http://1.2.3.4:8080" : "例如 socks5://127.0.0.1:1080 或 http://1.2.3.4:8080"
    }
    var clashConfigPathLabel: String { en ? "Active Config File (config.yaml)" : "运行态配置文件 (config.yaml)" }
    var clashConfigPathPlaceholder: String { en ? "Path to config.yaml" : "配置文件绝对路径，留空则自动检测" }
    var terminalProxyCopied: String {
        en ? "Copied terminal proxy command to clipboard." : "已复制终端 export 代理命令到剪贴板。"
    }
    var terminalUnsetCopied: String {
        en ? "Copied terminal unset command to clipboard." : "已复制终端 unset 代理命令到剪贴板。"
    }
    var proxyStrategyLabel: String { en ? "Proxy Strategy" : "代理策略" }
    var proxyFollowSystem: String { en ? "Follow System" : "跟随系统 / Clash" }
    var proxyDirect: String { en ? "Direct (direct://)" : "纯净直连 (direct://)" }
    var proxyClash: String { en ? "Clash Mixed Proxy" : "Clash 规则代理 (127.0.0.1)" }
    var proxyCustom: String { en ? "Custom Proxy URL" : "自定义代理服务器" }
    var manage: String { en ? "Manage…" : "管理…" }
    var chromeRunning: String { en ? "Running" : "运行中" }
    var chromePresets: String { en ? "Saved" : "已保存" }
    func browserMain(_ app: String) -> String { en ? "\(app) (main)" : "\(app)（主）" }
    var newChromePreset: String { en ? "New Instance" : "新建实例" }
    var measureFolders: String { en ? "Measure Folders" : "计算文件夹大小" }
    var measuring: String { en ? "Measuring…" : "计算中…" }
    var notSaved: String { en ? "not saved" : "未保存" }
    var saveChromePreset: String { en ? "Save as preset (keeps its exact flags)" : "保存为预设（保留它的全部参数）" }
    var unsaveChromePreset: String { en ? "Remove from saved" : "取消收藏" }
    var launchCommand: String { en ? "Launch command" : "启动命令" }
    var copyLaunchCommand: String { en ? "Copy launch command" : "复制启动命令" }
    var copied: String { en ? "Copied" : "已复制" }
    var presetDiffers: String {
        en ? "Running with different flags than the saved preset." : "当前运行的参数与已保存的预设不同。"
    }
    var updatePreset: String { en ? "Update Preset" : "更新预设" }
    var savedStopped: String { en ? "saved · not running" : "已收藏 · 未运行" }
    var startChrome: String { en ? "Start" : "启动" }
    var quitChrome: String { en ? "Quit" : "退出" }
    var openDevToolsList: String { en ? "Open DevTools target list in browser" : "在浏览器中打开 DevTools 调试列表" }
    var profileFolder: String { en ? "Profile folder" : "配置文件夹" }
    var defaultProfile: String { en ? "default profile folder" : "默认配置文件夹" }
    var proxy: String { en ? "Proxy" : "代理" }
    var startURL: String { en ? "Start URL" : "启动网址" }
    var chromeAccounts: String { en ? "Profiles" : "账号/配置" }
    var folderSize: String { en ? "Folder size" : "文件夹大小" }
    var extraFlags: String { en ? "Extra flags" : "其他参数" }
    var presetName: String { en ? "Name" : "名称" }
    var debugPort: String { en ? "Debug port" : "调试端口" }
    var invalidPort: String { en ? "Port must be 1024–65535." : "端口必须在 1024–65535 之间。" }
    var flagsMustStartWithDash: String { en ? "Each extra flag must start with -" : "每个附加参数都必须以 - 开头" }
    var chromeEmpty: String { en ? "No browser instances" : "没有浏览器实例" }
    var chromeEmptyDesc: String {
        en ? "Running instances appear here automatically. Use “New Instance” to save a debug profile you start often."
           : "运行中的实例会自动出现在这里。用「新建实例」保存一个常用的调试配置。"
    }
    var chromeAlreadyRunning: String {
        en ? "This profile folder is already in use by a running browser." : "这个配置文件夹已被一个运行中的浏览器使用。"
    }
    func portInUse(_ port: UInt16) -> String {
        en ? "Port \(port) is already in use by another process." : "端口 \(port) 已被其他进程占用。"
    }
    var defaultProfileDebugWarning: String {
        en ? "Chromium browsers ignore --remote-debugging-port on the default profile; set a profile folder."
           : "Chromium 系浏览器在默认配置上会忽略 --remote-debugging-port，请设置一个配置文件夹。"
    }
    var chromeNotInstalled: String {
        en ? "No Chromium browser (Chrome, Edge, Brave, Chromium…) found in /Applications." : "在 /Applications 中找不到 Chromium 系浏览器（Chrome、Edge、Brave、Chromium…）。"
    }
    func chromeStartFailed(_ reason: String) -> String { en ? "Couldn't start the browser: \(reason)" : "无法启动浏览器：\(reason)" }
    func browserNotInstalled(_ app: String) -> String {
        en ? "\(app) not found in /Applications." : "在 /Applications 中找不到 \(app)。"
    }
    var browserTitle: String { en ? "Browser" : "浏览器" }
    var allBrowsers: String { en ? "All" : "全部" }
    var browsersSettings: String { en ? "Browsers" : "浏览器" }
    var browsersSettingsHint: String {
        en ? "Chromium-based browsers share the same flags. Hidden browsers aren't listed on the Browsers page; their saved presets are kept."
           : "Chromium 系浏览器使用相同的启动参数。隐藏的浏览器不会出现在「浏览器实例」页面，已保存的预设会保留。"
    }
    var showInList: String { en ? "Show" : "显示" }
    var defaultBrowserForNew: String { en ? "New instances use" : "新建实例使用" }
    func runningCount(_ n: Int) -> String { en ? "\(n) running" : "\(n) 个运行中" }
    func presetCount(_ n: Int) -> String { en ? "\(n) saved" : "\(n) 个已保存" }
    var revealProfiles: String { en ? "Show default profile folder in Finder" : "在 Finder 中显示默认配置文件夹" }
    var importProfileFolder: String { en ? "Add from Folder…" : "从文件夹导入…" }
    var browseFolder: String { en ? "Choose…" : "选择…" }
    var openProfilesDirectoryInFinder: String { en ? "Open Profiles in Finder" : "在 Finder 打开 Profile 目录" }
    var discoveredProfilesTitle: String { en ? "Discovered Local Profiles" : "发现未添加的本地 Profile" }
    func discoveredProfilesSubtitle(_ n: Int) -> String {
        en ? "\(n) existing browser profile folder(s) on disk" : "本机磁盘上检测到 \(n) 个尚未加入列表的配置文件夹"
    }
    var addProfileToList: String { en ? "Add" : "添加" }
    var removeFromListKeepData: String { en ? "Remove from List (Keep Data)" : "从列表移除（保留数据）" }
    var deleteProfileFolder: String { en ? "Delete Profile Folder (Trash)…" : "彻底删除配置文件夹（移到废纸篓）…" }
    func deleteProfileConfirmTitle(_ name: String) -> String {
        en ? "Move “\(name)” Profile Folder to Trash?" : "确定将「\(name)」配置文件夹移到废纸篓？"
    }
    var deleteProfileConfirmButton: String { en ? "Move to Trash & Remove" : "移到废纸篓并移除" }
    func deleteProfileConfirmMessage(_ path: String, size: String?) -> String {
        let sizeNote = size.map { en ? " (\($0))" : "（占用 \($0)）" } ?? ""
        return en
            ? "This moves the browser profile directory\(sizeNote) to Trash and removes it from Pharos:\n\(path)"
            : "将把浏览器配置目录\(sizeNote)移至系统废纸篓，并从 Pharos 列表中移除（可从废纸篓恢复）：\n\(path)"
    }
    func deleteProfileSuccess(_ name: String) -> String {
        en ? "Moved “\(name)” profile folder to Trash." : "已将「\(name)」配置文件夹移至废纸篓。"
    }
    var deleteProfileRejectedRunning: String {
        en ? "Quit this browser instance before deleting its profile folder." : "请先退出该浏览器实例，再删除其配置文件夹。"
    }
    var deleteProfileRejectedDefault: String {
        en ? "The browser's default system profile folder cannot be deleted from Pharos." : "系统默认配置文件夹受保护，不能从 Pharos 删除。"
    }
    var deleteProfileRejectedProtected: String {
        en ? "This directory is a protected system or home folder and cannot be deleted." : "该路径属于受保护的系统或个人主目录，禁止删除。"
    }
    var deleteProfileRejectedInvalid: String {
        en ? "Target is missing or not a standalone browser profile directory." : "目标不存在或不是独立的浏览器配置目录。"
    }
    func deleteProfileFailed(_ reason: String) -> String {
        en ? "Couldn't move profile folder to Trash: \(reason)" : "移至废纸篓失败：\(reason)"
    }
    var chromeLoadFailed: String { en ? "Saved browser presets couldn't be read and were reset." : "已保存的浏览器预设无法读取，已重置。" }
    var chromeSaveFailed: String { en ? "Couldn't save browser presets." : "浏览器预设保存失败。" }
    var chromeNotice: String {
        en ? "Works with Chrome, Chrome Beta / Canary, Chromium, Edge and Brave. Instances are identified by profile folder (one browser per folder). Start runs `open -na \"<browser>\" --args …`; Quit sends SIGTERM (the browser's normal shutdown, tabs restore next time), force quit only if it stays open. Pharos doesn't connect to the debug ports."
           : "支持 Chrome、Chrome Beta / Canary、Chromium、Edge 和 Brave。实例按配置文件夹区分（每个文件夹只能开一个浏览器）。启动即执行 `open -na \"<浏览器>\" --args …`；退出发送 SIGTERM（浏览器正常关闭，下次可恢复标签页），仍未退出才提供强制结束。Pharos 不会连接调试端口。"
    }

    // MARK: - Thermals & Battery

    var batteryAndThermalsTitle: String { en ? "Power & Thermals" : "电源与散热" }
    var batteryAndThermalsDesc: String {
        en ? "Hardware power management, Tahoe-style charge limits (80%), fan speeds and sensor temperatures"
           : "硬件电源管理、Tahoe 原生风格充电上限 (80%)、风扇转速与芯片温度"
    }

    // Thermal Diagnostics & Heat Culprits
    var thermalDiagnosticsTitle: String { en ? "Thermal Diagnostics & Heat Culprits" : "电脑发热诊断与发热元凶剖析" }
    var thermalDiagnosticsSubtitle: String {
        en ? "Pinpoints what is causing elevated temperatures, charging heat, and top background resource hogs."
           : "深度分析当前机身发热根因，精准定位大功率快充、代码编译与后台发热大户。"
    }
    var thermalCoolTitle: String { en ? "Optimal & Cool (< 60°C)" : "散热状况优良 · 清凉高效 (< 60°C)" }
    var thermalWarmTitle: String { en ? "Moderate Warmth (60°C–74°C)" : "微热运行温区 (60°C–74°C)" }
    var thermalHotTitle: String { en ? "High Heat Warning (75°C–87°C)" : "高热运转状态 (75°C–87°C)" }
    var thermalCriticalTitle: String { en ? "Critical Overheating & Throttling (≥ 88°C)" : "极热与温控降频警戒 (≥ 88°C)" }
    var thermalCoolDesc: String {
        en ? "All chip temperatures are well within optimal efficiency zones with no heavy heat-generating workloads."
           : "当前各芯片温度处于最佳能效温区，无异常发热进程，机身清凉静音运行。"
    }
    var thermalCulpritsTitle: String { en ? "Top Heat-Generating Culprits" : "发热元凶与高能耗进程" }
    var thermalReasonsTitle: String { en ? "Root Causes of Heat" : "发热诱因与机理分析" }
    var thermalSuggestionsTitle: String { en ? "Recommended Cooling Actions" : "对症散热治理建议" }
    var terminateCulpritProcess: String { en ? "Terminate" : "结束进程" }
    var terminateProcess: String { en ? "Terminate" : "结束进程" }
    var cpuDiagnosticsTitle: String { en ? "CPU & Memory Anomaly Diagnostics" : "CPU 与内存异常排查" }
    var cpuDiagnosticsDesc: String {
        en ? "Real-time detection of runaway CPU loads, memory-bloated processes, and orphaned background scripts."
           : "实时识别高 CPU 算力、单进程内存暴涨及脱离终端的孤儿脚本，支持一键或自动熔断。"
    }
    var cpuLoadNormal: String {
        en ? "CPU and per-process memory are nominal with no runaway tasks."
           : "CPU 与单进程内存均运行平稳，无异常高耗后台任务"
    }
    var cpuPrimaryHeatCulprit: String {
        en ? "Sustained high CPU usage; primary source of thermal rise."
           : "持续高负载运行，是当前芯片升温的主要原因"
    }
    var orphanProcess: String { en ? "Orphan" : "孤儿脚本" }
    func cpuCategoryTag(_ category: CPUCulpritCategory) -> String {
        switch category {
        case .runawayOrphan: return en ? "Orphan Script" : "孤儿脚本"
        case .highWorkload: return en ? "High Load" : "高负载"
        case .compiler: return en ? "Build Tool" : "编译构建"
        case .thermalInducement: return en ? "Heat Driver" : "加剧积热"
        case .memoryHog: return en ? "Memory Bloat" : "内存暴涨"
        case .combinedOverload: return en ? "CPU + Mem Overload" : "CPU + 内存双高"
        }
    }
    func cpuCulpritExplanation(_ category: CPUCulpritCategory) -> String {
        switch category {
        case .runawayOrphan:
            return en ? "Orphaned background script without listening ports, consuming sustained high CPU."
                      : "脱离终端且无网络监听的孤儿脚本，持续占用高额算力"
        case .highWorkload:
            return cpuPrimaryHeatCulprit
        case .compiler:
            return en ? "Parallel compilation task running across performance CPU cores."
                      : "多核并发编译构建进程，密集调用 CPU 性能核心释放峰值功耗"
        case .thermalInducement:
            return en ? "Machine is under high thermal load; this process contributes notably to heat accumulation."
                      : "机身处于高热状态，该进程高算力消耗加剧机身积热"
        case .memoryHog:
            return en ? "Single process physical memory footprint spiked abnormally, squeezing system RAM and Swap."
                      : "单进程物理内存占用异常暴涨，持续挤压系统内存与 Swap"
        case .combinedOverload:
            return en ? "Simultaneously saturating both CPU and physical memory; high risk of Swap exhaustion and thermal spike."
                      : "同时占用高 CPU 与巨额物理内存，极易引发芯片升温与系统 Swap 卡死"
        }
    }
    var terminating: String { en ? "Terminating…" : "正在结束…" }
    var workingDir: String { en ? "Working Dir" : "工作目录" }
    func cpuAbnormalProcessCount(_ count: Int) -> String {
        en ? "\(count) runaway CPU or memory processes detected"
           : "检测到 \(count) 个异常高耗 CPU 或内存进程"
    }

    // MARK: - Process Watchdog & Auto-Kill Guard
    var watchdogSettingsTitle: String { en ? "Runaway Process Guard & Auto-Kill" : "异常进程监控与自动熔断" }
    var watchdogMasterToggle: String { en ? "Auto-Kill Runaway Processes" : "自动结束失控高耗进程" }
    var watchdogMasterCaption: String {
        en ? "Automatically terminates non-protected processes exceeding sustained CPU or memory limits (SIGTERM → 3s → SIGKILL)"
           : "当非保护进程持续超出内存或 CPU 红线时自动结束（先 SIGTERM 宽限 3 秒，仍存活再 SIGKILL）"
    }
    var watchdogScopeTitle: String { en ? "Auto-Kill Target Scope" : "自动熔断作用范围" }
    var watchdogScopeScriptsOnly: String { en ? "Scripts & CLI Only (Safe)" : "仅无端口脚本 / CLI（推荐）" }
    var watchdogScopeUnprotected: String { en ? "All Non-Protected User Apps" : "所有非保护用户进程" }
    var watchdogScopeCaption: String {
        en ? "System processes, Pharos, IDEs, browsers, databases, and favorite listening servers are always protected."
           : "系统核心进程、Pharos 自身、IDE、浏览器、数据库及已收藏的监听服务始终受保护不会被误杀。"
    }
    var watchdogMemoryKillTitle: String { en ? "Memory Auto-Kill Limit" : "单进程内存熔断上限" }
    func watchdogMemoryKillCaption(_ gb: Int) -> String {
        en ? "Trigger auto-kill when footprint reaches ≥ \(gb) GB" : "单进程物理内存占用达 ≥ \(gb) GB 时计入熔断"
    }
    var watchdogCPUKillTitle: String { en ? "CPU Auto-Kill Limit" : "单进程 CPU 熔断上限" }
    func watchdogCPUKillCaption(_ pct: Int) -> String {
        en ? "Trigger auto-kill when CPU stays ≥ \(pct)%" : "单进程 CPU 占用持续达 ≥ \(pct)% 时计入熔断"
    }
    var watchdogSustainedTitle: String { en ? "Confirmation Polls" : "连续确认次数" }
    func watchdogSustainedCaption(_ ticks: Int) -> String {
        en ? "Require \(ticks) consecutive polls before auto-killing (avoids transient spikes)"
           : "需连续 \(ticks) 次扫描均超标才触发熔断，避免瞬间峰值误杀"
    }
    var watchdogProcessMemAlertTitle: String { en ? "Single-Process Memory Alerts" : "单进程内存阶梯告警" }
    func watchdogProcessMemAlertCaption(_ gb: Int) -> String {
        en ? "Notify with one-click Kill every +\(gb) GB step"
           : "单进程每增长 \(gb) GB 立即点名通知（附带快捷结束按钮）"
    }
    var watchdogProcessCPUAlertTitle: String { en ? "Sustained High CPU Alerts" : "单进程持续高 CPU 告警" }
    func watchdogProcessCPUAlertCaption(_ pct: Int) -> String {
        en ? "Notify only after running ≥ 2m & sustained 60s at ≥ \(pct)% (or ≥ 95% if hot/orphan; ignores compilers & grep)"
           : "仅当运行满 2 分钟且持续 60s 达 ≥ \(pct)%（或高热/孤儿 ≥ 95%）时提醒，自动静默编译器与 grep"
    }
    var watchdogResetDefaults: String { en ? "Restore Watchdog Defaults" : "恢复熔断默认规则" }
    var watchdogActionKillNow: String { en ? "Terminate Process" : "立即结束进程" }
    var watchdogGuardOnTag: String { en ? "Auto-Kill Active" : "自动熔断已开启" }
    var watchdogGuardOffTag: String { en ? "Alert Only" : "仅告警提示" }
    func watchdogGuardRuleSummary(_ config: WatchdogRuleConfig) -> String {
        if !config.autoKillEnabled {
            var alertParts: [String] = []
            if config.alertOnMemory { alertParts.append("≥ \(config.alertMemoryGB) GB") }
            if config.alertOnCPU { alertParts.append("≥ \(config.alertCPUPercent)% CPU (2m+)") }
            let joined = alertParts.isEmpty ? (en ? "Alerts off" : "告警已关闭") : alertParts.joined(separator: " / ")
            return en ? "Alert mode · \(joined)" : "当前为告警模式（\(joined)）"
        }
        var parts: [String] = []
        if config.autoKillOnMemory { parts.append("≥ \(config.memoryTriggerGB) GB") }
        if config.autoKillOnCPU { parts.append("≥ \(config.cpuTriggerPercent)% CPU") }
        let cond = parts.isEmpty ? "—" : parts.joined(separator: en ? " or " : " 或 ")
        let scopeName = config.scope == .scriptsOnly
            ? (en ? "Scripts" : "无端口脚本")
            : (en ? "User Processes" : "非保护进程")
        return en ? "\(scopeName) · \(cond) × \(config.sustainedTicksRequired)"
                  : "\(scopeName) · \(cond) 连续 \(config.sustainedTicksRequired) 次"
    }
    var watchdogConfigureRules: String { en ? "Configure Rules…" : "规则设置…" }
    var watchdogRecentAutoKills: String { en ? "Recent Auto-Kills" : "最近自动熔断记录" }
    var watchdogClearAuditLog: String { en ? "Clear Log" : "清空记录" }
    func watchdogOverloadTitle(name: String, pid: Int32) -> String {
        en ? "Runaway Process: \(name) (PID \(pid))" : "单进程失控告警：\(name) (PID \(pid))"
    }
    func watchdogOverloadBody(reason: WatchdogTriggerReason, memory: String, cpuPercent: Int, command: String) -> String {
        let shortCmd = command.count > 72 ? String(command.prefix(72)) + "…" : command
        switch reason {
        case .memory:
            return en ? "Footprint hit \(memory) (\(cpuPercent)% CPU). Cmd: \(shortCmd)"
                      : "物理内存占用已达 \(memory)（CPU \(cpuPercent)%）。命令：\(shortCmd)"
        case .cpu:
            return en ? "Sustained \(cpuPercent)% CPU (\(memory) RAM). Cmd: \(shortCmd)"
                      : "持续占用 \(cpuPercent)% CPU（内存 \(memory)）。命令：\(shortCmd)"
        case .both:
            return en ? "Footprint \(memory) & \(cpuPercent)% CPU. Cmd: \(shortCmd)"
                      : "同时飙升至 \(memory) 内存与 \(cpuPercent)% CPU。命令：\(shortCmd)"
        }
    }
    func watchdogAutoKillTitle(name: String, pid: Int32) -> String {
        en ? "Auto-Killed Runaway Process: \(name) (PID \(pid))" : "已自动熔断失控进程：\(name) (PID \(pid))"
    }
    func watchdogAutoKillBody(reason: WatchdogTriggerReason, memory: String, cpuPercent: Int, forceKilled: Bool) -> String {
        let method = forceKilled ? (en ? "SIGKILL after grace period" : "宽限超时后强制 SIGKILL") : "SIGTERM"
        let detail = en ? "\(memory) RAM · \(cpuPercent)% CPU (\(method))" : "峰值内存 \(memory) · CPU \(cpuPercent)%（\(method)）"
        switch reason {
        case .memory: return en ? "Memory limit breached · \(detail)" : "触发内存熔断上限 · \(detail)"
        case .cpu: return en ? "CPU limit breached · \(detail)" : "触发 CPU 熔断上限 · \(detail)"
        case .both: return en ? "CPU & memory limits breached · \(detail)" : "触发 CPU 与内存双熔断 · \(detail)"
        }
    }
    var rampUpFansAction: String { en ? "Ramp Up Fans" : "一键提速风扇" }
    var openEnergyModeAction: String { en ? "Energy Settings…" : "能耗模式设置…" }
    var thermalTitle: String { en ? "Fans & Temperature" : "风扇与温度" }
    var fansTitle: String { en ? "Fans" : "风扇" }
    var temperaturesTitle: String { en ? "Temperatures" : "温度" }
    func fanName(_ i: Int, of count: Int) -> String {
        if count == 1 { return en ? "Primary Fan" : "主风扇" }
        if count == 2 { return en ? (i == 0 ? "Left fan" : "Right fan") : (i == 0 ? "左风扇" : "右风扇") }
        return en ? "Fan \(i + 1)" : "风扇 \(i + 1)"
    }
    var fanStopped: String { en ? "stopped" : "停转" }
    func fanRange(_ min: Int, _ max: Int) -> String { en ? "\(min)–\(max) rpm" : "\(min)–\(max) 转/分" }
    func fanMode(_ m: FanReading.Mode) -> String {
        switch m {
        case .system: return en ? "macOS" : "系统控制"
        case .auto: return en ? "Auto" : "自动"
        case .manual: return en ? "Manual" : "手动"
        case .unknown: return en ? "Unknown" : "未知"
        }
    }
    var fanViewModeGauge: String { en ? "Speedometer" : "汽车仪表盘" }
    var fanViewModeBars: String { en ? "Classic Bars" : "经典条形" }
    var fanDutyCycle: String { en ? "Duty Cycle" : "负载率" }
    var fanTargetSpeed: String { en ? "Target" : "目标" }
    var fanSpeedDifferential: String { en ? "Speed Delta" : "转速差" }
    var fanBalanced: String { en ? "Balanced" : "对称均衡" }
    var fanRedline: String { en ? "Redline Zone" : "高转速赤线区" }
    var fanRPMUnit: String { en ? "RPM x 1000" : "转速 x 1000" }
    var fanNoFansInstalled: String { en ? "Fanless Mac (No physical fans)" : "无物理风扇设计 (静音被动散热)" }
    var motionPerformanceMode: String { en ? "Motion & Energy Mode" : "动效与能耗模式" }
    var motionModeSmooth: String { en ? "Smooth Motion" : "流畅动画" }
    var motionModeBalanced: String { en ? "Balanced Energy" : "均衡能耗" }
    var gauge3DAcceleration: String { en ? "3D Gauge Hardware Acceleration" : "仪表盘 3D 渲染与动效加速" }
    var gauge3DAccelerationNotice: String {
        en
            ? "Smooth motion mode: enables 60 FPS mechanical inertia, dynamic Gaussian motion blur, and 3D rendering acceleration for fluid visuals."
            : "流畅动画模式：启用 60 FPS 物理阻尼惯性、动态高斯模糊与 3D 渲染加速，呈现最流畅细腻的动效体验。"
    }
    var gaugeReducedMotionNotice: String {
        en
            ? "Balanced energy mode: disables dynamic Gaussian blur and 3D trailing ghosts for ultra-low GPU overhead and optimal battery life."
            : "均衡能耗模式：关闭动态高斯模糊与 3D 残影拖尾，采用轻量级 2D 动效，以极低 GPU 能耗兼顾流畅与续航。"
    }
    var gaugeReduceMotionAction: String { en ? "Switch to Balanced" : "切换为均衡能耗" }
    var gaugeEnable3DAction: String { en ? "Switch to Smooth" : "切换为流畅动画" }
    var gaugeMotionNoticeBanner: String {
        en
            ? "Smooth 3D gauge motion uses GPU performance cores and increases energy consumption"
            : "已开启流畅动效加速 · 调用 GPU 核心增加能耗"
    }
    var systemReduceMotionNotice: String {
        en
            ? "System “Reduce Motion” enabled: locked to balanced mode with 3D acceleration and motion blurs disabled"
            : "系统「减弱动态效果」已开启 · 已锁定为均衡能耗模式（自动关闭 3D 与动态模糊）"
    }
    var popoverGaussianBlur: String { en ? "Menu Bar Gaussian Blur Animation" : "菜单栏高斯动画" }
    var popoverGaussianBlurHint: String {
        en
            ? "Enables smooth Gaussian blur resolves, tab crossfades, and gentle refresh dissolves in the menu bar popover; disable for instant crisp 2D rendering."
            : "在菜单栏下拉框中启用窗口展开高斯动效、标签页切换模糊混合与数据刷新柔和过渡；关闭后采用即时静态渲染。"
    }
    func sensorGroup(_ g: SensorGroup) -> String {
        switch g {
        case .cpu: return "CPU"
        case .gpu: return "GPU"
        case .memory: return en ? "Memory" : "内存"
        case .ssd: return "SSD"
        case .battery: return en ? "Battery" : "电池"
        case .power: return en ? "Power" : "供电"
        case .ambient: return en ? "Inside case" : "机身内部"
        }
    }
    var thermalStateTitle: String { en ? "Thermal state" : "散热状态" }
    var peakCoreTemp: String { en ? "PEAK CORE" : "峰值核心" }
    func thermalStateName(_ s: ProcessInfo.ThermalState) -> String {
        switch s {
        case .nominal: return en ? "Normal" : "正常"
        case .fair: return en ? "Warm" : "略高"
        case .serious: return en ? "Hot — throttling" : "较高（降频中）"
        case .critical: return en ? "Critical" : "严重"
        @unknown default: return "—"
        }
    }
    var thermalUnavailable: String {
        en ? "Fan and temperature sensors couldn't be read on this Mac." : "这台 Mac 上无法读取风扇和温度传感器。"
    }
    var thermalReadNotice: String {
        en ? "Read directly from the System Management Controller (no permission needed). Sensor names aren't public Apple API, so groups show the hottest sensor of each kind; numbers may differ slightly from other tools."
           : "直接从系统管理控制器（SMC）读取，无需权限。传感器名称不是 Apple 公开接口，所以每组显示同类中最热的传感器；数值可能与其他工具略有差异。"
    }
    var openEnergySettings: String { en ? "Energy Mode Settings…" : "能耗模式设置…" }

    // System Power & Energy (8th tile in Temperatures grid + detail popover)
    var systemPowerTileTitle: String { en ? "System Power" : "整机功耗" }
    var systemPowerCurrentTitle: String { en ? "System Draw" : "整机实时功耗" }
    var batteryConsumptionTitle: String { en ? "Battery Impact" : "电池实际消耗" }
    var equivalentConsumptionTitle: String { en ? "Equivalent Drain" : "对应耗电速率" }
    var systemPowerTapHint: String {
        en ? "Click for full power & battery drain breakdown" : "点击查看详细功率流向与对应耗电换算"
    }
    func systemPowerSourceName(_ kind: SystemPowerSummary.SourceKind) -> String {
        switch kind {
        case .smc: return en ? "SMC Total Rail" : "SMC 整机总功耗"
        case .telemetry: return en ? "PMU Telemetry" : "PMU 功耗遥测"
        case .batteryDischarge: return en ? "Battery Telemetry" : "电池放电测算"
        }
    }
    func systemPowerLoadLevel(_ level: SystemPowerSummary.LoadLevel) -> String {
        switch level {
        case .low: return en ? "Light Load" : "轻载节能"
        case .moderate: return en ? "Moderate" : "日常负载"
        case .high: return en ? "Heavy Load" : "高负荷"
        case .peak: return en ? "Peak Draw" : "满载高耗"
        }
    }
    func powerFlowBadge(_ flow: BatteryPowerFlow, hasBattery: Bool) -> String {
        guard hasBattery else { return en ? "AC Mains" : "桌面交流" }
        switch flow {
        case .passthrough: return en ? "Passthrough" : "直通供电"
        case .charging: return en ? "Charging" : "充电中"
        case .supplementing: return en ? "Battery Assist" : "补充放电"
        case .onBattery: return en ? "On Battery" : "电池供电"
        }
    }
    func tempTileStatus(_ celsius: Double) -> String {
        if celsius >= 95 { return en ? "Critical" : "过热告警" }
        if celsius >= 85 { return en ? "High temp" : "温度偏高" }
        if celsius >= 70 { return en ? "Warm" : "温和偏热" }
        return en ? "Normal" : "温度正常"
    }
    var sensorTapHint: String {
        en ? "Click for hardware specs and live telemetry" : "点击查看对应硬件配置与实时参数"
    }
    var loadingHardwareSpecs: String {
        en ? "Loading hardware details…" : "正在读取硬件配置…"
    }
    var sensorHardwareChip: String { en ? "Processor" : "处理器型号" }
    var sensorCpuCores: String { en ? "Core Configuration" : "核心规格" }
    var sensorArchitecture: String { en ? "Platform & SMC" : "平台与控制器" }
    var sensorGpuModel: String { en ? "Graphics" : "显卡型号" }
    var sensorGpuTelemetry: String { en ? "Live GPU Telemetry" : "显卡实时遥测" }
    var sensorGpuSourceSMC: String {
        en ? "Temperature read via AppleSMC / VirtualSMC" : "温度来自 AppleSMC / VirtualSMC"
    }
    var sensorGpuSourceIOAccelerator: String {
        en ? "Temperature read via IOKit IOAccelerator (PerformanceStatistics)" : "温度来自 IOKit IOAccelerator（PerformanceStatistics）"
    }
    var sensorMemoryCapacity: String { en ? "Memory Spec" : "内存规格" }
    var sensorMemoryUsage: String { en ? "Live Allocation" : "当前占用" }
    var sensorStorageDrive: String { en ? "Storage Drive" : "主存储设备" }
    var sensorStorageSmart: String { en ? "NVMe SMART Health" : "硬盘健康度 (SMART)" }
    var sensorBatteryStatus: String { en ? "Battery Health" : "电池健康与循环" }
    var sensorPowerRail: String { en ? "Power Delivery" : "供电与功率" }
    var sensorMachinePlatform: String { en ? "Device & System" : "机型与系统" }
    var sensorFansSummary: String { en ? "Cooling Fans" : "散热风扇" }
    func sensorCoreSummary(total: Int, performance: Int?, efficiency: Int?, logical: Int) -> String {
        if let p = performance, let e = efficiency, p + e > 0 {
            return en ? "\(total) cores (\(p)P + \(e)E)" : "\(total) 核（\(p) 性能核 + \(e) 能效核）"
        }
        if logical > total {
            return en ? "\(total) cores / \(logical) threads" : "\(total) 核 \(logical) 线程"
        }
        return en ? "\(total) cores" : "\(total) 核"
    }
    func sensorPlatformLabel(arch: String, smc: ThermalHardwareProfile.SMCEnvironment) -> String {
        let archText = arch == "arm64" ? "Apple Silicon (arm64)" : (arch == "x86_64" ? "Intel / x86_64" : arch)
        switch smc {
        case .appleSMC: return "\(archText) · AppleSMC"
        case .virtualSMC: return en ? "\(archText) · Hackintosh (VirtualSMC)" : "\(archText) · 黑苹果 (VirtualSMC)"
        case .fakeSMC: return en ? "\(archText) · Hackintosh (FakeSMC)" : "\(archText) · 黑苹果 (FakeSMC)"
        case .unavailable: return archText
        }
    }
    func sensorGpuCores(_ count: Int) -> String {
        en ? "\(count)-core GPU" : "\(count) 核 GPU"
    }
    func sensorGpuClockNote(coreMHz: Int?, memMHz: Int?, utilPct: Int?) -> String {
        var parts: [String] = []
        if let utilPct { parts.append(en ? "Load \(utilPct)%" : "负载 \(utilPct)%") }
        if let coreMHz { parts.append(en ? "Core \(coreMHz) MHz" : "核心 \(coreMHz) MHz") }
        if let memMHz { parts.append(en ? "VRAM \(memMHz) MHz" : "显存 \(memMHz) MHz") }
        return parts.joined(separator: " · ")
    }
    func sensorMemoryUsageLine(used: String, available: String, swap: String) -> String {
        en ? "Used \(used) · Avail \(available) · Swap \(swap)" : "已用 \(used) · 可用 \(available) · 交换 \(swap)"
    }
    func sensorSmartDetail(healthPct: Int, hours: UInt64, read: String, written: String) -> String {
        en ? "Health \(healthPct)% · \(hours)h on · R \(read) / W \(written)"
           : "寿命 \(healthPct)% · 通电 \(hours)h · 读 \(read) / 写 \(written)"
    }
    func sensorFanSummaryText(_ fans: [FanReading]) -> String {
        guard !fans.isEmpty else { return fanNoFansInstalled }
        return fans.map { "#\($0.index): \($0.actualRPM) rpm" }.joined(separator: " · ")
    }
    func sensorPopoverCaption(_ group: SensorGroup, temp: String) -> String {
        en ? "\(sensorGroup(group)) hottest sensor: \(temp)" : "\(sensorGroup(group)) 同类最高传感器当前温度：\(temp)"
    }
    func sensorBatteryCycles(_ cycles: Int, maxMah: Int, designMah: Int) -> String {
        en ? "\(cycles) cycles · \(maxMah) / \(designMah) mAh"
           : "\(cycles) 次循环 · \(maxMah) / \(designMah) mAh"
    }

    func systemPowerTileCompactDrain(_ summary: SystemPowerSummary, watts: Double) -> String {
        let equiv = summary.equivalentDrainPercentPerHour.map { String(format: "%.1f", $0) }
        let batRate = summary.actualBatteryRatePercentPerHour.map { String(format: "%.1f", $0) }
        guard summary.hasBattery else {
            let mwh = Int((watts * 1000.0 / 60.0).rounded())
            return en ? "~\(mwh) mWh/min" : "约 \(mwh) mWh/分"
        }
        switch summary.powerFlow {
        case .passthrough:
            if let equiv {
                return en ? "0W · ~\(equiv)%/h" : "直通 · ≈\(equiv)%/时"
            }
            return en ? "Passthrough · 0W" : "直通 · 未耗电"
        case .charging:
            let batW = String(format: "%.0f", summary.actualBatteryWatts)
            if let equiv {
                return en ? "+\(batW)W · ~\(equiv)%/h" : "充+\(batW)W · ≈\(equiv)%/时"
            }
            return en ? "Charging +\(batW)W" : "充电 +\(batW)W"
        case .supplementing:
            if let batRate {
                return en ? "Assist -\(batRate)%/h" : "补电 -\(batRate)%/时"
            }
            return en ? "Draining battery" : "电池补充掉电"
        case .onBattery:
            if let equiv, let mins = summary.estimatedRuntimeMinutes {
                let h = mins / 60
                let m = mins % 60
                let shortTime = h > 0 ? "\(h)h\(m)m" : "\(m)m"
                return en ? "\(equiv)%/h · \(shortTime)" : "耗\(equiv)%/时 · \(shortTime)"
            }
            if let equiv {
                return en ? "Drain \(equiv)%/h" : "耗电 \(equiv)%/时"
            }
            return en ? "Discharging" : "电池放电中"
        }
    }
    func systemPowerPerMinute(_ mwh: Int) -> String {
        en ? "~\(mwh) mWh / min" : "约 \(mwh) mWh/分钟"
    }
    var batteryZeroDrainValue: String { "0.0 W" }
    var batteryPassthroughDetail: String {
        en ? "Adapter carries load · 0% battery drain" : "适配器直通承载 · 未消耗电池电量"
    }
    func batteryChargingRateValue(_ watts: String) -> String { "+\(watts) W" }
    func batteryDischargingRateValue(_ watts: String) -> String { "-\(watts) W" }
    func batteryChargingDetail(_ ratePctPerHour: String, adapterInput: String?) -> String {
        if let adapterInput {
            return en ? "+\(ratePctPerHour)%/h · Adapter \(adapterInput) W"
                      : "回充 +\(ratePctPerHour)%/时 · 输入 \(adapterInput) W"
        }
        return en ? "Charging at +\(ratePctPerHour)%/h" : "正在回充 +\(ratePctPerHour)%/时"
    }
    func batteryDischargingDetail(_ pct: Int, remWh: String, fullWh: String) -> String {
        en ? "\(pct)% left · \(remWh) / \(fullWh) Wh"
           : "余 \(pct)% · \(remWh) / \(fullWh) Wh"
    }
    func batterySupplementDetail(_ ratePctPerHour: String) -> String {
        en ? "Exceeds adapter · draining \(ratePctPerHour)%/h"
           : "超出适配器上限 · 掉电 \(ratePctPerHour)%/时"
    }
    func equivalentRateValue(_ pctPerHour: String) -> String {
        en ? "~\(pctPerHour)%/h" : "≈ \(pctPerHour)%/时"
    }
    func equivalentUnpluggedDetail(_ remWh: String, runtime: String) -> String {
        en ? "If unplugged: ~\(runtime) (\(remWh) Wh)"
           : "若拔电约可用 \(runtime)（余 \(remWh) Wh）"
    }
    func onBatteryRuntimeDetail(_ remWh: String, runtime: String) -> String {
        en ? "Est. \(runtime) left (\(remWh) Wh)"
           : "按此功耗约剩 \(runtime)（余 \(remWh) Wh）"
    }
    func batteryCapacityDetail(_ pct: Int, remWh: String, fullWh: String) -> String {
        en ? "Battery \(pct)% · \(remWh) / \(fullWh) Wh"
           : "电池 \(pct)% · \(remWh) / \(fullWh) Wh"
    }
    func energyEquivalenceCaption(_ wh: String, adapterWatts: Int?, adapterInput: String?) -> String {
        var parts: [String] = [
            en ? "1 hour at this draw = \(wh) Wh" : "按此功耗运行 1 小时消耗约 \(wh) Wh 电能"
        ]
        if let adapterInput {
            parts.append(en ? "Adapter In \(adapterInput) W" : "适配器输入 \(adapterInput) W")
        } else if let adapterWatts, adapterWatts > 0 {
            parts.append(en ? "\(adapterWatts)W adapter" : "\(adapterWatts)W 适配器")
        }
        return parts.joined(separator: " · ")
    }
    var desktopEnergyRateDetail: String {
        en ? "Measured whole-Mac board draw" : "由苹果 SMC 实时测得的整机总耗能"
    }
    func formatHoursMinutes(_ minutes: Int) -> String {
        let h = minutes / 60
        let m = minutes % 60
        if h > 0 {
            return en ? "\(h)h \(m)m" : "\(h)小时\(m)分"
        }
        return en ? "\(m)m" : "\(m)分钟"
    }

    // Fan control
    var fanControlTitle: String { en ? "Fan control" : "风扇控制" }
    var fanControlIntro: String {
        en ? "Keep fans faster than macOS would when your Mac runs hot. Needs a small helper that runs as root (installed once with your administrator password). Not supported by Apple — use at your own risk."
           : "在 Mac 发热时让风扇比系统默认转得更快。需要安装一个以 root 运行的小助手（输入一次管理员密码）。这不是 Apple 支持的功能，风险自负。"
    }
    var fanInstall: String { en ? "Install Fan Control…" : "安装风扇控制…" }
    var fanUninstall: String { en ? "Uninstall" : "卸载" }
    var fanInstallPrompt: String { en ? "Pharos wants to install its fan control helper." : "Pharos 要安装风扇控制助手。" }
    var fanUninstallPrompt: String { en ? "Pharos wants to remove its fan control helper." : "Pharos 要卸载风扇控制助手。" }
    func fanInstallFailed(_ reason: String) -> String { en ? "Fan helper install failed: \(reason)" : "风扇助手安装失败：\(reason)" }
    var fanHelperMissing: String {
        en ? "The fan helper isn't in this build. Reinstall Pharos with `make install`." : "当前版本缺少风扇助手，请用 `make install` 重新安装 Pharos。"
    }
    var fanConnecting: String {
        en ? "Connecting to fan helper…" : "正在连接风扇助手…"
    }
    var fanNotResponding: String {
        en ? "Fan helper installed but not responding. Try uninstalling and installing again." : "风扇助手已安装但没有响应，请卸载后重新安装。"
    }
    var fanConnectionLost: String {
        en ? "Lost connection to fan helper. Check whether the background service exited, or reinstall if needed."
           : "与风扇助手持续失联，请检查后台服务是否已退出；如有需要可卸载后重新安装。"
    }
    var fanCommandFailed: String { en ? "The fan helper didn't respond." : "风扇助手没有响应。" }
    var fanRetryConnection: String { en ? "Retry" : "重试连接" }
    var fanTakeoverRejected: String {
        en ? "Could not take over fan control; confirmed restored to macOS system control."
           : "未能接管风扇，已确认恢复系统控制。"
    }
    var fanTakingOverStatus: String {
        en ? "Helper online · Taking over fans (click macOS anytime to cancel)"
           : "助手在线 · 正在接管风扇控制（可随时点回系统控制）"
    }
    var fanRestoringSystemStatus: String {
        en ? "Helper online · Restoring macOS control…"
           : "助手在线 · 正在恢复系统控制…"
    }
    func fanConfirmedStatus(_ mode: String) -> String {
        en ? "Hardware confirmed · \(mode)" : "硬件已确认 · \(mode)"
    }
    var fanModeSystem: String { en ? "macOS" : "系统控制" }
    var fanModeCurve: String { en ? "Smart Curve" : "智能曲线" }
    var fanModeFixed: String { en ? "Fixed speed" : "固定转速" }
    var fanModeMax: String { en ? "Max" : "满速" }
    var fanCurveIntro: String {
        en ? "Smoothly adapts fan speed to chip temperatures with inertial damping (slowly accelerates, gently glides down) to prevent abrupt noise surges."
           : "随芯片温度平滑自适应升降速，内置物理惯性阻尼（平缓加速、柔和降速），消除突兀噪音并兼顾散热。"
    }
    var fanFixedIntro: String {
        en ? "Strictly locks fan speed to the selected RPM without automatic curve acceleration."
           : "严格保持选定转速，不因温度波动自动加速。"
    }
    var fanApply: String { en ? "Apply" : "应用" }
    var fanOverheat: String {
        en ? "Above 95 °C — all fans forced to max until it cools below 88 °C."
           : "温度超过 95°C——所有风扇强制满速，降到 88°C 以下才恢复。"
    }
    var fanUnsupported: String {
        en ? "This Mac's firmware refused manual fan control. Fans stay with macOS."
           : "这台 Mac 的固件拒绝了手动风扇控制，风扇仍由系统控制。"
    }
    var fanHeld: String { en ? "Fans held by Pharos" : "风扇由 Pharos 控制中" }
    var fanSafety: String {
        en ? "Safety: fans go back to macOS when Pharos quits, crashes or stops responding for 15 s, and after sleep settings are re-applied. In smart curve mode, temperatures at 95 °C trigger max cooling. Fixed speed strictly holds your chosen RPM."
           : "安全措施：Pharos 退出、崩溃或 15 秒无响应时，风扇自动交还系统；睡眠唤醒后重新应用。在智能曲线模式下达 95°C 触发满速保护；固定转速模式严格锁定所选转速。"
    }
    var fanHelperNeedsUpdateNotice: String {
        en ? "A new helper update is available (syncs custom 65–110°C thermal guard bounds and latest hardware fixes)."
           : "核心硬件控制驱动有新版本（支持 65–110°C 自定义盒盖温控范围与最新散热适配），请点击更新。"
    }
    var fanUpdateHelper: String { en ? "Update Helper…" : "更新核心驱动…" }
    var fanHelperNeedsUpdateError: String {
        en ? "The currently installed fan helper version is outdated. Please click 'Update Helper…' above."
           : "当前安装的核心驱动版本较低，不支持此指令。请点击上方「更新核心驱动…」。"
    }

    // MARK: - Clamshell Keep Awake
    var clamshellTitle: String { en ? "Lid-Closed Keep Awake" : "盒盖保持运行" }
    var clamshellPopoverToggle: String { en ? "Keep Awake on Lid Close" : "盒盖保持运行" }
    var clamshellActiveBadge: String { en ? "Active" : "运行中" }
    var clamshellInactiveBadge: String { en ? "Off" : "已关闭" }
    var clamshellIntro: String {
        en ? "Keep background tasks and AI agents running when the lid is closed."
           : "合盖时阻止系统休眠，保持后台任务与 Agent 持续工作。"
    }
    var clamshellProactiveFanTitle: String { en ? "Proactive Fan Cooling" : "盒盖主动散热" }
    var clamshellProactiveFanDesc: String {
        en ? "Ramps fans early from 42 °C to max at 80 °C"
           : "42°C 起提前介入散热，80°C 达满速"
    }
    var clamshellThermalAbortLabel: String { en ? "Thermal Cutoff" : "高温自动休眠" }
    func clamshellThermalAbortDesc(_ celsius: Int) -> String {
        en ? "Auto-sleep at ≥ \(celsius) °C"
           : "芯片达 \(celsius)°C 时自动恢复并休眠"
    }
    var clamshellBatteryFloorLabel: String { en ? "Battery Cutoff" : "低电量保护" }
    func clamshellBatteryFloorDesc(_ pct: Int) -> String {
        en ? "Auto-sleep at ≤ \(pct)% unplugged"
           : "离电降至 \(pct)% 时自动休眠"
    }
    var clamshellNeedsHelperHint: String {
        en ? "Setup" : "启用驱动"
    }
    var clamshellAbortBannerTitle: String {
        en ? "Auto-Sleep Triggered" : "已自动触发安全休眠"
    }
    func clamshellAbortThermalMsg(_ celsius: Int) -> String {
        en ? "Chip temperature reached \(celsius)°C. Sleep was restored automatically."
           : "芯片温度达到 \(celsius)°C，已自动解除防休眠并休眠。"
    }
    func clamshellAbortBatteryMsg(_ pct: Int) -> String {
        en ? "Unplugged battery dropped to \(pct)%. Sleep was restored automatically."
           : "离电电量降至 \(pct)%，已自动进入安全休眠。"
    }
    var clamshellAbortHeartbeatMsg: String {
        en ? "Pharos exited; normal lid-close sleep restored."
           : "Pharos 已退出，已自动恢复系统盒盖休眠。"
    }
    var clamshellRangeSettingsTitle: String {
        en ? "Lid-Closed Guard Ranges" : "盒盖守护范围"
    }
    var clamshellThermalRangeLabel: String {
        en ? "Thermal Cutoff Range" : "高温自动休眠范围"
    }
    var clamshellThermalRangeHint: String {
        en ? "Selectable min/max bounds for thermal guard (65°C–110°C), auto-saved"
           : "自定义高温休眠可选范围（硬件安全区间 65°C–110°C，修改即自动保存）"
    }
    var clamshellBatteryRangeLabel: String {
        en ? "Battery Cutoff Range" : "低电量保护范围"
    }
    var clamshellBatteryRangeHint: String {
        en ? "Selectable min/max bounds for battery guard (5%–60%), auto-saved"
           : "自定义低电量休眠可选范围（安全区间 5%–60%，修改即自动保存）"
    }
    var clamshellRangeReset: String {
        en ? "Restore Defaults" : "恢复默认"
    }

    // MARK: - Customize popover

    var customizePopover: String { en ? "Customize Popover…" : "自定义下拉框…" }
    var customizeTitle: String { en ? "Customize" : "自定义" }
    var livePreview: String { en ? "Live Preview" : "实时预览" }
    var customizeIntro: String {
        en ? "Arrange the menu bar popover like widgets: drag blocks between the two tabs to reorder them, drag one out to the library to hide it, or drag one in from the library. The preview on the left is the real popover with live data."
           : "像编辑小组件一样排列菜单栏下拉框：在两个页签之间拖动块来调整顺序，拖到右侧组件库即可隐藏，从组件库拖进来即可添加。左边的预览就是实际的下拉框，显示实时数据。"
    }
    var componentLibrary: String { en ? "Library" : "组件库" }
    var libraryEmpty: String { en ? "Every block is in use." : "所有组件都已使用。" }
    var dropHere: String { en ? "Drop a block here" : "把组件拖到这里" }
    var dropToRemove: String { en ? "Drop here to remove" : "拖到这里移除" }
    var resetLayout: String { en ? "Reset to Default" : "恢复默认" }
    var moveUp: String { en ? "Move up" : "上移" }
    var moveDown: String { en ? "Move down" : "下移" }
    var removeBlock: String { en ? "Remove" : "移除" }
    func addTo(_ tab: String) -> String { en ? "Add to \(tab)" : "添加到「\(tab)」" }
    var popoverEmpty: String {
        en ? "No blocks. Add some in Main window → Customize." : "没有组件，可在主窗口 →「自定义」中添加。"
    }
    var favoritesEmptyShort: String { en ? "No favorite projects yet." : "还没有常用项目。" }
    var projectRowsTitle: String { en ? "Running projects shown" : "运行中的项目显示个数" }
    func projectRowsRange(_ lo: Int, _ hi: Int, running: Int) -> String {
        en ? "\(running) running · range \(lo)–\(hi)" : "当前运行 \(running) 个 · 可设 \(lo)–\(hi)"
    }
    func rowsAll(_ n: Int) -> String { en ? "All (\(n))" : "全部（\(n)）" }
    var projectsUnit: String { en ? "projects" : "个" }
    func popoverTabName(_ t: PopoverTab) -> String {
        switch t {
        case .overview: return overview
        case .projects: return projects
        }
    }
    func blockName(_ b: PopoverBlock) -> String {
        switch b {
        case .memory: return systemMemory
        case .disk: return diskUsage
        case .thermals: return thermalTitle
        case .devProjects: return devProjects
        case .topApps: return topApps
        case .projects: return en ? "Running projects" : "运行中的项目"
        case .browsers: return chromeTitle
        case .favorites: return favorites
        case .battery: return batteryTitle
        }
    }
    func blockDescription(_ b: PopoverBlock) -> String {
        switch b {
        case .memory: return en ? "Used / available, pressure, 1-hour trend" : "已用 / 可用、内存压力、1 小时趋势"
        case .disk: return en ? "Every volume incl. external drives" : "所有卷，含外接硬盘"
        case .thermals: return en ? "Fan speeds, CPU / GPU temperature" : "风扇转速、CPU / GPU 温度"
        case .devProjects: return en ? "Dev memory trend and top projects" : "开发项目内存趋势与排行"
        case .topApps: return en ? "Apps using the most memory" : "内存占用最多的应用"
        case .projects: return en ? "Ports, memory, stop" : "端口、内存、结束"
        case .browsers: return en ? "Start / quit browser instances" : "启动 / 退出浏览器实例"
        case .favorites: return en ? "Saved projects, open in Terminal" : "常用项目，一键在终端启动"
        case .battery: return en ? "Charge limits (80%), power plug status, health" : "充电上限控制 (80%)、小插头状态、电池健康"
        }
    }

    // MARK: - Disk usage

    var diskUsage: String { en ? "Disk Usage" : "磁盘用量" }
    var diskUsed: String { en ? "Used" : "已用" }
    var diskAvailable: String { en ? "Available" : "可用" }
    var diskTotal: String { en ? "Capacity" : "容量" }
    var diskVolumes: String { en ? "Volumes" : "卷" }
    var diskExternalCount: String { en ? "External" : "外接" }
    var diskFormat: String { en ? "Format" : "格式" }
    var diskConnection: String { en ? "Connection" : "接口" }
    var diskMountPoint: String { en ? "Mounted at" : "挂载位置" }
    var diskReadOnly: String { en ? "read-only" : "只读" }
    var diskOpenInFinder: String { en ? "Open in Finder" : "在 Finder 中打开" }
    var diskNoExternal: String {
        en ? "No external drives connected. Plugged-in drives and network shares appear here automatically."
           : "没有接入外接硬盘。接入的硬盘和网络共享会自动出现在这里。"
    }
    var diskLow: String { en ? "Low space" : "空间不足" }
    var diskFreeUpSpace: String { en ? "Free Up Space…" : "释放空间…" }
    var diskPurgeable: String { en ? "Purgeable" : "可清除" }
    var diskPurgeableHelp: String {
        en ? "Reclaimable space macOS frees automatically on demand (included in Finder's Available)."
           : "macOS 可按需自动回收的缓存与快照空间（Finder 已将其计入「可用」）。"
    }
    var diskImmediateFree: String { en ? "Free" : "立即可用" }
    var diskMountedBay: String { en ? "Mounted Bays" : "外接与挂载盘位" }
    var diskBayIdle: String { en ? "Expansion bay idle" : "外接盘位空闲" }
    var diskBayIdleHint: String {
        en ? "External drives, disk images and network shares mount here automatically."
           : "接入外接硬盘、磁盘映像或网络共享后将自动挂载显示。"
    }
    var diskFinderShort: String { "Finder" }
    var diskNotice: String {
        en ? "Same numbers as Finder: “Available” includes purgeable space macOS frees on demand. Hidden system volumes (VM, Preboot, simulator runtimes) aren't listed. Read only — Pharos never writes to or ejects drives."
           : "口径与 Finder 一致：「可用」包含 macOS 可按需释放的可清除空间。隐藏的系统卷（VM、Preboot、模拟器运行时）不列出。只读——Pharos 不会写入或推出任何磁盘。"
    }
    func diskKind(_ k: DiskVolume.Kind) -> String {
        switch k {
        case .startup: return en ? "Startup disk" : "启动磁盘"
        case .internalDisk: return en ? "Internal" : "内置"
        case .external: return en ? "External" : "外接硬盘"
        case .network: return en ? "Network" : "网络共享"
        case .diskImage: return en ? "Disk image" : "磁盘映像"
        }
    }
    func diskFreeOf(_ free: String, _ total: String) -> String {
        en ? "\(free) available of \(total)" : "可用 \(free) / 共 \(total)"
    }

    // MARK: - Disk cleanup

    var diskCleanup: String { en ? "Disk Cleanup" : "磁盘清理" }
    var cleanupIntro: String {
        en ? "Frees disk space, not RAM. Sizes count only your own regular files older than each location's retention window — exactly what a clean can delete. System/other users' files, sockets and symlinks are never touched; folders themselves are kept."
           : "释放的是磁盘空间，不是内存。体积只统计超过保留期且属于你自己的普通文件——也就是清理时真正能删的部分。系统或其他用户的文件、socket、符号链接不会被动；文件夹本身保留。"
    }
    var cleanupScan: String { en ? "Rescan" : "重新扫描" }
    var cleanEverything: String { en ? "Clean Everything" : "全部清理" }
    func cleanEverythingHelp(_ size: String) -> String {
        en ? "Cleans every location below (\(size)), including long-lived caches like Xcode and npm."
           : "清理下面所有位置（\(size)），包括 Xcode、npm 等长期缓存。"
    }
    var cleanTemp: String { en ? "Clean Temp Files" : "一键清理临时文件" }
    var cleanGroup: String { en ? "Clean Group" : "清理本组" }
    var cleanRow: String { en ? "Clean" : "清理" }
    var confirmClean: String { en ? "Confirm" : "确认清理" }
    var cleaning: String { en ? "Cleaning…" : "清理中…" }
    var scanning: String { en ? "Scanning…" : "扫描中…" }
    var otherCaches: String { en ? "Other caches (clean occasionally)" : "其他缓存（偶尔清理）" }
    func locationCount(_ n: Int) -> String { en ? "\(n) locations" : "\(n) 个位置" }
    var tempGroupHint: String {
        en ? "/tmp, /var/tmp and your /var/folders T & C dirs — where AI agents, CLIs and build tools keep writing scratch files."
           : "/tmp、/var/tmp 以及 /var/folders 下你的 T、C 目录——AI 助手、命令行工具和构建工具不断往这里写临时文件。"
    }
    var keepNewerThan: String { en ? "Keep files newer than" : "保留最近" }
    func retentionLabel(hours: Int) -> String {
        switch hours {
        case 0: return en ? "None" : "不保留"
        case 1: return en ? "1 h" : "1 小时"
        case 24: return en ? "1 day" : "1 天"
        case let h where h % 24 == 0: return en ? "\(h / 24) days" : "\(h / 24) 天"
        default: return en ? "\(hours) h" : "\(hours) 小时"
        }
    }

    func groupTitle(_ group: DiskCleaner.Group) -> String {
        switch group {
        case .temp: return en ? "Temp files" : "临时文件"
        case .systemLogs: return en ? "System & App Logs" : "系统与应用日志"
        case .trashBins: return en ? "Trash Bins" : "系统废纸篓"
        case .browserCaches: return en ? "Browser Caches" : "浏览器深度缓存"
        case .appCaches: return en ? "App caches" : "应用缓存"
        case .apple: return en ? "Xcode & Apple toolchain" : "Xcode 与 Apple 工具链"
        case .packages: return en ? "Package managers" : "包管理器缓存"
        }
    }

    func groupIcon(_ group: DiskCleaner.Group) -> String {
        switch group {
        case .temp: return "pin.fill"
        case .systemLogs: return "doc.plaintext"
        case .trashBins: return "trash"
        case .browserCaches: return "globe"
        case .appCaches: return "square.stack.3d.up"
        case .apple: return "hammer"
        case .packages: return "shippingbox"
        }
    }
    func freedReport(_ size: String, files: Int, failed: Int) -> String {
        let base = en ? "freed \(size) (\(files) item(s))." : "已释放 \(size)（\(files) 项）。"
        return failed > 0
            ? base + (en ? " \(failed) in-use item(s) could not be deleted." : " \(failed) 项正在使用，无法删除。")
            : base
    }
    func nothingFreed(failed: Int) -> String {
        failed > 0
            ? (en ? "nothing freed — \(failed) item(s) are in use or protected."
                  : "没有释放空间——\(failed) 项正在使用或受保护。")
            : (en ? "nothing to clean — remaining files are newer than the age window or not yours."
                  : "没有可清理的内容——剩余文件还在保留期内，或不属于你。")
    }
    var cleanupTmp: String { en ? "System temp (/tmp)" : "系统临时目录（/tmp）" }
    var cleanupVarTmp: String { en ? "Persistent temp (/var/tmp)" : "持久临时目录（/var/tmp）" }
    var cleanupUserTemp: String { en ? "User temp (/var/folders/…/T)" : "用户临时目录（/var/folders/…/T）" }
    var cleanupUserCache: String { en ? "User cache (/var/folders/…/C)" : "用户缓存目录（/var/folders/…/C）" }
    var cleanupAppCaches: String { en ? "App caches (~/Library/Caches)" : "应用缓存（~/Library/Caches）" }
    var cleanupXcodeDerived: String { en ? "Xcode DerivedData" : "Xcode DerivedData" }
    var cleanupXcodeArchives: String { en ? "Xcode Archives" : "Xcode 归档（Archives）" }
    var cleanupXcodeDeviceSupport: String { en ? "Xcode iOS DeviceSupport" : "Xcode iOS DeviceSupport" }
    var cleanupSimulatorCaches: String { en ? "Simulator caches" : "模拟器缓存" }
    var cleanupNpm: String { en ? "npm cache" : "npm 缓存" }
    var cleanupUv: String { en ? "uv cache" : "uv 缓存" }
    var cleanupGradle: String { en ? "Gradle caches" : "Gradle 缓存" }
    var cleanupMaven: String { en ? "Maven repository" : "Maven 仓库" }
    var cleanupCargo: String { en ? "Cargo registry" : "Cargo registry 缓存" }
    var cleanupPnpm: String { en ? "pnpm store" : "pnpm store" }
    var cleanupRustup: String { en ? "rustup toolchains" : "rustup 工具链" }
    var cleanupSpm: String { en ? "SwiftPM caches" : "SwiftPM 缓存" }
    var cleanupCocoapods: String { en ? "CocoaPods caches" : "CocoaPods 缓存" }
    var cleanupPip: String { en ? "pip cache" : "pip 缓存" }
    var cleanupGoBuild: String { en ? "Go build cache" : "Go 编译缓存" }
    var cleanupGoMod: String { en ? "Go module cache" : "Go 模块缓存" }
    var cleanupHomebrew: String { en ? "Homebrew downloads" : "Homebrew 下载缓存" }

    var cleanupUserLogs: String { en ? "User logs (~/Library/Logs)" : "用户应用日志（~/Library/Logs）" }
    var cleanupDiagReports: String { en ? "Crash diagnostics (/Library/Logs/DiagnosticReports)" : "系统崩溃诊断报告（/Library/Logs/DiagnosticReports）" }
    var cleanupUserTrash: String { en ? "Trash (~/.Trash)" : "废纸篓（~/.Trash）" }
    var cleanupChromeCache: String { en ? "Google Chrome cache" : "Google Chrome 缓存" }
    var cleanupEdgeCache: String { en ? "Microsoft Edge cache" : "Microsoft Edge 缓存" }
    var cleanupBraveCache: String { en ? "Brave cache" : "Brave 缓存" }
    var cleanupSafariCache: String { en ? "Safari cache" : "Safari 缓存" }

    var systemLogsCleanupTitle: String { en ? "System & App Logs" : "系统与应用日志" }
    var systemLogsCleanupSubtitle: String {
        en ? "Log files and crash diagnostic reports generated by apps, Electron wrappers, and system daemons."
           : "由应用程序、Electron 客户端以及系统守护进程产生的大量历史日志与崩溃排查报告。"
    }
    var trashBinsCleanupTitle: String { en ? "Trash Bins" : "系统废纸篓" }
    var trashBinsCleanupSubtitle: String {
        en ? "Files and folders discarded to the macOS user Trash bin (~/.Trash)."
           : "已丢入 macOS 用户废纸篓（~/.Trash）中的暂存文件与文件夹。"
    }
    var browserCachesCleanupTitle: String { en ? "Browser Caches" : "浏览器深度缓存" }
    var browserCachesCleanupSubtitle: String {
        en ? "Code Cache, GPUCache, and WebKit temporary storage from Google Chrome, Edge, Brave, and Safari."
           : "来自 Chrome、Edge、Brave 及 Safari 等浏览器的预编译代码缓存（Code Cache）、GPUCache 与临时运行缓存。"
    }

    func cleanupTargetTitle(_ id: String) -> String {
        switch id {
        case "tmp": return cleanupTmp
        case "var-tmp": return cleanupVarTmp
        case "user-temp": return cleanupUserTemp
        case "user-cache": return cleanupUserCache
        case "user-logs": return cleanupUserLogs
        case "diagnostic-reports": return cleanupDiagReports
        case "user-trash": return cleanupUserTrash
        case "chrome-cache": return cleanupChromeCache
        case "edge-cache": return cleanupEdgeCache
        case "brave-cache": return cleanupBraveCache
        case "safari-cache": return cleanupSafariCache
        case "app-caches": return cleanupAppCaches
        case "xcode-derived": return cleanupXcodeDerived
        case "xcode-archives": return cleanupXcodeArchives
        case "xcode-device-support": return cleanupXcodeDeviceSupport
        case "simulator-caches": return cleanupSimulatorCaches
        case "npm": return cleanupNpm
        case "uv": return cleanupUv
        case "gradle-caches": return cleanupGradle
        case "maven": return cleanupMaven
        case "cargo-registry": return cleanupCargo
        case "pnpm-store": return cleanupPnpm
        case "rustup-toolchains": return cleanupRustup
        case "spm": return cleanupSpm
        case "cocoapods": return cleanupCocoapods
        case "pip": return cleanupPip
        case "go-build": return cleanupGoBuild
        case "go-mod": return cleanupGoMod
        case "homebrew": return cleanupHomebrew
        default: return id
        }
    }

    // MARK: - Advanced Cleanup Hub & Sub-Items
    var tabSystemCaches: String { en ? "System & Caches" : "基础与系统缓存" }
    var tabAppLeftovers: String { en ? "App Leftovers" : "应用残留" }
    var tabProjectPurge: String { en ? "Project Purge" : "项目构建清理" }
    var tabDevAndAI: String { en ? "Dev & AI Tools" : "开发者与 AI 专项" }

    var subItemsTitle: String { en ? "Sub-directory Details" : "子目录占用详情" }
    var cleanSubItem: String { en ? "Clean Item" : "单项清理" }
    var inspectingSubItems: String { en ? "Inspecting subdirectories..." : "正在深入扫描子目录..." }
    var noSubItems: String { en ? "No cleanable items" : "无满足条件的子项" }
    var viewSubItems: String { en ? "Details" : "明细" }
    var hideSubItems: String { en ? "Hide" : "收起" }

    // App Leftovers
    var leftoversTitle: String { en ? "Orphaned App Leftovers" : "已卸载应用残留数据" }
    var leftoversSubtitle: String {
        en ? "Data, configuration files, and saved state left in Library by deleted apps."
           : "应用程序被拖入废纸篓后，残留在 ~/Library 各系统目录中的配置、缓存与历史数据。"
    }
    var scanLeftovers: String { en ? "Scan Leftovers" : "扫描残留" }
    var cleanSelectedLeftovers: String { en ? "Clean Selected" : "清理所选项" }
    var cleanAllLeftovers: String { en ? "Clean All Leftovers" : "一键清理全部残留" }
    var noLeftoversFound: String { en ? "No uninstalled app leftovers detected." : "未发现已卸载应用残留，系统非常整洁。" }
    func leftoversCountText(_ count: Int, _ size: String) -> String {
        en ? "Found \(count) leftover item(s), totaling \(size)." : "发现 \(count) 个应用残留，共占用 \(size)。"
    }

    // Project Purge (npkill)
    var projectPurgeTitle: String { en ? "Project Build & Dependencies Purge" : "项目构建产物与依赖清理 (npkill 风格)" }
    var projectPurgeSubtitle: String {
        en ? "Deep scan for dormant node_modules, target, .build, .venv, and dist folders."
           : "批量扫描开发工作区中长期未修改项目的 node_modules、Cargo target、.build、.venv 及 dist 目录。"
    }
    var scanProjects: String { en ? "Scan Projects" : "扫描项目" }
    var purgeSelected: String { en ? "Purge Selected" : "清理所选依赖" }
    var purgeAllDormant: String { en ? "Purge All Dormant" : "一键清理所有休眠依赖" }
    var dormantBadge: String { en ? "Dormant" : "休眠中" }
    var activeBadge: String { en ? "Active" : "活跃" }
    var noPurgeableFound: String { en ? "No heavy project build artifacts found." : "未发现可清理的大型项目依赖与构建产物。" }
    func purgeSummaryText(_ count: Int, _ size: String, dormantCount: Int) -> String {
        en ? "Found \(count) bundle(s) (\(dormantCount) dormant), totaling \(size)."
           : "发现 \(count) 个构建依赖（\(dormantCount) 个已休眠），共占用 \(size)。"
    }

    // Dev & AI Tools
    var homebrewSectionTitle: String { en ? "Homebrew Deep Cleanup" : "Homebrew 深度清理" }
    var homebrewSectionSubtitle: String {
        en ? "Obsolete formula/cask versions and downloaded bottle tarballs."
           : "清理历史旧版本 Formula/Cask 软件本体及 ~/Library/Caches 中的 Bottle 下载缓存。"
    }
    var cleanHomebrewAll: String { en ? "Clean All Homebrew Caches" : "清理 Homebrew 历史缓存" }

    var aiModelsSectionTitle: String { en ? "Local AI Model Weights" : "本地 AI 大模型权重管理" }
    var aiModelsSectionSubtitle: String {
        en ? "Ollama model layers & orphan blob GC, Hugging Face hub caches, and LM Studio models."
           : "管理 Ollama、Hugging Face 与 LM Studio 模型权重；删除模型时自动垃圾回收碎片 Blobs。"
    }
    var cleanAIModel: String { en ? "Delete Model" : "删除模型" }
    var aiModelLayerGCNotice: String {
        en ? "Unreferenced layer blobs will be automatically reclaimed on model deletion."
           : "删除 Ollama 模型后，将自动执行 Blob 碎片垃圾回收以彻底释放硬盘空间。"
    }

    var containersSectionTitle: String { en ? "Container VMs & Xcode Simulators" : "容器虚拟机与 Xcode 模拟器" }
    var containersSectionSubtitle: String {
        en ? "Docker VM disk images, Colima storage, simulator partitions, and iOS DeviceSupport."
           : "管理 Docker.raw 虚拟机磁盘、Colima 镜像、Xcode 模拟器独立系统分区及真机调试符号。"
    }
    var cleanToolchainItem: String { en ? "Clean Storage" : "释放空间" }

    // MARK: - Full Disk Access & First-Launch Guidance
    var permissionOnboardingTitle: String { en ? "Full Disk Access Recommended" : "授权完全磁盘访问权限" }
    var permissionOnboardingMessage: String {
        en ? "CleanMyMac-grade scanning experience: Granting Full Disk Access enables deep inspection of system logs, Trash, app leftovers, and project build artifacts. Grant once, and future scans and sub-windows will run silently without repeated permission prompts."
           : "CleanMyMac 级深度扫描体验：建议在系统设置中授予「完全磁盘访问权限」，后续扫描系统日志、废纸篓与项目构建废料均可静默高速完成，不再弹出任何权限提示。"
    }
    var openSystemSettings: String { en ? "Open System Settings" : "前往系统设置" }
    var gotIt: String { en ? "Got It" : "我知道了" }
    var fullDiskAccessGranted: String { en ? "Full Disk Access Granted" : "完全磁盘访问权限已开启" }
    var fullDiskAccessNotGranted: String { en ? "Full Disk Access Not Granted" : "完全磁盘访问权限未开启" }
    var fullDiskAccessHelp: String {
        en ? "Click to open System Settings → Privacy & Security → Full Disk Access."
           : "点击前往「系统设置 → 隐私与安全性 → 完全磁盘访问权限」进行授权。"
    }

    var dataNotice: String {
        en ? "Read-only: lists your own processes with listening TCP ports. Memory = Activity Monitor footprint (incl. child processes)."
           : "只读：列出你自己监听 TCP 端口的进程。内存 = 活动监视器口径（含子进程）。"
    }

    // MARK: - AI Agent Chats
    var agentChats: String { en ? "Agent Chats" : "AI 对话管理" }
    var agentChatTitle: String { en ? "AI Agent Conversations" : "AI 对话管理" }
    var agentChatSubtitle: String {
        en ? "Inspect and manage conversation databases, workspace storage, and caches from Cursor, Trae, VS Code, Claude Code, and Windsurf."
           : "管理本地 Cursor、Trae、VS Code、Claude Code 等 AI 编程助手的对话数据库、工作区存储与缓存。"
    }
    var totalDatabases: String { en ? "Databases" : "数据库总数" }
    var totalConversations: String { en ? "Conversations" : "解析对话数" }
    var totalStorageSize: String { en ? "Total Storage" : "占用总大小" }
    var orphanedWorkspaces: String { en ? "Orphaned Projects" : "失效项目残留" }
    var cleanOrphaned: String { en ? "Clean Orphaned" : "清理失效残留" }
    var cleanOrphanedHelp: String {
        en ? "Remove workspace storage folders whose corresponding project directory has been deleted from your Mac."
           : "一键清理所有在本地已被删除或移动的项目残留的工作区数据库文件夹。"
    }
    var cleanOrphanedConfirm: String { en ? "Clean All Orphaned?" : "确定清理全部残留？" }
    var allEditors: String { en ? "All Editors" : "全部编辑器" }
    var allScopes: String { en ? "All Types" : "全部类型" }
    var scopeGlobal: String { en ? "Global Sessions" : "全局会话" }
    var scopeWorkspace: String { en ? "Workspace Storage" : "工作区存储" }
    var scopeVectorCache: String { en ? "Knowledge & Cache" : "知识库与缓存" }
    var onlyOrphaned: String { en ? "Only Orphaned" : "仅看残留" }
    var searchDatabasesPlaceholder: String { en ? "Search project, conversation, or path…" : "搜索项目名、对话标题或路径…" }
    var sortBy: String { en ? "Sort by" : "排序" }
    var sortBySize: String { en ? "Size" : "文件大小" }
    var sortByDate: String { en ? "Modified" : "修改时间" }
    var sortByName: String { en ? "Name" : "名称" }
    var projectFolder: String { en ? "Project Folder" : "关联项目" }
    var databaseFile: String { en ? "Database File" : "数据库文件" }
    var orphanedWarning: String { en ? "Project directory no longer exists on disk" : "关联的本地项目文件夹已不存在（残留）" }
    var backupDatabase: String { en ? "Backup DB" : "备份数据库" }
    var cleanDatabase: String { en ? "Delete DB" : "删除数据库" }
    var confirmCleanDb: String { en ? "Confirm Delete?" : "确认删除？" }
    var delete: String { en ? "Delete" : "删除" }
    func deleteDbFirstAlertTitle(_ name: String) -> String {
        en ? "Delete \"\(name)\" database?" : "确认删除「\(name)」数据库？"
    }
    func deleteDbFirstAlertMessage(path: String, size: String, scope: String) -> String {
        en ? "This will remove the local conversation database file:\n• Scope: \(scope)\n• Size: \(size)\n• Path: \(path)\n\nAre you sure you want to proceed?"
           : "即将删除该本地对话数据库文件：\n• 类型：\(scope)\n• 大小：\(size)\n• 路径：\(path)\n\n确定要继续吗？"
    }
    func deleteDbEditorRunningWarning(_ editorName: String) -> String {
        en ? "\(editorName) is currently running. Deleting active database files may cause editor anomalies or data loss."
           : "当前 \(editorName) 正在运行中。删除正在使用的数据库可能导致编辑器异常或数据丢失。"
    }
    var deleteDbProceedToConfirm: String {
        en ? "Continue to Delete…" : "继续删除…"
    }
    func deleteDbSecondAlertTitle(_ name: String) -> String {
        en ? "Permanently delete \"\(name)\"?" : "最终确认：彻底删除「\(name)」？"
    }
    var deleteDbSecondAlertMessage: String {
        en ? "This action is PERMANENT and IRREVERSIBLE. All associated chat history in this database will be completely removed. We strongly recommend making a backup before proceeding."
           : "此操作不可逆！该数据库及其中包含的全部历史对话记录将被彻底清除，无法恢复。如果数据重要，请务必先点击备份。"
    }
    var deleteDbFinalConfirmButton: String {
        en ? "Permanently Delete" : "确认彻底删除"
    }
    var conversationsInDb: String { en ? "Conversations in Database" : "数据库内对话记录" }
    var noConversationsParsed: String {
        en ? "No individual session records parsed (internal state or binary cache)."
           : "未解析到独立对话记录（可能为系统内部状态或索引缓存库）。"
    }
    var noAgentDbsFound: String { en ? "No AI agent databases found" : "未发现本地 AI Agent 对话数据库" }
    var noAgentDbsFoundDesc: String {
        en ? "Databases from Cursor, Trae, VS Code, Claude Code, or Windsurf will appear here once used."
           : "在本地使用 Cursor、Trae、VS Code、Claude Code 或 Windsurf 后，相关对话与工作区数据库将显示在此。"
    }
    func agentDbCleanSuccess(_ name: String) -> String {
        en ? "Successfully removed '\(name)'." : "已成功删除 '\(name)'。"
    }
    func agentDbBackupSuccess(_ path: String) -> String {
        en ? "Backup saved to: \(path)" : "已备份至：\(path)"
    }
    func agentOrphanedCleanResult(count: Int, size: String, skipped: Int, failed: Int) -> String {
        var text = en ? "Cleaned \(count) orphaned database(s), freed \(size)." : "已清理 \(count) 个残留工作区，释放 \(size) 空间。"
        if skipped > 0 { text += en ? " Skipped \(skipped) outside known storage paths." : " 跳过 \(skipped) 个不在已知存储路径内的条目。" }
        if failed > 0 { text += en ? " \(failed) failed." : " \(failed) 个删除失败。" }
        return text
    }
    func agentBackupFailed(_ reason: String) -> String { en ? "Backup failed: \(reason)" : "备份失败：\(reason)" }
    func agentDeleteFailed(_ reason: String) -> String { en ? "Delete failed: \(reason)" : "删除失败：\(reason)" }
    func agentDeleteRefused(_ verdict: AgentDeletePolicy.Verdict) -> String {
        switch verdict {
        case .allowed: return ""
        case .globalDatabase:
            return en ? "Global databases hold the editor's settings and every session — back them up instead of deleting."
                      : "全局数据库包含编辑器设置与全部会话，不提供删除，可使用备份。"
        case .outsideKnownPaths:
            return en ? "This file is outside the editor's known storage folders, so Pharos leaves it alone."
                      : "该文件不在此编辑器的已知存储目录内，Pharos 不会删除。"
        case .appRunning:
            return en ? "Quit the editor first — it may be writing to this database."
                      : "请先退出该编辑器，它可能正在写入此数据库。"
        }
    }
    func agentDeleteDisabledHelp(_ verdict: AgentDeletePolicy.Verdict) -> String { agentDeleteRefused(verdict) }
    var agentScopeShortGlobal: String { en ? "Global" : "全局" }
    var agentScopeShortWorkspace: String { en ? "Workspace" : "工作区" }
    var agentScopeShortCache: String { en ? "Cache" : "缓存" }
    func agentMessages(_ n: Int) -> String { en ? "\(n) msg" : "\(n) 条消息" }
    func agentSessions(_ n: Int) -> String { en ? "\(n) session\(n == 1 ? "" : "s")" : "\(n) 个会话" }
    func agentDbCount(_ n: Int) -> String { en ? "\(n) DBs" : "\(n) 个库" }
    var agentChartCollapse: String { en ? "Collapse chart" : "收起图表" }
    var agentChartExpand: String { en ? "Expand chart" : "展开图表" }
    var agentAddCustomApp: String { en ? "Add Application" : "手动添加应用" }
    var agentAddCustomAppShort: String { en ? "Add App" : "手动添加" }
    var agentAddCustomAppHelp: String {
        en ? "Select and scan an unrecognized editor or AI app from /Applications"
           : "从 /Applications 中选择并单独扫描未自动识别的编辑器或 AI 应用"
    }
    var agentAddAppPanelTitle: String { en ? "Select Application to Scan" : "选择要扫描的应用程序" }
    var agentAddAppPanelMessage: String {
        en ? "Select an unrecognized editor or AI application from /Applications to scan its local conversation databases and workspace storage."
           : "选择 /Applications 下未识别的编辑器或 AI 应用，单独扫描其本地对话数据库与工作区存储。"
    }
    var agentAddAppPanelPrompt: String { en ? "Add & Scan" : "添加并扫描" }
    func agentAddAppSuccess(_ name: String, count: Int, size: String) -> String {
        en ? "Scanned “\(name)”: found \(count) database(s) (\(size))."
           : "已添加并扫描「\(name)」：发现 \(count) 个数据库（共 \(size)）。"
    }
    func agentAddAppNoDbsFound(_ name: String) -> String {
        en ? "Scanned “\(name)”, but no conversation databases were found in standard storage paths."
           : "已扫描「\(name)」，但在标准存储目录中未发现对话数据库。"
    }
    var agentRemoveCustomApp: String { en ? "Remove App" : "移除应用" }
    var agentRemoveCustomAppHelp: String {
        en ? "Remove this application from Pharos management"
           : "从 Pharos 管理列表中移除此手动添加的应用"
    }
    func agentRemoveCustomAppConfirm(_ name: String) -> String {
        en ? "Are you sure you want to remove “\(name)” from the list?"
           : "确定从列表中移除「\(name)」吗？"
    }
    var agentForceFullScan: String { en ? "Force Full Rescan" : "强制全量重新扫描" }
    var agentEditorsHeader: String { en ? "AI Editors" : "AI 编辑器" }
    func agentInactiveEditorsHeader(_ n: Int) -> String { en ? "Editors without data (\(n))" : "无数据的编辑器（\(n)）" }
    var agentBackToAll: String { en ? "All Editors" : "全部编辑器" }
    var agentTabDatabases: String { en ? "Databases" : "数据库" }
    var agentTabConversations: String { en ? "Conversations" : "对话" }
    var agentSearchConversations: String { en ? "Search titles or snippets…" : "搜索对话标题或摘要…" }
    var agentSearchResults: String { en ? "Search Results" : "搜索结果" }
    var allDatabasesHeader: String { en ? "All Databases" : "全部数据库" }
    var agentDbNoMatch: String { en ? "No databases match." : "没有匹配的数据库。" }
    var cleanEditorOrphaned: String { en ? "Clean Orphaned" : "清理残留工作区" }
    var cleanEditorOrphanedHelp: String {
        en ? "Delete orphaned workspace storage folders for this editor"
           : "清理该编辑器中项目已不存在的残留工作区存储"
    }
    var cleanEditorOrphanedConfirm: String { en ? "Clean Orphaned?" : "确认清理残留？" }
    func agentPathsNotCreated(_ n: Int) -> String { en ? "\(n) known path(s) not created yet" : "\(n) 个已知路径尚未生成" }
    var agentTruncatedNote: String {
        en ? "Only the latest 100 sessions per database are read."
           : "每个数据库只读取最近 100 条会话。"
    }
    var agentConvTitle: String { en ? "Title" : "标题" }
    var agentConvMode: String { en ? "Mode" : "模式" }
    var agentConvMessages: String { en ? "Messages" : "消息数" }
    var agentConvCreated: String { en ? "Created" : "创建时间" }
    var agentConvUpdated: String { en ? "Updated" : "更新时间" }
    var agentConvDatabase: String { en ? "Database" : "所属库" }
    var agentConvSnippet: String { en ? "Snippet" : "摘要" }
    var agentConvId: String { en ? "Session ID" : "会话 ID" }
    var agentConvNoMatch: String { en ? "No conversations match." : "没有匹配的对话。" }
    var agentLastActive: String { en ? "Last active" : "最近活动" }
    func agentHudDbsAndSessions(_ dbs: Int, _ sessions: Int) -> String {
        en ? "\(dbs) DBs · \(sessions) chats" : "\(dbs) 库 · \(sessions) 对话"
    }
    func agentHudOrphaned(_ count: Int, size: String) -> String {
        en ? "\(count) orphaned · \(size)" : "\(count) 处残留 · \(size)"
    }
    var agentMosaicByEditor: String { en ? "By Editor" : "按编辑器" }
    var agentMosaicByScope: String { en ? "By Type" : "按类型" }
    var agentInspectSessions: String { en ? "Sessions" : "会话" }
    var agentHideSessions: String { en ? "Hide" : "收起" }
    var agentMetadataDetails: String { en ? "Metadata" : "元数据" }
    var agentPrimaryArchiveLabel: String { en ? "Primary Archive" : "主要存储" }
    var agentOpenArchive: String { en ? "Open Archive" : "进入档案" }
    func agentOtherEditorsHeader(_ n: Int) -> String { en ? "More Editors (\(n))" : "其余编辑器（\(n)）" }
    var agentFocusSpotlightHeader: String { en ? "Primary Storage" : "重点占用" }
    func agentAttentionHeader(_ n: Int) -> String { en ? "Needs Attention (\(n))" : "建议关注（\(n)）" }
    func agentCompactWorkspacesHeader(_ n: Int) -> String { en ? "Lightweight Archives (\(n))" : "轻量工作区档案（\(n)）" }
    func agentExpandRemainingWorkspaces(_ n: Int) -> String { en ? "Show \(n) more" : "展开其余 \(n) 个" }
    var agentCollapseWorkspaces: String { en ? "Show less" : "收起" }
    var agentRecentSessionsPeek: String { en ? "Recent Sessions" : "最近对话" }
    func agentTimelineBucket(_ bucket: AgentConversationTimeline.Bucket) -> String {
        switch bucket {
        case .today: return en ? "Today" : "今天"
        case .pastWeek: return en ? "Past 7 Days" : "近 7 天"
        case .thisMonth: return en ? "Past 30 Days" : "近 30 天"
        case .earlier: return en ? "Earlier" : "更早"
        }
    }
    func agentCompactionPrunedDetail(_ count: Int64, duration: Double) -> String {
        let secs = String(format: "%.2f", duration)
        return en ? "Pruned \(count) redundant rows in \(secs)s and completed native VACUUM."
                  : "共清理 \(count) 条冗余记录，耗时 \(secs) 秒，已完成原生 VACUUM 收缩。"
    }

    // MARK: - AI Agent Storage Profiling & Compaction
    var agentHealthScore: String { en ? "Health Score" : "健康评分" }
    var agentHealthHealthy: String { en ? "Healthy" : "健康良好" }
    var agentHealthModerate: String { en ? "Moderate Bloat" : "轻度膨胀" }
    var agentHealthBloated: String { en ? "Bloated" : "显著膨胀" }
    var agentHealthCritical: String { en ? "Severely Bloated" : "严重膨胀" }
    var agentReclaimableSpace: String { en ? "Lossless Reclaimable" : "可无损释放" }
    var agentTotalStorage: String { en ? "Total Storage" : "总物理占用" }
    var agentCoreStorage: String { en ? "Core Chat & Code" : "核心问答与代码" }
    var agentRedundantStorage: String { en ? "Redundant Stream Events" : "冗余流式事件与碎片" }
    var agentFreelistHoles: String { en ? "Freelist Holes" : "B-Tree 物理空洞" }
    var agentDeepDiagnostics: String { en ? "Deep Diagnostics & Slimming" : "深度体检与无损瘦身" }
    var agentDeepDiagnosticsDesc: String {
        en ? "Inspect SQLite table breakdowns, strip intermediate typewriter events, checkpoint WAL, and reclaim APFS disk space with native VACUUM."
           : "深度剖析内部表级占用，剥离中间打字机渲染事件，WAL 归档并通过原生 VACUUM 收缩物理磁盘空间。"
    }
    var agentLosslessBadge: String { en ? "Lossless Slimming" : "可无损瘦身" }
    var agentDbEncryptedBadge: String { en ? "Encrypted" : "加密" }
    func agentDbEncryptedBadge(for editor: AgentEditorKind) -> String {
        if editor == .trae {
            return en ? "Locally Encrypted" : "本地加密"
        } else {
            return en ? "Encrypted" : "加密"
        }
    }
    var agentDbEncryptedTitle: String { en ? "Encrypted Database" : "数据库处于加密状态" }
    func agentDbEncryptedTitle(for editor: AgentEditorKind) -> String {
        if editor == .trae {
            return en ? "Locally Encrypted Database" : "数据库处于本地加密状态"
        } else {
            return en ? "Encrypted Database" : "数据库处于加密状态"
        }
    }
    var agentDbEncryptedDesc: String {
        en ? "This database is encrypted with SQLCipher / AES-256 by the host editor. Standard SQLite engines cannot decrypt the ciphertext without the private key. You can still create safe backups or clean up orphaned projects."
           : "此数据库由宿主编辑器使用 SQLCipher / AES-256 进行了加密存储。标准 SQLite 引擎未经密钥无法直接读取内部表；您仍可在此执行整库安全备份或清理失效工作区。"
    }
    func agentDbEncryptedDesc(for editor: AgentEditorKind) -> String {
        if editor == .trae {
            return en ? "This database is locally encrypted with SQLCipher / AES-256 by Trae. Standard SQLite engines cannot read the internal ciphertext without the key; Pharos safely indexes session metadata via sidecars. You can still create safe backups or clean up orphaned projects."
                      : "此数据库由 Trae 在本地使用 SQLCipher / AES-256 进行了加密存储。标准 SQLite 引擎未经密钥无法直接读取内部表；Pharos 已通过沙盒元数据安全同步了会话列表。您仍可在此执行整库安全备份或清理失效工作区。"
        } else {
            return agentDbEncryptedDesc
        }
    }
    var agentBloatCandidateBadge: String { en ? "Bloat Candidate" : "建议剥离" }
    var agentTableRows: String { en ? "Rows" : "行" }
    var agentTableSize: String { en ? "Size" : "占用" }

    var agentEditorRunningWarning: String { en ? "Host Editor is Running" : "检测到宿主编辑器正在运行" }
    func agentEditorRunningDesc(_ editor: String, pids: [Int32]) -> String {
        let pidStr = pids.map(String.init).joined(separator: ", ")
        return en ? "Please completely quit \(editor) (PID: \(pidStr)) first to prevent database locking or write conflicts."
                  : "请先完全退出 \(editor)（PID：\(pidStr)），以避免数据库并发死锁或写入冲突。"
    }
    var agentProcessBlocked: String { en ? "Locked" : "已锁定" }

    var agentCompactionTitle: String { en ? "Intelligent Storage Compaction" : "智能分级无损瘦身" }
    var agentCompactionLevel1: String { en ? "Level 1: Lossless Stream Event Stripping (Recommended)" : "Level 1：无损流式事件剥离 (推荐)" }
    var agentCompactionLevel1Desc: String {
        en ? "Strips millions of typewriter & streaming event records while 100% preserving all user questions, assistant responses, and code blocks."
           : "仅剥离百万条中间打字渲染与流式状态事件，100% 保留全部历史问答、模型答复与完整代码。"
    }
    var agentCompactionLevel2: String { en ? "Level 2: Checkpoint & Shadow Diff Pruning" : "Level 2：清理检查点与影子快照" }
    var agentCompactionLevel2Desc: String {
        en ? "Cleans abandoned cursor shadows, inline diff drafts, and ephemeral KV snapshots."
           : "清理废弃的影子代码 Diff、自衍生快照与临时 KV 缓存。"
    }
    var agentCompactionLevel3: String { en ? "Level 3: Orphaned & Expired Context Archiving" : "Level 3：清理超期与幽灵会话" }
    var agentCompactionLevel3Desc: String {
        en ? "Prunes sessions older than 30 days and removes orphaned project contexts."
           : "清理超过 30 天未打开的历史上下文与已物理删除项目的孤儿会话。"
    }
    var agentOptionPreflightBackup: String { en ? "Create pre-flight backup before optimization (One-click restore supported)" : "操作前自动建立预备份副本 (支持一键还原)" }
    var agentOptionRunVacuum: String { en ? "Reclaim physical APFS disk space with native VACUUM" : "执行原生 VACUUM 收缩物理磁盘空间" }
    var agentStartCompaction: String { en ? "Start Lossless Compaction & Reclaim Space" : "一键无损精简并释放空间" }
    var agentCompacting: String { en ? "Optimizing & Reclaiming Disk Space…" : "正在执行无损瘦身与空间回收，请稍候…" }

    func agentCompactionLevelTitle(_ level: CompactionLevel) -> String {
        switch level {
        case .level1StreamEvents: return agentCompactionLevel1
        case .level2Checkpoints: return agentCompactionLevel2
        case .level3OrphanedAndArchive: return agentCompactionLevel3
        }
    }
    func agentCompactionMessage(level: CompactionLevel, reclaimable: String) -> String {
        en ? "Executing \(agentCompactionLevelTitle(level)), reclaiming approx. \(reclaimable) redundant data and fragment space."
           : "将执行 \(agentCompactionLevelTitle(level))，预计可释放 \(reclaimable) 冗余数据与碎片空间。"
    }
    var tableSpaceBreakdown: String { en ? "SQLite Table Space Breakdown" : "数据库表级空间透视" }
    var retainLatestRestorePoints: String { en ? "Retains up to 3 latest restore points" : "最多保留最近 3 份还原点" }
    var sidecarSynced: String { en ? "Sidecar synced" : "沙盒侧车同步" }
    var cipherAlgorithm: String { en ? "Cipher" : "加密算法" }
    var unableToProfileDb: String { en ? "Unable to Profile Database" : "无法剖析此数据库" }
    var invalidSqliteFileDesc: String { en ? "File is not a valid SQLite database or is corrupted." : "该文件可能不是标准的 SQLite 格式或已损坏。" }

    func agentCompactionSuccess(orig: String, final: String, saved: String) -> String {
        en ? "Compaction complete! Size reduced from \(orig) to \(final), successfully reclaimed \(saved) disk space!"
           : "瘦身完成！数据库体积由 \(orig) 降至 \(final)，已为您成功夺回 \(saved) 硬盘空间！"
    }
    func agentCompactionFailed(_ reason: String) -> String { en ? "Compaction failed: \(reason)" : "瘦身失败：\(reason)" }

    var agentBackupsListTitle: String { en ? "Safety Restore Points" : "安全预备份还原点" }
    var agentNoBackupsFound: String { en ? "No pre-flight backups found." : "暂无历史预备份副本。" }
    var agentRestoreBackupButton: String { en ? "Restore" : "一键还原" }
    var agentRestoreConfirmTitle: String { en ? "Restore Database from Backup?" : "确认从备份还原数据库？" }
    func agentRestoreConfirmMsg(_ path: String) -> String {
        en ? "This will overwrite the current database with the backup at:\n\(path)\n\nPlease make sure the host editor is closed."
           : "将用备份文件覆盖当前数据库：\n\(path)\n\n请确保宿主编辑器处于完全退出状态。"
    }
    var agentRestoreSuccess: String { en ? "Database restored successfully." : "数据库已成功还原。" }
    func agentRestoreFailed(_ reason: String) -> String { en ? "Restore failed: \(reason)" : "还原失败：\(reason)" }

    var agentTopHeavySessions: String { en ? "Top Heavy Sessions" : "巨型会话排行榜 (Top Heavy Sessions)" }
    var agentExportMarkdown: String { en ? "Export Markdown" : "导出 Markdown" }
    var agentExportAllMarkdown: String { en ? "Export All Sessions to Markdown…" : "导出全部会话为 Markdown…" }
    func agentExportSuccess(_ path: String) -> String { en ? "Exported Markdown to: \(path)" : "已成功导出 Markdown 至：\(path)" }
    func agentExportAllSuccess(_ count: Int, dir: String) -> String {
        en ? "Successfully exported \(count) session(s) to: \(dir)" : "已成功导出 \(count) 条会话至：\(dir)"
    }
    func agentExportFailed(_ reason: String) -> String { en ? "Export failed: \(reason)" : "导出失败：\(reason)" }

    var agentProjectRelocation: String { en ? "Project Relocation" : "项目工程重定位" }
    var agentProjectRelocationDesc: String {
        en ? "Fix broken session links when project folders are renamed or moved."
           : "当本地工程文件夹被重命名或移动位置时，一键修复历史会话路径映射。"
    }
    func agentMissingProjectsFound(_ count: Int) -> String {
        en ? "Found \(count) missing project path(s)" : "发现 \(count) 个丢失的本地工程路径"
    }
    var agentNoMissingProjects: String {
        en ? "All project paths referenced in this database are valid on disk."
           : "此数据库中的工程路径均在磁盘上正常存在。"
    }
    var agentSelectNewProjectFolder: String { en ? "Select New Folder…" : "选择新路径…" }
    var agentRemapButton: String { en ? "Relocate" : "执行重定位" }
    func agentRemapSuccess(_ count: Int) -> String {
        en ? "Successfully remapped \(count) session(s)!" : "已成功重定向 \(count) 条会话！"
    }
    func agentRemapFailed(_ reason: String) -> String { en ? "Relocation failed: \(reason)" : "重定位失败：\(reason)" }

    var agentEditorLayoutTitle: String { en ? "AI chats: editor list style" : "AI 对话管理：编辑器入口样式" }
    func agentEditorLayoutOption(_ l: AgentEditorLayout) -> String {
        switch l {
        case .grid: return en ? "Cards (grid)" : "卡片网格"
        case .strip: return en ? "Icon strip" : "横向图标条"
        }
    }
    var agentEditorLayoutHint: String {
        en ? "How editors are listed on the AI Agent Conversations overview."
           : "AI 对话管理总览页中编辑器入口的显示方式。"
    }
    var showAll: String { en ? "Show All" : "显示全部" }
    var loadMore: String { en ? "Load More (+60)" : "加载更多 (+60)" }
    func showingCount(shown: Int, total: Int) -> String {
        en ? "Showing \(shown) of \(total)" : "正在显示 \(shown) / \(total) 项"
    }
    var editorStorageChart: String { en ? "Database Storage by AI Editor" : "各 AI 编辑器数据库占用" }
    var editorStorageDesc: String {
        en ? "Compare database and cache usage across local AI editors. Pick an editor below to open its details."
           : "对比本地各 AI 编程助手的数据库与缓存占用。在下方选择编辑器查看详情。"
    }
    var chartModeTotal: String { en ? "Total" : "总占用" }
    var chartModeBreakdown: String { en ? "By Type" : "分类构成" }

    var configuredDbPaths: String { en ? "Database Storage Paths" : "数据库存储路径" }
    var configuredDbPathsDesc: String {
        en ? "Discovered and known database / cache locations on your Mac for this AI editor."
           : "此 AI 编辑器在当前系统中的数据库、工作区存储及缓存索引路径。"
    }
    var loadedConversations: String { en ? "Loaded Conversations" : "已加载的会话记录" }
    var noConversationsForEditor: String {
        en ? "No conversation records found in this editor's database (or yet to initiate a chat)."
           : "当前数据库中暂无独立对话记录（可能尚未发起会话或仅存储了配置与索引）。"
    }
    var appInstalled: String { en ? "Installed" : "已安装" }
    var appNotInstalled: String { en ? "Not Installed" : "未检测到" }
    var dbPathNotCreated: String { en ? "File not created yet" : "文件尚未生成" }
    var editorPathInspectorTitle: String { en ? "Database Paths & Conversations" : "数据库路径与会话加载" }
    var conversationsCountLabel: String { en ? "conversations" : "条对话" }
    var databasesCountLabel: String { en ? "databases" : "个数据库" }
    var inactiveEditors: String { en ? "Inactive / No Data" : "不常用 (无数据)" }
    var uninstalledAppResidual: String { en ? "Uninstalled (Residual)" : "已卸载 (残留)" }

    // MARK: - Package & Dependency Manager
    var isZh: Bool { !en }
    var packagesTitle: String { en ? "Packages & Dependencies" : "依赖与软件包" }
    var packagesSubtitle: String {
        en ? "Manage global CLI tools, project dependencies, and package caches"
           : "全局命令行软件、项目依赖与语言缓存统一管理"
    }
    var tabGlobalCli: String { en ? "Global CLI Tools" : "全局 CLI 软件" }
    var tabProjectDeps: String { en ? "Project Dependencies" : "项目依赖洞察" }
    var tabCacheRepos: String { en ? "Cache Repositories" : "语言缓存仓库" }
    var declaredVersion: String { en ? "Declared" : "声明版本" }
    var installedVersion: String { en ? "Installed" : "实际安装" }
    var statusMissing: String { en ? "Missing" : "未安装" }
    var statusNormal: String { en ? "Ready" : "已就绪" }
    var statusWorkspace: String { en ? "Workspace Link" : "本地工作区" }
    var statusMismatched: String { en ? "Mismatched" : "版本偏离" }
    var testInTerminal: String { en ? "Test in Terminal" : "在终端测试运行" }
    var prodDependencies: String { en ? "Production" : "生产依赖" }
    var devDependencies: String { en ? "Development" : "开发依赖" }
    var devDependencyTag: String { en ? "dev" : "开发" }
    var missingDependenciesWarn: String {
        en ? "Missing dependencies detected, please install packages"
           : "检测到依赖缺失，请在终端执行依赖安装"
    }
    var allEcosystems: String { en ? "All Ecosystems" : "全部生态" }
    var searchPackages: String { en ? "Search packages or commands…" : "搜索软件包或指令…" }
    var selectProjectPrompt: String { en ? "Select Project" : "选择项目" }
    var noPackagesFound: String { en ? "No packages found" : "未找到匹配的软件包" }
    var cacheSize: String { en ? "Cache Size" : "缓存占用" }
    var fileCount: String { en ? "Files" : "文件数" }
    var executableBinary: String { en ? "Executable" : "执行文件" }
    var packagePath: String { en ? "Package Path" : "包路径" }
    var license: String { en ? "License" : "开源协议" }
    var refreshPackages: String { en ? "Refresh" : "刷新列表" }
    var totalCliToolsCount: String { en ? "CLI Tools" : "命令行工具" }
    var directDependencies: String { en ? "Direct Dependencies" : "直接依赖" }
    var copyCliCommand: String { en ? "Copy Command" : "复制指令" }
    var commandCopied: String { en ? "Copied" : "已复制" }
    var runCommandTest: String { en ? "Run --help Test" : "执行 --help 测试" }
    func filterByEcosystemHelp(_ name: String) -> String {
        en ? "Click to filter \(name) tools" : "点击筛选 \(name) 命令行工具"
    }
    var showAllCliTools: String {
        en ? "Click to show all CLI tools" : "点击查看全部命令行工具"
    }
    var featuredToolsTitle: String { en ? "Installed Software & AI Tools" : "已下载的核心软件与 AI 工具" }
    var featuredToolsSubtitle: String {
        en ? "Standalone developer software and AI agents installed globally on your Mac"
           : "已独立安装在当前 Mac 上的核心开发软件与 AI 助手，可直接在终端中运行或定位"
    }
    var featuredSoftwareCard: String { en ? "Featured Tools" : "核心软件" }
    var filterByFeaturedHelp: String { en ? "Click to filter featured developer software and AI tools" : "点击仅查看核心软件与 AI 工具" }
    var runInTerminal: String { en ? "Run in Terminal" : "终端运行" }
    var copyPath: String { en ? "Copy Path" : "复制路径" }
    var coreSoftwareBadge: String { en ? "Featured" : "核心软件" }
    var collapseSection: String { en ? "Collapse" : "收起" }
    var expandSection: String { en ? "Expand" : "展开" }
    func readyToolsCount(_ n: Int) -> String { en ? "\(n) ready" : "\(n) 个已就绪" }
    var uninstall: String { en ? "Uninstall" : "卸载" }
    func uninstallConfirmTitle(_ name: String) -> String {
        en ? "Uninstall \(name)?" : "确认卸载 \(name)？"
    }
    func uninstallConfirmMessage(_ name: String, _ cmd: String) -> String {
        en ? "This will launch your terminal to run the uninstall command:\n\n\(cmd)\n\nYou can review the progress and confirm any prompts in terminal."
           : "即将打开终端并执行对应的卸载指令：\n\n\(cmd)\n\n你可以在终端窗口中查看进度，并在需要时进行确认。"
    }
    var confirmUninstallInTerminal: String {
        en ? "Uninstall in Terminal" : "在终端中执行卸载"
    }
    func uninstallHelp(_ name: String) -> String {
        en ? "Uninstall \(name)" : "卸载 \(name)"
    }
    var cacheDirectory: String { en ? "Cache Folder" : "缓存目录" }
    var projectCacheSize: String { en ? "Project Cache" : "缓存依赖体积" }
    var noCacheYet: String { en ? "No cache yet" : "尚未生成缓存" }
    func missingInstallCommand(for ecosystem: PackageEcosystem) -> String {
        switch ecosystem {
        case .node: return "npm install"
        case .python: return "pip install -r requirements.txt"
        case .swift: return "swift package resolve"
        case .rust: return "cargo build"
        case .java: return "mvn clean install"
        default: return "install"
        }
    }

    // MARK: - Project Dependencies Display Mode & Bundle Hero Card
    var packageSettingsTitle: String { en ? "Packages & Dependencies" : "依赖与软件包" }
    var projectDepsDisplayMode: String { en ? "Project dependencies display" : "项目依赖展示方式" }
    func projectDepsDisplayModeOption(_ mode: PackageDepsDisplayMode) -> String {
        switch mode {
        case .bundleOnly:
            return en ? "Primary Bundle (node_modules / .venv, collapsed breakdown)"
                      : "主依赖大包（如 node_modules，默认折叠具体清单）"
        case .detailedList:
            return en ? "Full Breakdown (Expand all packages by default)"
                      : "完整依赖清单（默认展开所有具体包）"
        }
    }
    var projectDepsDisplayModeHint: String {
        en ? "Choose whether Project Dependencies aggregates into a primary bundle folder card by default, or always expands the full dependency list."
           : "设置项目依赖洞察默认以核心大包（如 node_modules / .venv）聚合呈现，还是直接展开完整的依赖清单。"
    }

    var primaryDependencyBundle: String { en ? "Primary Dependency Bundle" : "核心主依赖包" }
    var bundleTotalSize: String { en ? "Bundle Size" : "主包磁盘占用" }
    var bundlePathLabel: String { en ? "Bundle Path" : "主包物理路径" }
    var bundleInstalledReady: String { en ? "Dependency bundle ready" : "主依赖包已安装就绪" }
    var bundleNotInstalled: String { en ? "Bundle not generated (Not installed)" : "主包尚未生成（未安装依赖）" }
    func bundleSubtitle(for ecosystem: PackageEcosystem, bundleName: String) -> String {
        switch ecosystem {
        case .node:
            return en ? "Node.js npm dependency bundle (\(bundleName))" : "Node.js 核心依赖包 (\(bundleName))"
        case .python:
            return en ? "Python virtual environment & packages (\(bundleName))" : "Python 虚拟环境与依赖集合 (\(bundleName))"
        case .swift:
            return en ? "SwiftPM build cache & package checkouts (\(bundleName))" : "SwiftPM 构建缓存与依赖检出 (\(bundleName))"
        case .rust:
            return en ? "Cargo build targets & crates cache (\(bundleName))" : "Cargo 构建产物与依赖缓存 (\(bundleName))"
        case .java:
            return en ? "Maven/Gradle build outputs & dependencies (\(bundleName))" : "Maven/Gradle 构建产物与依赖缓存 (\(bundleName))"
        default:
            return en ? "Project dependencies bundle (\(bundleName))" : "项目主依赖包 (\(bundleName))"
        }
    }
    func expandDetailedDependencies(_ count: Int) -> String {
        en ? "Expand Detailed Packages (\(count) packages)" : "展开具体依赖包清单（共 \(count) 个包）"
    }
    var collapseDetailedDependencies: String {
        en ? "Collapse Detailed Packages" : "收起具体依赖包清单"
    }
    var totalPackagesCountLabel: String { en ? "Total Packages" : "依赖包总计" }
    var declaredCountLabel: String { en ? "Declared Direct" : "直接声明" }
    var devDepsCountLabel: String { en ? "Dev Dependencies" : "开发依赖" }
    var missingDepsCountLabel: String { en ? "Missing" : "未安装" }
    var modeConfigNotice: String {
        en ? "Default display mode can be changed in Settings" : "可在「设置」中修改默认展示模式"
    }

    // Deleting Project Dependencies Bundle
    var deleteDependencyBundle: String { en ? "Delete Bundle" : "删除依赖包" }
    func deleteBundleConfirmTitle(_ name: String) -> String {
        en ? "Delete \"\(name)\"?" : "确认删除 \(name)？"
    }
    func deleteBundleConfirmMessage(_ name: String, _ size: String, _ cmd: String) -> String {
        en ? "This will move \"\(name)\"\(size.isEmpty ? "" : " (\(size))") to the Trash to free up disk space.\n\nYou can reinstall dependencies anytime by running:\n\(cmd)"
           : "即将把 \(name)\(size.isEmpty ? "" : "（\(size)）")移入废纸篓以释放磁盘空间。\n\n删除后可随时在项目目录中运行以下指令重新安装：\n\(cmd)"
    }
    var deleteBundleAction: String { en ? "Move to Trash" : "移入废纸篓" }
    func deleteBundleSuccessNotice(_ name: String) -> String {
        en ? "\(name) moved to Trash" : "\(name) 已成功移入废纸篓"
    }

    // Clean Language Caches (Jump to Disk Cleanup)
    var cleanLanguageCaches: String { en ? "Clean Caches" : "清除缓存" }
    var cleanLanguageCachesHelp: String {
        en ? "Jump to Disk Cleanup to inspect and clean package manager caches"
           : "跳转至「磁盘清理」页面，安全清理包管理器与语言构建缓存"
    }
    var cleanLanguageCachesBannerText: String {
        en ? "Global package & language caches (npm, pnpm, uv, Cargo, Maven, etc.) are safely managed and cleaned by the Disk Cleanup module."
           : "全局语言与包管理器缓存（npm、pnpm、uv、Cargo、Maven 等）由「磁盘清理」模块统一扫描，并支持按保留期策略安全清理。"
    }
    var goToDiskCleanup: String { en ? "Open Disk Cleanup" : "前往磁盘清理" }
    var allDiskCleanup: String { en ? "All Disk Cleanups" : "全部磁盘清理" }
    var languageCachesCleanupTitle: String { en ? "Language & Package Caches" : "语言与包管理器缓存清理" }
    var languageCachesCleanupSubtitle: String {
        en ? "Clean download & build caches for npm, pnpm, uv, pip, Cargo, Maven, Gradle, Go, and Homebrew"
           : "清理 npm、pnpm、uv、pip、Cargo、Maven、Gradle、Go、Homebrew 等语言与包管理器的构建与下载缓存"
    }
    var cleanLanguageCachesGroup: String { en ? "Clean All Language Caches" : "一键清理全部语言缓存" }
    func viewGroupDetailHelp(_ name: String) -> String {
        en ? "Click to view detailed \(name) cleanup page" : "点击进入 \(name) 独立清理页面"
    }
    var appCachesCleanupTitle: String { en ? "Application Caches" : "应用长效缓存清理" }
    var appCachesCleanupSubtitle: String {
        en ? "Clean cached web data, media, and temporary storage from macOS desktop apps in ~/Library/Caches"
           : "清理 ~/Library/Caches 目录下各第三方与系统桌面应用生成的长效缓存、临时数据与日志"
    }
    var appleToolchainCleanupTitle: String { en ? "Xcode & Apple Toolchain Caches" : "Xcode 与 Apple 工具链缓存清理" }
    var appleToolchainCleanupSubtitle: String {
        en ? "Clean DerivedData build artifacts, archives, iOS simulator caches, and CocoaPods/SPM dependencies"
           : "清理 Xcode 编译生成物 DerivedData、版本归档 Archives、模拟器缓存与开发支持符号"
    }
    var tempCleanupTitle: String { en ? "System Temp & Immediate Scratch Caches" : "系统临时目录与即时缓存清理" }
    var tempCleanupSubtitle: String {
        en ? "Clean scratch files generated by build scripts, CLI tools, and background agents in /tmp and /var/tmp"
           : "清理 /private/tmp、/var/tmp 及用户临时文件夹中积累的即时生成物"
    }

    // Homebrew Management & Control
    var homebrewControlTitle: String { en ? "Homebrew System & Package Control" : "Homebrew 软件包与系统管控" }
    var homebrewControlSubtitle: String {
        en ? "Manage installed Formulae, Casks, background services, and prune bottle download caches"
           : "管控本地已安装的 Formula 依赖、Cask 应用、后台运行服务，并一键清理缓存与诊断体检"
    }
    var homebrewCleanCacheBtn: String { en ? "Clean Cache (brew cleanup)" : "清理缓存 (brew cleanup)" }
    var homebrewCleanCacheHelp: String {
        en ? "Runs brew cleanup in terminal to prune outdated formula bottles, cask downloads, and free gigabytes of space"
           : "在终端运行 brew cleanup --prune=all，清理所有旧版本软件包、过期的 Bottle 与 Cask 下载缓存"
    }
    var homebrewDoctorBtn: String { en ? "Doctor (brew doctor)" : "环境体检 (brew doctor)" }
    var homebrewDoctorHelp: String {
        en ? "Runs brew doctor in terminal to inspect Homebrew setup and diagnose formula conflicts or broken symlinks"
           : "在终端运行 brew doctor，检查 Homebrew 环境健康度、符号链接完整性与潜在配置冲突"
    }
    var homebrewOutdatedBtn: String { en ? "Outdated (brew outdated)" : "检查可升级 (brew outdated)" }
    var homebrewOutdatedHelp: String {
        en ? "Inspect formulas and casks that have new versions available upstream"
           : "在终端运行 brew outdated，列出当前已安装且上游有新版本可更新的 Formula 与 Cask"
    }
    var homebrewServicesBtn: String { en ? "Services (brew services)" : "后台服务 (brew services)" }
    var homebrewServicesHelp: String {
        en ? "Inspect or manage background daemons (e.g. MySQL, Redis, Nginx, PostgreSQL) managed by Homebrew"
           : "在终端运行 brew services list，查看由 Homebrew 启动管理的后台数据库与守护进程状态"
    }
    var homebrewCleanDirectlyBtn: String { en ? "Clean Folder Directly" : "直接清理缓存目录" }
    func homebrewCleanDirectlySuccess(_ size: String) -> String {
        en ? "Cleaned Homebrew cache: \(size) freed" : "Homebrew 缓存清理成功，已释放 \(size)"
    }

    // MARK: - Battery & Charging Control

    var batteryTitle: String { en ? "Battery & Charging" : "电池与充电" }
    var batteryChargeLimit: String { en ? "Charge Limit" : "充电上限" }
    var batteryChargeLimitDesc: String {
        en ? "Holds battery charging at a custom threshold (e.g. 80%) to prolong battery lifespan and reduce high-voltage stress."
           : "限制电池最高充电比例（如 80%），避免长期维持高压满电，从而有效延缓电池老化。"
    }
    func batteryHoldingAtLimit(_ limit: Int) -> String {
        en ? "Charging On Hold (\(limit)%)" : "暂停充电（\(limit)%）"
    }
    func batteryHoldingAboveLimit(_ current: Int, limit: Int) -> String {
        en ? "Charging On Hold (\(limit)% Limit · Current \(current)%)" : "暂停充电（设定 \(limit)% · 当前 \(current)%）"
    }
    func batteryHoldingInHysteresis(_ current: Int, limit: Int, rechargeAt: Int) -> String {
        en ? "Holding in Buffer (\(current)%)" : "限充保持中（\(current)%）"
    }
    var batteryHoldingSubtitle: String {
        en ? "Power Adapter connected · Battery is not charging" : "已连接电源适配器 · 电池未在充电"
    }
    func batteryHoldingHysteresisNote(rechargeAt: Int, limit: Int) -> String {
        en ? "Power Adapter connected · Battery idle at 0 mA. Minor drop from chemical relaxation or peak load assist is normal; will recharge to \(limit)% at ≤\(rechargeAt)%."
           : "已连接电源适配器 · 电池零电流静置。由于电芯极化消除或瞬态负载存在微幅回落，跌至 ≤\(rechargeAt)% 时将自动充回 \(limit)%，无需担心。"
    }
    func batteryRechargeNowTo(_ limit: Int) -> String {
        en ? "Recharge to \(limit)% Now" : "立即充回 \(limit)%"
    }
    var batteryHysteresisTitle: String {
        en ? "Recharge Buffer (Hysteresis)" : "回充滞后区间（航行模式）"
    }
    func batteryHysteresisValue(_ margin: Int, rechargeAt: Int) -> String {
        en ? "\(margin)% (Recharges at ≤\(rechargeAt)%)" : "滞后 \(margin)%（≤\(rechargeAt)% 自动补电）"
    }
    var batteryHysteresis2Percent: String {
        en ? "2% (Recommended)" : "2%（推荐）"
    }
    var batteryHysteresis3Percent: String {
        en ? "3%" : "3%"
    }
    var batteryHysteresis1Percent: String {
        en ? "1% (Tight)" : "1%（紧凑）"
    }
    func batteryHysteresisDesc(margin: Int, limit: Int, rechargeAt: Int) -> String {
        en ? "Pauses charging at \(limit)% with direct adapter power. When battery relaxes or transient load drops it to ≤\(rechargeAt)%, charging resumes automatically to prevent high-frequency mini-cycling."
           : "达到 \(limit)% 上限后暂停充电并直通供电。当电量因电芯化学极化消除或瞬态负载微幅回落至 ≤\(rechargeAt)% 时，自动重新开启充电回路充回 \(limit)%，避免电芯高频微充微放循环。"
    }
    var batteryAboveLimitNote: String {
        en ? "Battery level is above target limit. Hardware charging is inhibited and Mac runs on adapter power. Battery will cap at limit once naturally drained."
           : "当前电量高于设定上限，硬件限充已生效，电脑由外接电源供电。电量自然回落至上限后将自动保持，无需切断电源强行放电以保护电池电芯。"
    }
    func batteryChargingTo(_ target: Int) -> String {
        en ? "Charging to \(target)%" : "正在充电至 \(target)%"
    }
    var batteryCharging: String { en ? "Charging" : "正在充电" }
    var batteryDischarging: String { en ? "On Battery" : "正在使用电池" }
    var batteryFullyCharged: String { en ? "Fully Charged" : "已充满电" }
    var batteryChargeToFullNow: String { en ? "Charge to Full Now" : "立即充满电" }
    var batteryResumeLimit: String { en ? "Resume Charge Limit" : "恢复充电上限" }
    var batteryForceDischarge: String { en ? "Discharge to Limit" : "放电至上限" }
    var batteryForceDischargeActive: String { en ? "Discharging on Battery" : "纯电池放电中" }
    var batterySyncMagSafe: String { en ? "Sync MagSafe LED" : "同步 MagSafe 指示灯" }
    var batterySyncMagSafeDesc: String {
        en ? "Like macOS 15 \"Not Charging\": the MagSafe LED stays amber while holding at the limit and is never switched off. Turn off to let the firmware drive the LED."
           : "与 macOS 15 原生「未在充电」一致：限充保持时 MagSafe 指示灯保持黄色/橙色常亮，绝不熄灭。关闭后完全由系统固件控制指示灯。"
    }
    var batteryPersistentGuard: String { en ? "Persistent Guard (Sleep & Lid-close)" : "合盖与后台持续守护" }
    var batteryPersistentGuardDesc: String {
        en ? "Keeps enforcing the hardware charge limit continuously in the background, even when the lid is closed, the Mac enters sleep, or Pharos is closed. Turn off to restore native macOS charging when Pharos is not running."
           : "合上笔记本屏幕、Mac 进入睡眠或退出 Pharos 时，后台系统守护进程依然持续保持硬件限充（电芯电流 0 mA 直通供电）。关闭后，超时未收到前台心跳将自动恢复 macOS 原生充电。"
    }
    var recommendedTag: String { en ? "Recommended" : "推荐" }
    var batteryHealth: String { en ? "Battery Health" : "电池健康度" }
    var batteryCycleCount: String { en ? "Cycle Count" : "循环次数" }
    var batteryDesignCapacity: String { en ? "Design Capacity" : "设计容量" }
    var batteryMaxCapacity: String { en ? "Maximum Capacity" : "当前最大容量" }
    var batteryPowerFlow: String { en ? "Power Flow" : "充放电功率" }
    var batteryTemperature: String { en ? "Battery Temperature" : "电池温度" }
    var batteryAdapter: String { en ? "Power Adapter" : "电源适配器" }
    var batteryInstallHelper: String { en ? "Install Battery Control" : "安装电池控制" }
    var batteryUninstallHelper: String { en ? "Uninstall Battery Control" : "卸载电池控制" }
    var reinstallHelper: String { en ? "Update Helper" : "更新特权组件" }
    var batteryHelperInstalled: String { en ? "Battery Control Active" : "硬件控制运行中" }
    var batteryHelperDesc: String {
        en ? "Pharos uses a lightweight background service (local.pharos.battd) to safely manage Apple Silicon SMC registers."
           : "Pharos 使用轻量级守护程序 (local.pharos.battd) 安全管理 Apple Silicon 硬件充电寄存器。"
    }
    var batteryHelperMissing: String {
        en ? "Helper binary (pharos-battd) not found in application bundle."
           : "应用包内未找到辅助守护程序 (pharos-battd)。"
    }
    var batteryInstallPrompt: String {
        en ? "Pharos needs administrator privileges to install the battery charging helper (local.pharos.battd)."
           : "Pharos 需要管理员权限以安装电池充电控制服务 (local.pharos.battd)。"
    }
    var batteryUninstallPrompt: String {
        en ? "Pharos needs administrator privileges to uninstall the battery charging helper."
           : "Pharos 需要管理员权限以卸载电池充电控制服务。"
    }
    var batteryCommandFailed: String {
        en ? "Failed to send command to battery helper service."
           : "向电池充电控制服务发送指令失败。"
    }
    var batteryUnsupported: String {
        en ? "Hardware charging control is not supported on this Mac."
           : "当前 Mac 硬件或固件不支持硬件级充电控制。"
    }
    var batteryNotChargingPlug: String {
        en ? "Not Charging (Plugged In)" : "暂不充电（小插头）"
    }
    var batteryCurrentAmperage: String { en ? "Current" : "瞬时电流" }
    var batteryVoltage: String { en ? "Voltage" : "电池电压" }
    var batterySystemManaged: String { en ? "System Managed" : "交由系统管理" }
    var batteryPharosActive: String { en ? "Pharos hardware charge limit active" : "Pharos 硬件限充生效中" }
    var batteryMacOSManaged: String { en ? "Managed natively by macOS" : "macOS 原生托管中" }
    var batteryHelperOffline: String { en ? "Battery control helper not connected" : "电池控制服务未连接" }
    func batteryActiveLimitBadge(_ limit: Int) -> String { en ? "Limit \(limit)%" : "上限 \(limit)%" }
    var batteryFullOverrideBadge: String { en ? "Charging to 100% once" : "临时充满至 100%" }
    func batteryCellCurrent(_ mA: Int) -> String { en ? "Battery cell current: \(mA) mA" : "电池电芯电流: \(mA) mA" }
    var batteryFlowPassthrough: String { en ? "Adapter powering the Mac directly" : "外接电源直通主板供电" }
    var batteryFlowCharging: String { en ? "Adapter charging the battery" : "外接电源正在为电池充电" }
    var batteryFlowSupplementing: String { en ? "Battery assisting the adapter (high load)" : "负载较高，电池正在辅助供电" }
    var batteryFlowOnBattery: String { en ? "Running on battery" : "正在使用电池供电" }
    var batteryPresetRecommended: String { en ? "80% (Recommended)" : "80%（推荐）" }
    var batteryLimit80Tahoe: String { en ? "80% (Tahoe)" : "80% (Tahoe 官方保护)" }
    func batteryHealthName(_ health: BatteryHealth) -> String {
        switch health {
        case .normal: return en ? "Normal" : "正常"
        case .replaceSoon: return en ? "Replace Soon" : "建议更换"
        case .replaceNow: return en ? "Replace Now" : "立即更换"
        case .serviceBattery: return en ? "Service Battery" : "需要维修"
        case .unknown: return en ? "Unknown" : "未知"
        }
    }
    func batteryDesignCapacityCaption(_ mAh: Int) -> String { en ? "\(mAh) mAh design" : "\(mAh) mAh 原厂" }
    func batteryRemainingCaption(_ mAh: Int) -> String { en ? "\(mAh) mAh remaining" : "\(mAh) mAh 剩余" }
    func batteryCurrentCaption(_ mA: Int) -> String { en ? "\(mA) mA current" : "\(mA) mA 电流" }
    var batteryBMSSensor: String { en ? "BMS sensor" : "BMS 传感器" }
    var batteryStatusNotInstalled: String { en ? "Not Installed" : "未安装" }
    var batteryStatusNotResponding: String { en ? "Not Responding" : "未响应" }
    var batteryStatusRunning: String { en ? "Running" : "运行正常" }
    var batteryStatusNeedsUpdate: String { en ? "Update Required" : "需要更新" }
    var batteryHelperUpToDate: String { en ? "Up to Date" : "已是最新版本" }
    func batteryHelperVersionDisplay(current: Int, target: Int) -> String {
        if current < target {
            return en ? "Helper version: v\(current) (v\(target) available)" : "特权组件版本: v\(current)（可升级至 v\(target)）"
        } else {
            return en ? "Helper version: v\(current) (Latest)" : "特权组件版本: v\(current)（最新版本）"
        }
    }
    var openSystemBatterySettings: String { en ? "macOS Battery Settings" : "系统电池设置" }
    var batteryHelperNeedsUpdateNotice: String {
        en ? "Outdated background service (v1) detected. Please click 'Update Helper' to enable persistent background charging limit guard."
           : "检测到后台守护进程为旧版本（v1），缺少「常驻防接管」特性。请点击下方「更新特权组件」输入密码完成升级，以防系统强行接管。"
    }
    var optimizedChargingEngagedWarning: String {
        en ? "macOS 'Optimized Battery Charging' is currently enabled in System Settings, which may conflict with Pharos charge limits. Turning it off in System Settings > Battery is recommended."
           : "提示：macOS 系统「优化电池充电」处于开启状态，可能会与 Pharos 充电限制发生冲突。建议在「系统设置 → 电池」中关闭「优化电池充电」以确保 80% 阈值绝对锁定。"
    }
    var systemLimitConflictTitle: String {
        en ? "macOS Native Charge Limit Detected" : "检测到 macOS 原生限充机制介入"
    }
    func systemLimitConflictNotice(limit: Int) -> String {
        en ? "macOS native power management (PowerUIAgent) has an active charge cap (\(limit)%). Apple's kernel policy may hold the battery between 75%–80% and suppress recharge. Turn off 'Charging Limit' or 'Optimized Battery Charging' in macOS System Settings > Battery to let Pharos manage charging exclusively, or click 'Force Punch Through' below."
           : "检测到 macOS 系统的原生限充机制（PowerUIAgent）当前生效中（\(limit)%）。苹果系统内核策略会在 75%~80% 之间强制截断注电回路。建议前往「系统设置 → 电池」将系统原生上限改为「充至 100%」，以完全由 Pharos 进行 2% 窄回差精准管理；或点击右侧「强制注电冲刷」直接打破硬件截断。"
    }
    var batteryWakeSettlingBadge: String {
        en ? "Waking charging circuit…" : "硬件回路唤醒中…"
    }
    func batteryWakeSettlingSubtitle(seconds: Int) -> String {
        en ? "Charge command dispatched. Apple PMU hardware safety settling countdown (~\(seconds)s remaining), amperage will flow shortly. No need to click repeatedly."
           : "已向硬件发送注电指令。Apple PMU 芯片物理安全防抖倒计时中（剩余约 \(seconds) 秒），电流即将注入，无需重复点击。"
    }
    func batteryWakeSettlingAction(seconds: Int) -> String {
        en ? "Waking (\(seconds)s)" : "唤醒中 (\(seconds)s)"
    }
    var batteryForcePunchThrough: String {
        en ? "Force Punch Through" : "强制注电冲刷"
    }
    var batteryConflictTag: String {
        en ? "System Limit Active" : "系统原生限充中"
    }

    // MARK: - Settings Modern Redesign (Target App Alignment)
    var quickActions: String { en ? "Quick Action" : "快捷动作" }
    var aboutPharos: String { en ? "About Pharos" : "关于与版本" }
    var generalSettings: String { en ? "General & System" : "常规与系统" }
    var appearanceSettings: String { en ? "Menu Bar & Appearance" : "菜单栏与视觉" }
    var devToolsSettings: String { en ? "Developer & Workspaces" : "开发工具与环境" }
    var openSourceSubtitle: String { en ? "100% Native Swift · Local Dev Lighthouse · Zero Network" : "100% 原生 Swift 构建 · 本地开发环境灯塔 · 纯净零网络请求" }
    var viewOnGitHub: String { en ? "GitHub Repo" : "访问 GitHub 仓库" }
    var resetAllSettings: String { en ? "Reset Settings" : "恢复默认设置" }
    var resetAllSettingsConfirm: String {
        en ? "Are you sure you want to restore all preferences and popover layout to default? Saved workspaces, browser presets, and hardware fan/battery controls will not be affected."
           : "确定要将所有偏好设置及下拉框布局恢复为默认值吗？已收藏的工作区、浏览器预设及风扇/电池硬件控制不会受到影响。"
    }
    var resetSettingsDone: String { en ? "All settings have been restored to defaults." : "所有设置已恢复为默认值。" }
    var launchAtLoginHelp: String { en ? "Automatically launch Pharos in the menu bar when you log into your Mac." : "在登录 Mac 时自动在菜单栏启动 Pharos。" }
    var cliCommandTitle: String { en ? "Terminal CLI (pharos)" : "终端命令行 (pharos)" }
    func cliStatusInstalled(_ linkPath: String) -> String {
        en ? "Installed at \(linkPath). Run `pharos --mac status` anywhere in Terminal."
           : "已安装于 \(linkPath)，可在任意终端执行 `pharos --mac status`。"
    }
    func cliStatusPointingElsewhere(_ linkPath: String, _ target: String) -> String {
        en ? "Symlink at \(linkPath) points to \(target). Click Update to point to this app."
           : "\(linkPath) 当前指向 \(target)，建议点击更新以指向当前应用。"
    }
    func cliStatusConflict(_ path: String) -> String {
        en ? "A non-symlink file already exists at \(path). Remove it before installing."
           : "\(path) 已存在非软链文件，请手动处理后再安装。"
    }
    func cliStatusNotInstalled(_ preferredPath: String, requiresAdmin: Bool) -> String {
        if requiresAdmin {
            return en
                ? "Install `pharos` symlink to \(preferredPath) (prompts for password) to run `pharos --mac status` in Terminal."
                : "将 `pharos` 软链安装到 \(preferredPath)（需输入开机密码），即可在终端运行 `pharos --mac status`。"
        }
        return en
            ? "Install `pharos` symlink to \(preferredPath) (no password required) to run `pharos --mac status` in Terminal."
            : "将 `pharos` 软链安装到 \(preferredPath)（免密码直接生效），即可在终端运行 `pharos --mac status`。"
    }
    var cliInstallButton: String { en ? "Install Command" : "安装命令" }
    var cliUpdateButton: String { en ? "Update Symlink" : "更新软链" }
    var cliRemoveButton: String { en ? "Uninstall" : "卸载" }
    var cliCopyCommandButton: String { en ? "Copy Command" : "复制命令" }
    var cliAdminPrompt: String {
        en ? "Pharos needs permission to link the `pharos` CLI into your system PATH."
           : "Pharos 需要授权将 `pharos` 命令行工具链接到系统 PATH 目录。"
    }
    var cliMoveToApplicationsFirst: String {
        en ? "Move Pharos.app into /Applications before installing the global CLI command."
           : "请先将 Pharos.app 拖入「应用程序 (/Applications)」文件夹，再安装终端命令。"
    }
    var cliConflictBlocked: String {
        en ? "Cannot overwrite existing non-symlink file in PATH."
           : "目标 PATH 已存在普通文件，已跳过安装以免误覆盖。"
    }
    func cliInstallSuccess(_ path: String) -> String {
        en ? "Installed `pharos` CLI at \(path)." : "已在 \(path) 安装 `pharos` 终端命令。"
    }
    func cliUninstallSuccess(_ path: String) -> String {
        en ? "Removed `pharos` CLI symlink from \(path)." : "已从 \(path) 移除 `pharos` 软链。"
    }
    func cliOperationFailed(_ reason: String) -> String {
        en ? "CLI setup failed: \(reason)" : "终端命令配置失败：\(reason)"
    }
    var cliManualCommandCopied: String {
        en ? "Install command copied to clipboard." : "安装命令已复制到剪贴板。"
    }
    var cliAutoInstalledTitle: String {
        en ? "`pharos` CLI ready" : "已自动配置 pharos 终端命令"
    }
    var cliOfferTitle: String {
        en ? "Enable `pharos` CLI command" : "一键启用 pharos 终端命令"
    }
    func cliOnboardingReady(_ linkPath: String) -> String {
        en ? "Ready (\(linkPath))" : "已自动就绪 (\(linkPath))"
    }
    var cliOnboardingConflict: String {
        en ? "Existing file in PATH" : "PATH 存在同名文件"
    }
    var footerCrafted: String { en ? "By zys" : "由 zys 精心打造" }
    var trafficLightGlassTitle: String { en ? "Traffic Lights Glass Transparency" : "交通灯毛玻璃透明度" }
    var trafficLightGlassHint: String {
        en ? "Adjust the frosted glass translucency over the top-left traffic lights when scrolling the sidebar. Live preview on the left shows overlapping text."
           : "调节向下滑动侧边栏时，左上方三个交通灯按钮区域的毛玻璃通透度。左侧预览实时展示文字滑入按钮下方的模糊效果。"
    }
    var trafficLightGlassPreviewLabel: String { en ? "LIVE PREVIEW" : "实时预览" }
    var trafficLightGlassFrosted: String { en ? "Frosted" : "浓雾" }
    var trafficLightGlassClear: String { en ? "Clear" : "通透" }

    // MARK: - Ambient Context Rail (Inspector)
    var inspectorTitle: String { en ? "Inspector" : "实时伴随" }
    var toggleInspector: String { en ? "Toggle Inspector" : "折叠/展开伴随栏" }
    var ambientPulse: String { en ? "Ambient Pulse" : "环境脉搏" }
    var insights: String { en ? "Key Insights" : "高价值洞察" }
    var quickActionsTitle: String { en ? "Quick Actions" : "快捷动作" }

    // Page 1: Ports Overview
    var lanDebugStation: String { en ? "LAN Debug Station" : "局域网联调站" }
    var copyLanUrl: String { en ? "Copy LAN URL" : "复制局域网联调链接" }
    var exposureRadar: String { en ? "Exposure Radar" : "网络暴露状态审计" }
    var bgDaemons: String { en ? "Background Services" : "常用后台服务" }
    func allServicesStableExposed(_ n: Int) -> String {
        en ? "All local services running stably; detected \(n) service(s) exposed to LAN."
           : "所有本地服务运行稳定；检测到 \(n) 个服务已暴露于局域网。"
    }
    var allServicesStableLoopback: String {
        en ? "All local services running stably; all ports are loopback-only (127.0.0.1)."
           : "所有本地服务运行稳定；所有端口均仅限本机访问 (127.0.0.1)。"
    }
    var noListeningServicesPulse: String {
        en ? "No listening services; local ports and dev network are idle."
           : "当前无监听服务；本地端口与开发网络处于休眠状态。"
    }
    func localOnlyCount(_ n: Int) -> String { en ? "\(n) local only" : "\(n) 仅限本机" }
    func lanExposedCount(_ n: Int) -> String { en ? "\(n) LAN exposed" : "\(n) 局域网开放" }

    // Page 2: System Memory
    var domainBreakdown: String { en ? "Domain Breakdown" : "领域占用归因" }
    var domainDevTools: String { en ? "Dev Tools & Runtimes" : "开发工具与运行时" }
    var domainBrowsers: String { en ? "Browser Ecosystem" : "浏览器生态" }
    var domainSystem: String { en ? "System & Other Apps" : "系统其他应用" }
    var pagingActivity: String { en ? "Paging & SSD Activity" : "换页与 SSD 磨损监测" }
    var pagingQuiet: String { en ? "SSD Paging Idle / Light" : "SSD 处于静止/轻载" }
    var pagingActive: String { en ? "Active Paging (SSD Writes)" : "高频换页中 (有 SSD 写入)" }
    var trendWatch: String { en ? "Memory Trend Watch" : "内存单调增长观察" }
    var openActivityMonitor: String { en ? "Open Activity Monitor" : "打开活动监视器" }
    var memoryPulseNormal: String {
        en ? "Memory pressure is nominal; swap paging is minimal, zero thrashing risk."
           : "内存压力处于正常绿区；Swap 换页极低，系统无颠簸风险。"
    }
    var memoryPulseWarning: String {
        en ? "Memory pressure is elevated; active paging detected, consider freeing memory."
           : "内存压力处于预警状态；检测到换页活动，建议释放大应用。"
    }

    // Page 3: Disk Usage
    var runwayHealth: String { en ? "Runway Health" : "空间余量健康度" }
    var quickJumpers: String { en ? "Quick Jumpers" : "大容量集水区跳转" }
    var externalStorage: String { en ? "External Storage" : "外接设备安全快照" }
    var noExternalStorage: String { en ? "No External Storage Mounted" : "无外接存储挂载" }
    var diskPulseHealthy: String {
        en ? "Startup volume has ample space; all mounted volumes are healthy."
           : "系统盘空间充足；外接 APFS 卷与存储设备均安全就绪。"
    }
    var diskPulseWarning: String {
        en ? "Startup volume is under 20% available; disk cleanup recommended."
           : "系统盘可用空间低于 20%；建议进入深度清理以释放冗余缓存。"
    }
    var jumpDownloads: String { en ? "Downloads Folder" : "下载文件夹" }
    var jumpCaches: String { en ? "User Caches" : "用户缓存目录" }
    var jumpXcode: String { en ? "Xcode DerivedData" : "Xcode 衍生数据" }
    var quickCleanupSuggest: String { en ? "Clean Disk" : "快速清理建议" }

    // Page 4: Battery & Thermals
    var thermalHeadroomTitle: String { en ? "Thermal Headroom" : "散热节流安全裕度" }
    func headroomDegrees(_ deg: Int) -> String {
        en ? "+\(deg)°C safety margin before 100°C throttling"
           : "距 100°C 保护阈值还有 +\(deg)°C 安全裕度"
    }
    var powerDraw: String { en ? "Power Draw & Flow" : "实时充放电能效" }
    var throttlingStatus: String { en ? "Throttling Status" : "热节流状态" }
    var throttlingNone: String { en ? "None (Unthrottled)" : "未受限 (None)" }
    var throttlingActive: String { en ? "Throttling Active" : "受限降频中" }
    func batteryPulseRunning(_ watts: String) -> String {
        en ? "System drawing \(watts)W; thermal headroom ample, fans at quiet RPM."
           : "整机功耗 \(watts)W，散热裕度极高；风扇目前处于静音转速。"
    }
    var batteryPulseCharging: String {
        en ? "Battery charging; power management optimizing lifespan and temps."
           : "正在充电中；电池管理芯片正在优化循环寿命与温度。"
    }
    var fanControlAction: String { en ? "Fan & Power Mode" : "切换至静音/系统模式" }

    // Page 5: Packages
    var ecosystemProportions: String { en ? "Ecosystem Distribution" : "包生态体积分布" }
    var staleCliWatch: String { en ? "Stale CLI Tools" : "休眠/孤儿工具提示" }
    var cliSnippets: String { en ? "CLI Quick Snippets" : "官方维护清理命令" }
    var copyCleanCmd: String { en ? "Copy Prune Command" : "复制推荐清理指令" }
    func packagesPulse(nodePct: Int, count: Int) -> String {
        en ? "Node ecosystem accounts for \(nodePct)% of caches; \(count) global dev tools tracked."
           : "Node 生态占依赖总量 \(nodePct)%；共管理 \(count) 个全局开发工具。"
    }

    // Page 6: Chrome
    var activeDevToolsPorts: String { en ? "Active DevTools Endpoints" : "活跃调试端点" }
    var sandboxIsolation: String { en ? "Sandbox Isolation" : "沙箱隔离健康度" }
    var sandboxFullyIsolated: String { en ? "Strictly Isolated" : "严格独立 (--user-data-dir)" }
    var browserFootprint: String { en ? "Browser Memory Footprint" : "浏览器总内存占用" }
    var openDevToolsPage: String { en ? "Open DevTools Page" : "打开 DevTools 调试页" }
    func chromePulseRunning(_ n: Int) -> String {
        en ? "\(n) independent instance(s) running; CDP debugging endpoints ready."
           : "\(n) 个独立实例运行中，CDP 远程调试端点均已就绪。"
    }
    var chromePulseNone: String {
        en ? "No custom browser profile instances running; launch from presets."
           : "当前未运行独立配置浏览器实例；可从预设一键启动。"
    }

    // Page 7: Agent Chats
    var contextBloatWatch: String { en ? "Context Bloat Watch" : "超长会话膨胀预警" }
    var contextBloatNormal: String { en ? "Normal (No oversized DB)" : "正常 (未超标)" }
    func contextBloatAlert(_ n: Int) -> String {
        en ? "\(n) large database(s) (>15MB)" : "发现 \(n) 个大体积数据库 (>15MB)"
    }
    var editorDistribution: String { en ? "Editor Distribution" : "各编辑器使用比重" }
    var snapshotFreshness: String { en ? "Integrity & Freshness" : "数据完整度与备份" }
    func orphanedDbCount(_ n: Int) -> String {
        en ? "\(n) orphaned database(s)" : "\(n) 个失效工作区数据库"
    }
    var agentPulseHealthy: String {
        en ? "All editor databases verified intact; recent backup recommended."
           : "所有编辑器数据库已验证，未发现损坏；建议备份近一周成果。"
    }
    var quickExportDb: String { en ? "Export Selected DB" : "导出当前数据库" }

    // Page 8: Disk Cleanup
    var beforeAndAfter: String { en ? "Before & After Preview" : "释放前后对比预演" }
    var lifetimeSpaceSaved: String { en ? "Reclaimable Space" : "累计可回收空间" }
    var safetyPrinciples: String { en ? "Local Safety Principles" : "纯本地安全准则" }
    var safetyPrinciplesDetail: String {
        en ? "Expired files only · Locked handles kept · Sources protected"
           : "只删过期文件 · 不删运行中句柄 · 源码与配置受保护"
    }
    func cleanupPulse(_ size: String) -> String {
        en ? "Cleaning can reclaim \(size); safety retention policy active."
           : "清理可立即腾出 \(size)；当前策略已开启‘安全保留期’。"
    }
    var cleanAiTempOnly: String { en ? "Clean AI Temp Files" : "一键清理 AI 临时文件" }

    // Page 9: Project Detail & Favorites
    var techStackFingerprint: String { en ? "Tech Stack Fingerprint" : "技术栈自动识别" }
    var localJumpers: String { en ? "Local Jumpers" : "快捷访问直达" }
    var processUptimeThreads: String { en ? "Process Health & Threads" : "进程健康与线程" }
    func projectPulse(name: String, mem: String) -> String {
        en ? "\"\(name)\" running smoothly; process tree using \(mem) memory."
           : "「\(name)」运行良好；子进程树共消耗 \(mem) 内存。"
    }
    var openProjectInTerminal: String { en ? "Launch in Terminal" : "在终端中启动" }

    // Page 10: Customize Popover
    var densityHeightMeter: String { en ? "Density & Height Meter" : "高度仪表与适配" }
    var heightComfortable: String { en ? "Fits Comfortably" : "舒适契合 (无遮挡)" }
    var recommendedPresets: String { en ? "Recommended Presets" : "布局风格推荐" }
    var presetMinimal: String { en ? "Minimal Hardware" : "极简极速版" }
    var presetFull: String { en ? "Full Developer" : "全能开发版" }
    var renderingFootprint: String { en ? "Rendering Energy Impact" : "渲染能效评估" }
    var renderingLow: String { en ? "Ultra Low · On-Demand" : "极低能耗 · 按需唤醒" }
    func customizePulse(_ h: Int) -> String {
        en ? "Current popover height ~\(h)pt; ideal for 13~16\" displays."
           : "当前布局总高度约 \(h)pt，契合 13~16 寸屏幕。"
    }
    var applyMinimalPreset: String { en ? "Apply Minimal Preset" : "应用极简预设" }

    // Page 11: Settings
    var daemonHealthcheck: String { en ? "Daemon Healthcheck" : "特权守护服务自检" }
    var daemonFand: String { en ? "Fan Control (pharos-fand)" : "风扇控温服务 (pharos-fand)" }
    var daemonBattd: String { en ? "Battery (pharos-battd)" : "电池养护服务 (pharos-battd)" }
    var cheatsheet: String { en ? "Shortcuts Cheatsheet" : "快捷键速览" }
    var zeroTelemetrySeal: String { en ? "Zero-Telemetry Seal" : "100% 纯本地运行认证" }
    var zeroTelemetryDesc: String {
        en ? "100% Native Swift · Zero Network · Zero Telemetry · Sandboxed"
           : "100% Native Swift · 零网络请求 · 零遥测 · 本地沙盒保护"
    }
    var settingsPulse: String {
        en ? "All privileged helper daemons healthy; hotkeys listening."
           : "所有特权守护进程连接正常；本地快捷键监听生效中。"
    }
    var recheckDaemons: String { en ? "Recheck Connections" : "重新自检通信" }

    // Bento Modular Rail v2.2 Tokens
    var activePorts: String { en ? "Active Ports" : "活跃端口" }
    var normalListening: String { en ? "Normal Listening" : "正常监听" }
    var publicExposure: String { en ? "Public Exposure" : "公网暴露" }
    var openBroadcasting: String { en ? "0.0.0.0 Open" : "0.0.0.0 开放" }
    var copyMobileLanUrl: String { en ? "Copy Mobile Debug URL" : "复制移动端联调 URL" }
    var exposureAuditTitle: String { en ? "Exposure Safety Audit" : "暴露安全审计" }
    var allLoopbackSafe: String { en ? "All ports safely bound to 127.0.0.1" : "全部端口安全绑定本机回环" }
    func lanExposedWarning(_ n: Int) -> String {
        en ? "\(n) port(s) broadcast on all interfaces (0.0.0.0); bind 127.0.0.1 for local dev."
           : "有 \(n) 个端口已全网卡广播；若仅本机开发，建议绑定 127.0.0.1。"
    }
    var systemDiskMargin: String { en ? "Startup Disk Margin" : "系统盘余量" }
    var externalStorageTile: String { en ? "External Storage" : "外接存储" }
    func mountedCount(_ n: Int) -> String { en ? "\(n) Mounted" : "\(n) 个已挂载" }
    func ampleAvailable(_ pct: Int) -> String { en ? "\(pct)% Ample" : "\(pct)% 充裕" }
    var runningInstances: String { en ? "Running Instances" : "运行实例" }
    var isolatedProfiles: String { en ? "Profiles Isolated" : "配置严格隔离" }
    var cdpEndpoints: String { en ? "CDP Endpoints" : "CDP 端点" }
    var remoteDebugReady: String { en ? "Remote Debug Ready" : "远程调试就绪" }
    var newCleanProfile: String { en ? "New Clean Profile" : "新建纯净无插件环境" }
    var uptimeTitle: String { en ? "Uptime" : "运行时长" }
    var activeThreads: String { en ? "Active Threads" : "活跃线程" }
    var runningStable: String { en ? "Running Stably" : "运行平稳" }
    var resourceModerate: String { en ? "Moderate Resources" : "资源占用适中" }
    func savedCumulative(_ gb: String) -> String { en ? "Saved \(gb) for this Mac" : "已为这台 Mac 节省 \(gb)" }
    var fanSystemManaged: String { en ? "System Managed" : "系统托管" }
    var fanFullSpeed: String { en ? "Full Speed" : "全速散热" }
    var cleanTempCachesOnly: String { en ? "Clean Temp Caches Only" : "仅清理临时缓存" }
    var openDerivedData: String { en ? "DerivedData Folder" : "Xcode 衍生数据" }
    var openDockerVm: String { en ? "Docker VM Cache" : "Docker 虚拟缓存" }

    // MARK: - Memory Bloat & Daemon Governance

    var memoryBloatDiagnostics: String { en ? "Memory Bloat & Daemon Governance" : "内存膨胀体检与守护进程治理" }
    var memoryBloatDiagnosticsDesc: String {
        en ? "Monitors background system daemons for memory bloat or cache leaks; safely restart them to reclaim RAM or disable autostart."
           : "监控因缓存堆积或卡死而异常膨胀的系统后台守护进程，可一键重置释放内存或禁用自启"
    }

    func reclaimableMemoryBanner(_ bytes: String) -> String {
        en ? "Safely reclaimable: \(bytes)" : "可立即释放 \(bytes)"
    }

    var reclaimAllBloated: String { en ? "Reclaim All Bloated Daemons" : "一键释放全部膨胀守护进程" }
    var redetectDaemons: String { en ? "Re-diagnose" : "重新体检" }
    var reclaimDaemon: String { en ? "Reclaim" : "释放内存" }
    var reclaiming: String { en ? "Reclaiming…" : "正在释放…" }
    var disableAutostart: String { en ? "Not Launch (Disable)" : "永久禁止启动 (Not Launch)" }
    var autostartDisabled: String { en ? "Not Launch · Active (Restore)" : "已禁启 · Not Launch（恢复）" }
    var notLaunchBadge: String { en ? "Not Launch" : "已永久禁启 (Not Launch)" }
    var disableAllAIMediaAutostart: String { en ? "Not Launch AI/Media Daemons" : "一键永久禁启 AI/媒体后台" }
    var allAIMediaDisabledBadge: String { en ? "AI/Media Not-Launch Active" : "AI/媒体后台已永久禁启" }
    func disabledDaemonsCount(_ n: Int) -> String {
        en ? "\(n) daemon(s) set to Not Launch" : "已永久禁启 \(n) 项守护进程 (Not Launch)"
    }
    var confirmDisableAllAIMediaTitle: String {
        en ? "Set AI & Media Daemons to Not Launch?" : "确认一键永久禁止 AI 与媒体后台启动 (Not Launch)？"
    }
    var confirmDisableAllAIMediaDesc: String {
        en ? "Immediately terminates mediaanalysisd, photoanalysisd, intelligenceplatformd, and suggestd, and disables them in launchd so they never launch automatically. Viewing photos and playing videos are completely unaffected, and you can restore them anytime."
           : "将立即结束 mediaanalysisd、photoanalysisd、intelligenceplatformd 与 suggestd 进程，并通过 launchctl 写入永久禁启（Not Launch），重启后也不会再偷跑吃内存。完全不影响打开照片、播放视频与日常使用，且随时可点击恢复。"
    }
    var confirmDisableAllAIMediaButton: String { en ? "Confirm Not Launch" : "确认永久禁启" }

    var allDaemonsHealthy: String { en ? "All System Daemons Healthy" : "系统守护进程健康，未检测到内存膨胀" }
    var allDaemonsHealthyDesc: String {
        en ? "All 9 monitored system daemon families are within healthy memory thresholds."
           : "受监控的 9 类系统守护进程内存均在合理阈值内，系统运行顺畅。"
    }

    func viewAllMonitoredDaemons(_ n: Int) -> String {
        en ? "View all \(n) monitored daemons" : "展开查看全部 \(n) 个受监控守护进程"
    }
    var hideMonitoredDaemons: String { en ? "Collapse monitored daemons" : "收起受监控守护进程" }

    func monitoredThreshold(_ thresh: String) -> String {
        en ? "Threshold: \(thresh)" : "建议阈值: \(thresh)"
    }

    var confirmReclaimTitle: String { en ? "Reclaim Memory from Daemon?" : "确认重置该守护进程？" }
    var confirmReclaimAllTitle: String { en ? "Reclaim All Bloated Daemons?" : "确认一键释放全部膨胀守护进程？" }
    var confirmReclaimDesc: String {
        en ? "The daemon will be restarted to reclaim memory. macOS will automatically respawn clean instances as needed without affecting normal usage."
           : "重置后守护进程将立即释放内存，系统会自动按需拉起健康新实例，不影响正常使用。"
    }
    var confirmReclaimButton: String { en ? "Confirm Reset" : "确认重置" }

    func daemonCategory(_ c: DaemonCategory) -> String {
        switch c {
        case .mediaAI: return en ? "Media & Vision AI" : "媒体与视觉 AI 索引"
        case .desktopUI: return en ? "Desktop & UI Rendering" : "系统桌面与 UI 渲染"
        case .indexing: return en ? "Spotlight Search Indexing" : "Spotlight 全文检索"
        }
    }

    func daemonStatus(_ s: DaemonHealthStatus) -> String {
        switch s {
        case .healthy: return en ? "Healthy" : "健康"
        case .bloated: return en ? "Bloated" : "异常膨胀"
        case .critical: return en ? "Critical" : "严重膨胀"
        }
    }

    func daemonDescription(_ d: KnownBloatedDaemon) -> String {
        switch d {
        case .mediaAnalysis:
            return en ? "Scans photos and videos in background for Live Text OCR and facial recognition. Often leaks several GBs on corrupted video files; terminating or disabling it does not affect viewing photos or playing videos."
                      : "后台扫描图片与视频帧做实况文本 OCR 与人脸识别，常因视频文件卡死而占用数 GB 内存；结束或禁用完全不影响正常打开照片与播放视频。"
        case .photoAnalysis:
            return en ? "Background analysis for Photos library face recognition, scene classification, and Memories; terminating or disabling it does not affect photo viewing or iCloud syncing."
                      : "照片图库人脸识别、场景分类与回忆生成分析服务；结束或禁用完全不影响照片查看与同步。"
        case .wallpaper:
            return en ? "Renders aerial dynamic wallpapers and screensavers. Restarting it quickly frees accumulated video decoding cache without interrupting desktop usage."
                      : "负责 macOS 动态航拍壁纸与屏幕保护程序的视频解码与渲染缓存，重启可快速释放泄漏内存。"
        case .spotlight:
            return en ? "Spotlight search indexer and shared metadata extraction workers; restarting lets launchd respawn it with clean temporary caches."
                      : "Spotlight 全文检索索引建立与共享元数据提取工作进程；结束时系统会自动拉起并清理内部临时状态。"
        case .openAndSavePanel:
            return en ? "Renders macOS file open and save dialogs; often retains large thumbnail caches after browsing large folders."
                      : "macOS 原生文件打开与保存对话框独立渲染进程，频繁浏览多文件目录后常残留大量缩略图缓存。"
        case .quickLook:
            return en ? "Background cache for Finder Spacebar Quick Look previews; restarting cleans up retained file buffers, and pressing Spacebar restarts it instantly."
                      : "Finder 按空格快速预览文件（图片/PDF/音视频）的后台缓存进程；结束后再次按空格会自动重新启动。"
        case .iconServices:
            return en ? "System icon rendering and cache agent; long-running sessions can accumulate oversized icon bitmaps."
                      : "系统图标生成与多规格像素缓冲池代理进程，长时间运行可能累积膨胀。"
        case .intelligencePlatform:
            return en ? "On-device intelligence and local behavioral knowledge graph service; can be safely restarted to reclaim RAM during heavy usage."
                      : "端侧智能与本地用户行为上下文知识图谱服务，可在高负荷时安全重置以释放 RAM。"
        case .suggest:
            return en ? "Provides Siri proactive suggestions and predictive search; restarting frees bloated dictionary caches."
                      : "Spotlight 与输入法建议联想服务；内存膨胀时重启可释放多余词典索引。"
        }
    }

    func ambientBloatWarning(_ count: Int, _ bytes: String) -> String {
        en ? "\(count) bloated daemons (\(bytes) reclaimable)"
           : "发现 \(count) 个异常膨胀守护进程，可释放 \(bytes)"
    }
    var ambientQuickReclaim: String { en ? "Quick Reclaim" : "一键体检治理" }

    // MARK: - Onboarding

    // Chrome
    var onboardingSkip: String { en ? "Skip" : "跳过" }
    var onboardingBack: String { en ? "Back" : "返回" }
    var onboardingContinue: String { en ? "Continue" : "继续" }
    var onboardingEnter: String { en ? "Enter Pharos" : "进入 Pharos" }
    func onboardingStepIndicator(_ step: Int, of total: Int) -> String {
        en ? "Step \(step) of \(total)" : "第 \(step) 步，共 \(total) 步"
    }
    var onboardingWindowTitle: String { en ? "Welcome to Pharos" : "欢迎使用 Pharos" }

    // Step 01 — Welcome
    var onboardingWelcomeTitle: String { en ? "Meet Pharos" : "认识 Pharos" }
    var onboardingWelcomeSubtitle: String {
        en ? "A lightweight menu bar companion that keeps an eye on your Mac's power, memory, ports and disk — all on-device."
           : "一个轻量的菜单栏助手，替你守望 Mac 的电源、内存、端口与磁盘——全部在本机完成。"
    }
    var onboardingCapabilityPower: String { en ? "Charge Limit & Thermal Guard" : "电池限充与散热守护" }
    var onboardingCapabilityMemory: String { en ? "Memory & Active Ports" : "内存与活跃端口透视" }
    var onboardingCapabilityCleanup: String { en ? "Developer Cache Cleanup" : "开发者缓存无痕清理" }

    // Step 02 — Capabilities tour
    var onboardingCapsTitle: String { en ? "What Pharos Does" : "核心能力速览" }
    var onboardingCapsSubtitle: String {
        en ? "Four things Pharos handles from the menu bar. Click around — it's a sandbox."
           : "Pharos 在菜单栏里替你处理的四件事。随便点点看——这是沙盒演示。"
    }
    var onboardingCapsBadge: String { en ? "Interactive preview · Leaves your Mac untouched" : "交互演示 · 不修改本机进程与文件" }
    var onboardingCapsReset: String { en ? "Reset Demo" : "重置演示" }
    func onboardingCapsTab(_ kind: OnboardingCapabilityKind) -> String {
        switch kind {
        case .memory: en ? "Memory" : "内存治理"
        case .ports: en ? "Ports" : "活跃端口"
        case .power: en ? "Battery" : "电池护航"
        case .thermals: en ? "Thermals" : "散热风扇"
        case .cleanup: en ? "Cleanup" : "缓存清理"
        }
    }
    func onboardingCapsAction(_ kind: OnboardingCapabilityKind) -> String {
        switch kind {
        case .memory: en ? "Free Up" : "一键释放"
        case .ports: en ? "Stop" : "结束服务"
        case .power: en ? "Enable 80% Passthrough" : "开启 80% 限充直通"
        case .thermals: en ? "Show Sensors" : "切换散热视图"
        case .cleanup: en ? "Clean Expired" : "清理超期缓存"
        }
    }
    var onboardingCapsMemoryPressure: String { en ? "Memory pressure" : "内存压力" }
    var onboardingCapsMemoryHigh: String { en ? "High" : "偏高" }
    var onboardingCapsMemoryHealthy: String { en ? "Healthy" : "健康" }
    var onboardingCapsReclaimed: String { en ? "Reclaimed" : "已安全回收" }
    var onboardingCapsMemoryCaption: String {
        en ? "Spot bloated background processes and quit them with a confirmation."
           : "揪出膨胀的后台进程，二次确认后结束。"
    }
    var onboardingCapsPortsListening: String { en ? "Listening ports" : "监听端口" }
    var onboardingCapsPortsCaption: String {
        en ? "No more lsof + kill to free a stuck dev server port." : "告别 lsof + kill，一键释放残留的开发端口。"
    }
    var onboardingCapsCellCurrent: String { en ? "Cell current" : "电芯电流" }
    var onboardingCapsPluggedIn: String { en ? "Power connected" : "电源已连接" }
    var onboardingCapsPowerCaptionBefore: String {
        en ? "Plugged in all day keeps the cell charging at full stress." : "整天插着电源，电芯一直处于充电压力下。"
    }
    var onboardingCapsPowerCaptionAfter: String {
        en ? "Adapter powers the board directly — zero cycle wear." : "适配器直通主板供电，零循环损耗。"
    }
    var onboardingCapsPeakTemp: String { en ? "Peak chip temp" : "芯片峰值温度" }
    var onboardingCapsFan: String { en ? "Fan" : "风扇" }
    var onboardingCapsThermalCaption: String {
        en ? "Per-sensor temperatures and fan speeds, with optional fan control."
           : "逐传感器温度与风扇转速，可选风扇控制。"
    }
    var onboardingCapsCleanupRule: String { en ? "Only expired files · folders kept" : "仅清理超期文件 · 保留目录" }
    func onboardingCapsFreed(_ gb: String) -> String { en ? "Safely freed \(gb)" : "已安全释放 \(gb)" }
    var onboardingCapsReclaimable: String { en ? "Reclaimable" : "可释放" }
    func onboardingCapsLive(_ text: String) -> String { en ? "This Mac now: \(text)" : "本机当前：\(text)" }
    func onboardingCapsLiveMemory(_ p: Int) -> String { en ? "memory \(p)% used" : "内存已用 \(p)%" }
    func onboardingCapsLivePorts(_ n: Int) -> String { en ? "\(n) listening ports" : "\(n) 个监听端口" }
    func onboardingCapsLiveBattery(_ p: Int) -> String { en ? "battery \(p)%" : "电池 \(p)%" }
    func onboardingCapsLiveTemp(_ t: String) -> String { en ? "peak \(t)" : "峰值 \(t)" }

    // Step 03 — Permissions
    var onboardingPermissionsTitle: String { en ? "Give Pharos What It Needs" : "按需透明授权" }
    var onboardingPermissionsSubtitle: String {
        en ? "Nothing here is required to continue. Grant only what you want to use."
           : "以下均非必需，可直接继续。只授予你想用的功能。"
    }
    var onboardingPermTelemetryTitle: String { en ? "System & Hardware Telemetry" : "系统与硬件遥测" }
    var onboardingPermTelemetryDesc: String {
        en ? "Memory, ports, battery health and chip temperatures are read as your user account. No extra permission."
           : "内存、端口、电池健康与芯片温度均以普通用户身份只读采集，无需任何额外权限。"
    }
    var onboardingPermReady: String { en ? "Ready" : "已就绪" }
    var onboardingPermHelperTitle: String { en ? "Charging Control Helper (pharos-battd)" : "充电控制特权守护（pharos-battd）" }
    var onboardingPermHelperDesc: String {
        en ? "Only needed for a charge limit. Installed once via the macOS administrator prompt; talks over a local socket only. Installing does not change charging."
           : "仅在启用充电上限时需要。通过 macOS 原生管理员密码框一次性安装，仅本地通信。安装本身不会改变充电行为。"
    }
    var onboardingPermHelperInstall: String { en ? "Install Component" : "安装组件" }
    var onboardingPermHelperInstalling: String { en ? "Installing…" : "正在安装…" }
    var onboardingPermHelperInstalled: String { en ? "Installed" : "已安装就绪" }
    var onboardingPermHelperUnsupported: String { en ? "Not supported on this Mac" : "当前硬件不支持" }
    var onboardingPermFDATitle: String { en ? "Full Disk Access (Optional)" : "完全磁盘访问（可选）" }
    var onboardingPermFDADesc: String {
        en ? "Does not affect power or monitoring. Only used to scan Safari and protected system caches during cleanup."
           : "不影响电源与监控功能，仅用于在清理时扫描 Safari 与受保护的系统缓存。"
    }
    var onboardingPermFDAGranted: String { en ? "Granted" : "已授权" }
    var onboardingPermOpenSettings: String { en ? "Open System Settings" : "打开系统设置" }

    // Step 04 — Preferences
    var onboardingPrefsTitle: String { en ? "Make Pharos Yours" : "定制基础偏好" }
    var onboardingPrefsSubtitle: String {
        en ? "Nothing is applied until you continue. You can change all of this later in Settings."
           : "点击继续前不会生效，之后也可随时在设置中修改。"
    }
    var onboardingPrefsChargingTitle: String { en ? "Charging Management" : "充电管理方式" }
    var onboardingPrefsChargingSystem: String { en ? "macOS Default (No Changes)" : "macOS 系统默认（不干预）" }
    var onboardingPrefsChargingLimit: String { en ? "Pharos Charge Limit" : "Pharos 充电上限保护" }
    var onboardingPrefsLimitRecommended: String { en ? "80% (Recommended)" : "80%（日常推荐）" }
    var onboardingPrefsPersistentGuard: String { en ? "Keep guarding when lid is closed or in background" : "合盖与后台持续守护" }
    var onboardingPrefsLimitSafetyNote: String {
        en ? "At the limit, charging pauses and the adapter powers your Mac directly — it never forces a discharge. If the helper is not installed, you will be asked for an administrator password when you continue."
           : "达到上限后仅暂停充电、改由适配器直通供电，绝不强制断电放电；若守护组件未安装，点击继续时将请求管理员确认。"
    }
    var onboardingPrefsPinBattery: String { en ? "Show Battery card in the menu bar popover" : "在菜单栏弹窗展示「电池与充电」卡片" }
    var onboardingPrefsPinBatteryDesc: String {
        en ? "Click the menu bar icon to see limit status and a Charge to Full button."
           : "开启后点击菜单栏图标即可查看限充状态与「立即充满」按钮。"
    }
    var onboardingPrefsMenuBarText: String { en ? "Next to the menu bar icon" : "菜单栏图标旁显示" }
    var onboardingPrefsLaunchAtLogin: String { en ? "Launch at login" : "登录时自动启动" }
    var onboardingInstallCancelledFallback: String {
        en ? "Helper was not installed, so charging stays with macOS. You can enable the limit later in Battery."
           : "守护组件未安装，充电仍由 macOS 管理。之后可在「电池」页随时开启限充。"
    }

    // Step 05 — Menu bar
    var onboardingMenuBarTitle: String { en ? "Always Within Reach" : "常驻菜单栏" }
    var onboardingMenuBarSubtitle: String {
        en ? "Pharos lives in your menu bar. Click the icon any time for a quick look."
           : "Pharos 常驻在菜单栏，随时点击图标即可快速查看。"
    }
    var onboardingMenuDemoSample: String { en ? "Sample data" : "示例数据" }
    var onboardingMenuBarClickHint: String { en ? "Click the icon to try it" : "点击图标试试" }
    var onboardingMenuBarTipRing: String {
        en ? "The ring color shows memory pressure at a glance: green is fine, orange is busy, red needs attention."
           : "图标圆环颜色一眼看出内存压力：绿色正常、橙色繁忙、红色需关注。"
    }
    var onboardingMenuBarTipBackground: String {
        en ? "Closing the main window keeps Pharos running quietly in the menu bar with low power use."
           : "关闭主窗口后，Pharos 会以低功耗在菜单栏后台常驻。"
    }
    var onboardingMenuBarTipFull: String {
        en ? "Need 100% for a trip? Use Charge to Full Now in the Battery card."
           : "出门需要满电？在电池卡片里点「立即充满电」即可。"
    }

    // Step 06 — Completion
    var onboardingDoneTitle: String { en ? "You're All Set" : "准备就绪" }
    var onboardingDoneSubtitle: String { en ? "Here is what is active right now." : "以下是当前真实生效的配置。" }
    var onboardingDonePowerRow: String { en ? "Power Policy" : "电源策略" }
    func onboardingDonePowerLimit(_ limit: Int) -> String {
        en ? "Pharos Charge Limit (\(limit)%)" : "Pharos 充电上限保护（\(limit)%）"
    }
    var onboardingDonePowerSystem: String { en ? "macOS Default (charging unchanged)" : "macOS 系统默认（未改动硬件充电）" }
    var onboardingDoneHelperRow: String { en ? "Helper" : "守护进程" }
    var onboardingDoneHelperRunning: String { en ? "pharos-battd running" : "pharos-battd 运行中" }
    var onboardingDoneHelperNotInstalled: String { en ? "Not installed (on demand)" : "未安装（按需启用）" }
    var onboardingDoneMenuBarRow: String { en ? "Menu Bar" : "菜单栏" }
    var onboardingDoneLaunchRow: String { en ? "Launch at Login" : "登录自启" }
    var onboardingOn: String { en ? "On" : "开启" }
    var onboardingOff: String { en ? "Off" : "关闭" }
    var onboardingDoneReplayHint: String {
        en ? "You can replay this guide any time from Main Window → Settings → Quick Actions."
           : "可随时在「主窗口 → 设置 → 快捷操作」中重新打开引导。"
    }
    var onboardingReplay: String { en ? "Replay Onboarding" : "重新查看引导" }

    // MARK: - Ambient Rail Localization
    var ambientPortsIdle: String { en ? "Idle" : "端口空闲" }
    var ambientSafeLocal: String { en ? "Safe Local" : "无公网开放" }
    var ambientNoActiveDevPorts: String { en ? "No active web dev ports" : "未检测到常见 Web 调试端口" }
    var ambientTopConsuming: String { en ? "Top:" : "主要消耗:" }
    var ambientSampling: String { en ? "Sampling…" : "采样中…" }
    var ambientUsedTotal: String { en ? "Used / Total" : "已用 / 总量" }
    var ambientPeakSensor: String { en ? "Peak Sensor" : "最高芯片温度" }
    var ambientPowerDraw: String { en ? "Power Draw" : "实时整机功耗" }
    var ambientHealthCycles: String { en ? "Health / Cycles" : "健康度 / 循环" }
    var ambientOnBattery: String { en ? "On Battery" : "放电运行中" }
    var ambientFanHelperNotInstalled: String { en ? "Fan helper not installed" : "风扇控制服务未安装" }
    var ambientSetupAction: String { en ? "Setup" : "前往配置" }
    var ambientTotalCaches: String { en ? "Total Caches" : "总依赖缓存" }
    var ambientGlobalClis: String { en ? "Global CLIs" : "全局 CLI 工具" }
    var ambientNoRemoteDebuggingPorts: String { en ? "No remote debugging ports" : "未绑定 --remote-debugging-port" }
    var ambientInstancesAndHelpers: String { en ? "Instances & Helpers" : "实例与渲染进程" }
    func ambientAgentTrackingBanner(_ dbs: Int) -> String {
        en ? "Tracking \(dbs) agent databases · 100% read-only" : "检测到 \(dbs) 个编辑器库 · 100% 只读解析中"
    }
    var ambientLargeSessionWarning: String {
        en ? "Large sessions may cause editor latency" : "超大会话可能导致编辑器补全延迟与高额费用"
    }
    var ambientTotalDatabases: String { en ? "Total Databases" : "总数据库数" }
    var ambientConversations: String { en ? "Conversations" : "总会话记录" }
    var ambientAllDatabasesIntact: String { en ? "All databases intact" : "数据库状态全部健康" }
    var ambientCleanableItems: String { en ? "Cleanable Items" : "待清理条目" }
    func ambientItemCount(_ n: Int) -> String { en ? "\(n) items" : "\(n) 项" }
    var ambientNoPorts: String { en ? "No Ports" : "无端口" }
    var ambientNativeProcessDesc: String { en ? "Native process (No manifest detected)" : "纯运行时进程 (未检测到项目清单)" }
    var ambientHardwareOverviewDesc: String { en ? "Memory · Disk · Thermals · Battery" : "内存 · 磁盘 · 温度 · 风扇" }
    var ambientActiveOnline: String { en ? "Active" : "在线" }
    var ambientNotReady: String { en ? "Not Ready" : "未就绪" }
    var ambientHotkeyHint: String { en ? "⌥ + P to Toggle" : "快捷键 ⌥ + P 唤醒" }
    var ambientCopied: String { en ? "Copied" : "已复制" }

    // MARK: - In-App Self-Update
    var aboutAndSoftwareUpdates: String { en ? "About & Software Update" : "关于与软件更新" }
    var checkForUpdates: String { en ? "Check for Updates" : "检查更新" }
    var checkingForUpdates: String { en ? "Checking for updates…" : "正在检查更新…" }
    var upToDate: String { en ? "Pharos is up to date" : "当前已是最新版本" }
    var updateAvailable: String { en ? "New version available" : "发现新版本" }
    func updateBannerText(version: String) -> String {
        en ? "v\(version) Ready" : "v\(version) 已就绪"
    }
    var updateAndRestart: String { en ? "Update & Restart" : "立即更新并重启" }
    var manualDownloadDMG: String { en ? "Download DMG" : "手动下载 DMG" }
    var skipThisVersion: String { en ? "Skip this version" : "跳过此版本" }
    var autoCheckUpdates: String { en ? "Automatically check for updates" : "自动检查更新" }
    var autoCheckUpdatesDesc: String {
        en ? "Silently check for new releases in the background" : "在后台静默检查 GitHub 与边缘网关的最新版本"
    }
    var updateDownloading: String { en ? "Downloading update…" : "正在下载更新…" }
    var updateVerifying: String { en ? "Verifying package integrity (SHA-256)…" : "正在校验安装包完整性 (SHA-256)…" }
    var updateInstalling: String { en ? "Installing and preparing to restart…" : "正在安装并准备重启…" }
    var updateHashMismatch: String {
        en ? "Downloaded DMG SHA-256 checksum mismatch" : "安装包 SHA-256 校验和不匹配"
    }
    var updateFailed: String { en ? "Update failed" : "更新失败" }
    var updateRetry: String { en ? "Retry" : "重试" }
    var releaseNotes: String { en ? "Release Notes" : "更新日志" }

    // MARK: - Update UI Badges
    var readyBadge: String { en ? "Ready" : "已就绪" }
    var upToDateBadge: String { en ? "Latest Version" : "最新版" }
    var viewReleaseNotes: String { en ? "View Release Notes" : "查看更新日志" }
}
