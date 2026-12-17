import SwiftUI
import PharosCore

struct MainWindowView: View {
    @EnvironmentObject var store: ProjectStore
    @ObservedObject private var cleanup = CleanupStoreHolder.shared
    @ObservedObject private var workspaces = WorkspaceStore.shared
    @ObservedObject private var agentStore = AgentChatStore.shared
    @ObservedObject private var packageStore = PackageStore.shared
    @ObservedObject private var router = WindowRouter.shared
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var updateStore = UpdateStore.shared
    @ObservedObject private var notifier = Notifier.shared
    @ObservedObject private var battery = BatteryStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("pharos.trafficLightGlassTransparency") private var trafficLightGlassTransparency: Double = 0.75
    @AppStorage("pharos.showInspector") private var showInspector: Bool = true
    @State private var selection: SidebarItem?
    @State private var dismissedUpdateVersion: String? = nil
    @State private var showNotificationCenter = false
    @State private var heavyCacheEvictionTask: Task<Void, Never>? = nil
    /// Entry point from the menu-bar popover (e.g. "Disk Cleanup").
    private let initialSelection: SidebarItem?

    init(initialSelection: SidebarItem? = nil) {
        self.initialSelection = initialSelection
    }

    enum SidebarItem: Hashable {
        case systemMemory
        case diskUsage
        case battery
        case thermals
        case portsOverview
        case diskCleanup
        case browsersAndNetwork
        case agentChats
        case packages
        case favorite(String)
        case project(String)
        case customize
        case settings

        public static let chrome = SidebarItem.browsersAndNetwork
        public static let batteryAndThermals = SidebarItem.battery
    }

    var body: some View {
        GeometryReader { proxy in
            let isWideScreen = proxy.size.width >= 1180
            let isInspectorVisible = isWideScreen && showInspector
            let isSidebarCollapsed = (selection == .portsOverview || selection == nil)
            let sidebarWidth: CGFloat = isSidebarCollapsed ? 72 : 236
            let sidebarRadius: CGFloat = isSidebarCollapsed ? 22 : PharosRadius.card

            ZStack(alignment: .topLeading) {
                HStack(alignment: .top, spacing: 0) {
                    // 1. Single Persistent Floating Sidebar Island (morphs seamlessly 72pt capsule ↔ 236pt island)
                    let islandShape = RoundedRectangle(cornerRadius: sidebarRadius, style: .continuous)
                    sidebarIsland(isWideScreen: isWideScreen, isCollapsed: isSidebarCollapsed)
                        .frame(width: sidebarWidth)
                        .frame(maxHeight: .infinity)
                        .clipShape(islandShape)
                        .background(
                            islandShape
                                .fill(Color.black.opacity(0.045))
                                .offset(y: 1.5)
                        )
                        .background(
                            islandShape
                                .fill(PharosColor.surface)
                        )
                        .overlay(
                            islandShape
                                .strokeBorder(PharosColor.separator.opacity(0.38), lineWidth: 0.5)
                        )
                        .padding(.vertical, 10)
                        .padding(.trailing, isSidebarCollapsed ? 12 : 14)

                    // 2. Detail Canvas (Fluid Flex) with non-intrusive bottom-center floating morphing pill
                    detailView
                        .id(selection)
                        .transition(.asymmetric(insertion: .opacity, removal: .identity))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .overlay(alignment: .bottom) {
                            FloatingNotificationPillOverlay(
                                selection: $selection,
                                dismissedUpdateVersion: $dismissedUpdateVersion
                            )
                            .padding(.bottom, 10)
                        }
                        .overlay(alignment: .topTrailing) {
                            if isWideScreen && !showInspector {
                                Button {
                                    withAnimation(.easeInOut(duration: 0.22)) {
                                        showInspector = true
                                    }
                                } label: {
                                    Image(systemName: "sidebar.trailing")
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(PharosColor.textSecondary)
                                        .frame(width: 28, height: 28)
                                        .background(Circle().fill(PharosColor.surface))
                                        .overlay(Circle().strokeBorder(PharosColor.separator.opacity(0.4), lineWidth: 0.5))
                                }
                                .buttonStyle(.plain)
                                .help(l10n.toggleInspector)
                                .padding(.top, 24)
                                .padding(.trailing, 14)
                                .transition(.opacity)
                            }
                        }

                    // 3. Floating Bento Context Rail (260pt，三维安全隔离区)
                    if isInspectorVisible {
                        PharosInspectorIsland(selection: selection) {
                            withAnimation(.easeInOut(duration: 0.22)) {
                                showInspector = false
                            }
                        }
                        .padding(.vertical, 10)
                        .padding(.leading, 16) // 16pt 中间与右卡片安全区 (Center-to-Right Safe Gutter)
                        .transition(.opacity)
                    }
                }
                .animation(
                    reduceMotion ? nil : .timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.28),
                    value: selection
                )
                .allowsHitTesting(router.browserTicketModal == nil)

                // 4. Bento Floating Notification Center Drawer (no arrowed popover; glides out next to sidebar header)
                if showNotificationCenter {
                    Color.black.opacity(0.001)
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                showNotificationCenter = false
                            }
                        }

                    BentoNotificationCenterDrawer(
                        onSelectTarget: { item in
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                showNotificationCenter = false
                                selection = item
                            }
                        },
                        onOpenSettings: {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                showNotificationCenter = false
                                selection = .settings
                            }
                        },
                        onClose: {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                showNotificationCenter = false
                            }
                        }
                    )
                    .padding(.leading, isSidebarCollapsed ? 86 : 250)
                    .padding(.top, 14)
                    .transition(
                        .asymmetric(
                            insertion: .scale(scale: 0.94, anchor: .topLeading).combined(with: .opacity),
                            removal: .scale(scale: 0.96, anchor: .topLeading).combined(with: .opacity)
                        )
                    )
                    .zIndex(20)
                }
            }
            .animation(.spring(response: 0.32, dampingFraction: 0.84), value: showNotificationCenter)
            .padding(.horizontal, 10)
            .frame(width: proxy.size.width, height: proxy.size.height)
            .overlay {
                if let presentation = router.browserTicketModal {
                    BrowserTicketModalOverlay(
                        presentation: presentation,
                        sourcePoint: router.browserTicketSourcePoint,
                        windowSize: proxy.size
                    )
                    .id(presentation.id)
                }
            }
        }
        .background(PharosColor.windowGradient)
        .ignoresSafeArea()
        .frame(minWidth: 940, minHeight: 620)
        .onAppear {
            store.viewAppeared()
            if selection == nil { selection = initialSelection ?? .portsOverview }
        }
        .onDisappear {
            heavyCacheEvictionTask?.cancel()
            heavyCacheEvictionTask = nil
            store.viewDisappeared()
        }
        .onChange(of: selection) { _, currentSelection in
            heavyCacheEvictionTask?.cancel()
            heavyCacheEvictionTask = Task { @MainActor in
                try? await Task.sleep(for: .seconds(30))
                guard !Task.isCancelled else { return }
                if currentSelection != .agentChats,
                   !agentStore.isScanning,
                   agentStore.optimizingEntry == nil,
                   agentStore.relocatingEntry == nil {
                    agentStore.releaseHeavyCache()
                }
                if currentSelection != .packages, !packageStore.isScanning {
                    packageStore.releaseHeavyCache()
                }
                if currentSelection != .diskCleanup, !cleanup.isBusy {
                    cleanup.releaseHeavyCache()
                }
            }
        }
        .onChange(of: router.request) { _, request in
            guard let request else { return }
            selection = request
            router.request = nil
        }
        .onChange(of: store.lastScan) { _, _ in
            workspaces.recordPorts(workspaces.running(in: store.projects))
        }
    }

    private func sidebarIsland(isWideScreen: Bool, isCollapsed: Bool) -> some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                sidebarContentList(isCollapsed: isCollapsed)
                    .pharosHiddenScroller()
            }
            .overlay(alignment: .top) {
                TunableFrostedHeader(transparency: trafficLightGlassTransparency)
                    .frame(height: 40)
                    .allowsHitTesting(false)
            }
            .overlay(alignment: .topTrailing) {
                SidebarNotificationBellPill(isPresented: $showNotificationCenter)
                    .fixedSize()
                    .padding(.top, 9)
                    .padding(.trailing, 10)
                    .opacity(isCollapsed ? 0 : 1)
                    .animation(
                        reduceMotion ? nil : (isCollapsed ? .easeOut(duration: 0.10) : .easeOut(duration: 0.18).delay(0.06)),
                        value: isCollapsed
                    )
                    .allowsHitTesting(!isCollapsed)
            }

            sidebarBottomIsland(isWideScreen: isWideScreen, isCollapsed: isCollapsed)
        }
    }

    private func sidebarContentList(isCollapsed: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            // Top: Dashboard Hero Item
            PharosSidebarRow(
                icon: "square.grid.2x2",
                title: l10n.dashboard,
                badge: store.totalPorts > 0 ? "\(store.totalPorts)" : nil,
                isSelected: selection == .portsOverview || selection == nil,
                isCollapsed: isCollapsed
            ) {
                selection = .portsOverview
            }

            PharosListDivider()
                .padding(.vertical, 4)
                .padding(.horizontal, 10)

            // Group 1: 系统与硬件 (System & Hardware)
            PharosSidebarSectionHeader(title: l10n.systemAndHardware, isCollapsed: isCollapsed)
                .padding(.horizontal, 10)
                .padding(.top, 4)
                .padding(.bottom, 2)

            let memoryAlert = notifier.activeInAppAlerts.first(where: { $0.id == "memory" || $0.id == "bloat" })
            let memoryAlertColor: Color? = memoryAlert.map { $0.level == .critical ? PharosColor.error : PharosColor.warning }

            PharosSidebarRow(
                icon: "memorychip",
                title: l10n.systemMemory,
                badge: store.system.map { "\(Int(($0.usedFraction * 100).rounded()))%" },
                badgeIcon: memoryAlert != nil ? (memoryAlert?.level == .critical ? "exclamationmark.octagon.fill" : "exclamationmark.triangle.fill") : nil,
                badgeColor: memoryAlertColor,
                isSelected: selection == .systemMemory,
                isCollapsed: isCollapsed
            ) {
                selection = .systemMemory
            }

            let diskAlert = notifier.activeInAppAlerts.first(where: { $0.id == "disk" })
            let diskAlertColor: Color? = diskAlert.map { $0.level == .critical ? PharosColor.error : PharosColor.warning }

            PharosSidebarRow(
                icon: "internaldrive",
                title: l10n.diskUsage,
                badge: store.volumes.first(where: { $0.kind == .startup }).map { "\(Int(($0.usedFraction * 100).rounded()))%" },
                extraBadge: {
                    let extra = store.volumes.filter { $0.kind == .external || $0.kind == .network }.count
                    return extra > 0 ? "+\(extra)" : nil
                }(),
                badgeIcon: diskAlert != nil ? (diskAlert?.level == .critical ? "exclamationmark.octagon.fill" : "exclamationmark.triangle.fill") : nil,
                badgeColor: diskAlertColor,
                isSelected: selection == .diskUsage,
                isCollapsed: isCollapsed
            ) {
                selection = .diskUsage
            }

            // Row 3: 电池与充电
            if battery.reading.hasBattery {
                let r = battery.reading
                let isHolding = battery.isHolding || (!r.isCharging && r.powerSource == .acPower && r.currentPercent < 100)
                let badgeText: String = {
                    if isHolding && battery.targetLimit > 0 {
                        return "\(battery.targetLimit)%"
                    }
                    return "\(r.currentPercent)%"
                }()
                let badgeIcon: String? = {
                    if isHolding {
                        return "powerplug.fill"
                    } else if r.isCharging {
                        return "bolt.fill"
                    } else if r.currentPercent <= 20 {
                        return "exclamationmark.triangle.fill"
                    }
                    return nil
                }()
                let badgeColor: Color? = {
                    if isHolding {
                        return .teal
                    } else if r.isCharging {
                        return .green
                    } else if r.currentPercent <= 20 {
                        return PharosColor.warning
                    }
                    return nil
                }()

                PharosSidebarRow(
                    icon: "battery.100.bolt",
                    title: l10n.batteryTitle,
                    badge: badgeText,
                    badgeIcon: badgeIcon,
                    badgeColor: badgeColor,
                    isSelected: selection == .battery,
                    isCollapsed: isCollapsed
                ) {
                    selection = .battery
                }
            }

            // Row 4: 风扇与温度
            let thermals = store.thermals
            let thermalAlert = notifier.activeInAppAlerts.first(where: { $0.id == "thermal" })
            let chipTemp = thermals?.peakChipTemperature
            let isThermalAlert = (thermalAlert != nil) || ((chipTemp ?? 0) >= notifier.thermalThreshold)
            let criticalTemp = max(95.0, notifier.thermalThreshold + 5.0)
            let thermalBadgeColor: Color? = {
                if let temp = chipTemp {
                    if isThermalAlert {
                        return (thermalAlert?.level == .critical || temp >= criticalTemp) ? PharosColor.error : PharosColor.warning
                    } else if temp >= max(70.0, notifier.thermalThreshold - 5.0) {
                        return ThermalStyle.color(temp)
                    }
                }
                return nil
            }()
            let thermalBadgeIcon: String? = {
                if let temp = chipTemp, isThermalAlert {
                    return temp >= criticalTemp ? "flame.fill" : "thermometer.sun.fill"
                }
                return nil
            }()

            PharosSidebarRow(
                icon: "fanblades",
                title: l10n.thermalTitle,
                badge: chipTemp.map { ThermalStyle.temp($0) },
                badgeIcon: thermalBadgeIcon,
                badgeColor: thermalBadgeColor,
                isSelected: selection == .thermals,
                isCollapsed: isCollapsed
            ) {
                selection = .thermals
            }

            // Group 2: 环境与运行时 (Runtime & Services)
            PharosSidebarSectionHeader(title: l10n.runtimeAndServices, isCollapsed: isCollapsed)
                .padding(.horizontal, 10)
                .padding(.top, 6)
                .padding(.bottom, 2)

            PharosSidebarRow(
                icon: "shippingbox",
                title: l10n.packagesTitle,
                badge: packageStore.globalCliCount > 0 ? "\(packageStore.globalCliCount)" : nil,
                isSelected: selection == .packages,
                isCollapsed: isCollapsed
            ) {
                selection = .packages
            }

            PharosSidebarRow(
                icon: "network",
                title: l10n.browsersAndNetwork,
                badge: {
                    let browserCount = store.chrome.filter { ChromeStore.shared.isVisible($0.config.browser) }.count
                    return browserCount > 0 ? "\(browserCount)" : nil
                }(),
                isSelected: selection == .browsersAndNetwork,
                isCollapsed: isCollapsed
            ) {
                selection = .browsersAndNetwork
            }

            PharosSidebarRow(
                icon: "bubble.left.and.text.bubble.right",
                title: l10n.agentChats,
                badge: agentStore.totalDatabases > 0 ? "\(agentStore.totalDatabases)" : nil,
                badgeIcon: agentStore.orphanedCount > 0 ? "exclamationmark.triangle.fill" : nil,
                badgeColor: PharosColor.warning,
                isSelected: selection == .agentChats,
                isCollapsed: isCollapsed
            ) {
                selection = .agentChats
            }

            // Group 3: 系统维护 (Maintenance)
            PharosSidebarSectionHeader(title: l10n.systemMaintenance, isCollapsed: isCollapsed)
                .padding(.horizontal, 10)
                .padding(.top, 6)
                .padding(.bottom, 2)

            PharosSidebarRow(
                icon: "trash",
                title: l10n.diskCleanup,
                badge: cleanup.totalBytes > 0 ? ByteFormat.short(cleanup.totalBytes) : nil,
                badgeIcon: diskAlert != nil ? (diskAlert?.level == .critical ? "exclamationmark.octagon.fill" : "exclamationmark.triangle.fill") : nil,
                badgeColor: diskAlertColor,
                isSelected: selection == .diskCleanup,
                isCollapsed: isCollapsed
            ) {
                selection = .diskCleanup
            }

            PharosSidebarRow(
                icon: "slider.horizontal.3",
                title: l10n.customizeTitle,
                isSelected: selection == .customize,
                isCollapsed: isCollapsed
            ) {
                selection = .customize
            }

            // Groups 4 & 5 live directly on Dashboard; show them smoothly when expanded on other pages.
            if !isCollapsed {
                // Group 4: 常用项目 (Favorites)
                if !workspaces.favorites.isEmpty {
                    PharosSidebarSectionHeader(title: l10n.favorites) {
                        Button {
                            if let id = workspaces.addFolder() { selection = .favorite(id) }
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 11, weight: .medium))
                        }
                        .buttonStyle(.borderless)
                        .help(l10n.addWorkspace)
                    }
                    .padding(.horizontal, 10)
                    .padding(.top, 6)
                    .padding(.bottom, 2)

                    ForEach(workspaces.statuses(store.projects), id: \.favorite.id) { s in
                        FavoriteSidebarRow(
                            status: s,
                            isSelected: selection == .favorite(s.favorite.id)
                        ) {
                            selection = .favorite(s.favorite.id)
                        }
                        .contextMenu {
                            Button(l10n.openInTerminal) { workspaces.openInTerminal(s.favorite) }
                                .disabled(s.favorite.command.isEmpty)
                            Button(l10n.revealInFinder) { workspaces.revealInFinder(s.favorite) }
                            Divider()
                            Button(l10n.removeFavorite) { workspaces.unpin(id: s.favorite.id) }
                        }
                    }
                }

                // Group 5: 运行中进程 (Running Projects)
                if !store.projects.isEmpty {
                    PharosSidebarSectionHeader(title: l10n.runningProjects)
                        .padding(.horizontal, 10)
                        .padding(.top, 6)
                        .padding(.bottom, 2)

                    ForEach(store.projects) { project in
                        ProjectSidebarRow(
                            project: project,
                            isPinned: workspaces.isPinned(project),
                            isSelected: selection == .project(project.id)
                        ) {
                            selection = .project(project.id)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.top, 38)
        .padding(.bottom, 12)
    }

    private var detailView: some View {
        Group {
            switch selection {
            case .systemMemory:
                SystemMemoryView()
            case .diskUsage:
                DiskUsageView()
            case .battery:
                BatteryControlView()
            case .thermals:
                ThermalView()
            case .portsOverview:
                PortsOverviewView(
                    onSelect: { selection = .project($0.id) },
                    onSelectFavorite: { selection = .favorite($0.id) },
                    onOpenSystemMemory: { selection = .systemMemory },
                    onOpenThermals: { selection = .thermals }
                )
            case .favorite(let id):
                FavoriteDetailView(favoriteId: id) { selection = .portsOverview }
            case .diskCleanup:
                CleanupView()
            case .browsersAndNetwork:
                BrowserNetworkView()
            case .agentChats:
                AgentChatView()
            case .packages:
                PackageView()
            case .project(let id):
                if let project = store.project(id: id) {
                    ProjectDetailView(project: project)
                } else {
                    ContentUnavailableView(l10n.noProjects, systemImage: "network.slash",
                                           description: Text(l10n.noProjectsDesc))
                }
            case .customize:
                CustomizePopoverView()
            case .settings:
                MainSettingsView()
            case nil:
                if store.projects.isEmpty && store.lastScan != nil {
                    ContentUnavailableView(l10n.noProjects, systemImage: "network.slash",
                                           description: Text(l10n.noProjectsDesc))
                } else {
                    ContentUnavailableView(l10n.selectProject, systemImage: "shippingbox",
                                           description: Text(l10n.selectProjectDesc))
                }
            }
        }
        .buttonStyle(.pharos)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func sidebarBottomIsland(isWideScreen: Bool, isCollapsed: Bool) -> some View {
        ZStack {
            // Collapsed compact circular pair (Bell + Settings): centered in 72pt without changing bar height
            HStack(spacing: 6) {
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        showNotificationCenter.toggle()
                    }
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: notifier.activeInAppAlerts.isEmpty ? "bell" : "bell.badge.fill")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(showNotificationCenter ? PharosColor.accent : PharosColor.textSecondary)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(showNotificationCenter ? PharosColor.accent.opacity(0.14) : PharosColor.fill))
                            .overlay(Circle().stroke(showNotificationCenter ? PharosColor.accent.opacity(0.4) : PharosColor.separator.opacity(0.35), lineWidth: 0.5))

                        if !notifier.activeInAppAlerts.isEmpty {
                            Circle()
                                .fill(PharosColor.amber)
                                .frame(width: 6, height: 6)
                                .offset(x: 1, y: 1)
                        }
                    }
                }
                .buttonStyle(.plain)
                .help(l10n.notificationCenterTitle)

                Button {
                    selection = .settings
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "gearshape")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(selection == .settings ? PharosColor.accent : PharosColor.textSecondary)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(selection == .settings ? PharosColor.accent.opacity(0.14) : PharosColor.fill))
                            .overlay(Circle().stroke(selection == .settings ? PharosColor.accent.opacity(0.4) : PharosColor.separator.opacity(0.35), lineWidth: 0.5))

                        if updateStore.availableManifest != nil {
                            Circle()
                                .fill(PharosColor.amber)
                                .frame(width: 6, height: 6)
                                .offset(x: 1, y: 1)
                        }
                    }
                }
                .buttonStyle(.plain)
                .help(l10n.settings)
            }
            .fixedSize()
            .opacity(isCollapsed ? 1 : 0)
            .animation(
                reduceMotion ? nil : (isCollapsed ? .easeOut(duration: 0.18).delay(0.08) : .easeOut(duration: 0.10)),
                value: isCollapsed
            )
            .allowsHitTesting(isCollapsed)

            // Expanded full bottom control bar (fixed internal layout so text never wraps mid-morph)
            HStack(spacing: PharosSpacing.s) {
                Button {
                    Task { await store.refresh() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(PharosColor.textSecondary)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(PharosColor.fill))
                        .overlay(Circle().stroke(PharosColor.separator.opacity(0.35), lineWidth: 0.5))
                }
                .buttonStyle(.plain)
                .help(l10n.refreshNow)

                Button {
                    selection = .settings
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "gearshape")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(selection == .settings ? PharosColor.accent : PharosColor.textSecondary)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(selection == .settings ? PharosColor.accent.opacity(0.14) : PharosColor.fill))
                            .overlay(Circle().stroke(selection == .settings ? PharosColor.accent.opacity(0.4) : PharosColor.separator.opacity(0.35), lineWidth: 0.5))

                        if updateStore.availableManifest != nil {
                            Circle()
                                .fill(PharosColor.amber)
                                .frame(width: 7, height: 7)
                                .offset(x: 1, y: 1)
                        }
                    }
                }
                .buttonStyle(.plain)
                .help(l10n.settings)

                if isWideScreen {
                    Button {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            showInspector.toggle()
                        }
                    } label: {
                        Image(systemName: "sidebar.trailing")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(showInspector ? PharosColor.accent : PharosColor.textSecondary)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(showInspector ? PharosColor.accent.opacity(0.14) : PharosColor.fill))
                            .overlay(Circle().stroke(showInspector ? PharosColor.accent.opacity(0.4) : PharosColor.separator.opacity(0.35), lineWidth: 0.5))
                    }
                    .buttonStyle(.plain)
                    .help(l10n.toggleInspector)
                }

                Spacer(minLength: 4)

                Button {
                    Task { await store.refresh() }
                } label: {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(store.projects.isEmpty ? Color.secondary.opacity(0.4) : Color.green)
                            .frame(width: 6, height: 6)
                        Text(store.projects.isEmpty
                             ? l10n.notRunning
                             : "\(store.projects.count) \(l10n.projects)")
                            .font(PharosFont.captionDigits)
                            .fontWeight(.medium)
                            .foregroundStyle(PharosColor.textPrimary)
                            .lineLimit(1)
                            .fixedSize()
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 32)
                    .background(
                        Capsule(style: .continuous)
                            .fill(store.projects.isEmpty ? PharosColor.fill : Color.green.opacity(0.14))
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(store.projects.isEmpty ? PharosColor.separator.opacity(0.3) : Color.green.opacity(0.35), lineWidth: 0.5)
                    )
                }
                .buttonStyle(.plain)
                .help(l10n.summary(projects: store.projects.count, memory: ByteFormat.short(store.totalMemory)))
            }
            .frame(width: 212)
            .opacity(isCollapsed ? 0 : 1)
            .animation(
                reduceMotion ? nil : (isCollapsed ? .easeOut(duration: 0.10) : .easeOut(duration: 0.18).delay(0.06)),
                value: isCollapsed
            )
            .allowsHitTesting(!isCollapsed)
        }
        .padding(.top, PharosSpacing.s)
        .padding(.bottom, PharosSpacing.s + 4)
        .frame(maxWidth: .infinity)
        .frame(height: 52)
        .clipped()
        .background(
            VStack(spacing: 0) {
                PharosListDivider()
                PharosColor.surface
            }
        )
    }
}

struct ProjectDetailView: View {
    @EnvironmentObject var store: ProjectStore
    @ObservedObject private var l10n = L10n.shared
    let project: Project

    var body: some View {
        PharosPage {
            header
        } content: {
            metricsGrid

            if !project.ports.isEmpty {
                portsSection
            }

            processesSection
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: PharosSpacing.xxs) {
                Text(project.name)
                    .font(PharosFont.pageTitle)
                    .foregroundStyle(PharosColor.textPrimary)
                    .lineLimit(1)
                if let dir = project.directory {
                    Text(dir)
                        .font(PharosFont.technical)
                        .foregroundStyle(PharosColor.textSecondary)
                        .textSelection(.enabled)
                        .lineLimit(1)
                        .truncationMode(.head)
                }
            }
            Spacer()
            HStack(spacing: PharosSpacing.s) {
                PinButton(project: project, large: true)
                if project.directory != nil {
                    Button {
                        store.revealInFinder(project)
                    } label: {
                        Label(l10n.revealInFinder, systemImage: "folder")
                    }
                    .buttonStyle(.pharos)
                    .controlSize(.small)
                }
                StopButton(project: project)
            }
        }
    }

    private var metricsGrid: some View {
        LazyVGrid(columns: [
            GridItem(.flexible(), spacing: PharosSpacing.m),
            GridItem(.flexible(), spacing: PharosSpacing.m),
            GridItem(.flexible(), spacing: PharosSpacing.m)
        ], spacing: PharosSpacing.m) {
            PharosCard {
                PharosMetricValue(
                    title: l10n.memory,
                    value: ByteFormat.short(project.memoryBytes),
                    systemImage: "memorychip"
                )
            }
            PharosCard {
                PharosMetricValue(
                    title: l10n.ports,
                    value: "\(project.ports.count)",
                    systemImage: "point.3.connected.trianglepath.dotted"
                )
            }
            PharosCard {
                PharosMetricValue(
                    title: l10n.processes,
                    value: "\(project.processCount)",
                    systemImage: "cpu"
                )
            }
        }
    }

    private var portsSection: some View {
        PharosSection(title: l10n.ports, systemImage: "point.3.connected.trianglepath.dotted") {
            VStack(spacing: 0) {
                ForEach(project.ports.indices, id: \.self) { index in
                    let port = project.ports[index]
                    if index > 0 {
                        PharosListDivider()
                    }
                    HStack(spacing: PharosSpacing.s) {
                        PortChip(port: port, large: true)
                        Text(port.loopbackOnly ? l10n.localOnly : l10n.allInterfaces)
                            .font(PharosFont.caption)
                            .foregroundStyle(port.loopbackOnly ? PharosColor.textSecondary : PharosColor.warning)
                        Spacer()
                        PharosActionButton(l10n.openInBrowser, systemImage: "safari", role: .standard) {
                            store.openInBrowser(port)
                        }
                        .controlSize(.small)
                    }
                    .padding(.vertical, PharosSpacing.s)
                }
            }
        }
    }

    private var processesSection: some View {
        let rows = project.listeners.map { ($0, true) } + project.helpers.map { ($0, false) }
        return PharosSection(title: l10n.processes, systemImage: "cpu") {
            VStack(spacing: 0) {
                ForEach(rows.indices, id: \.self) { index in
                    let (p, isListener) = rows[index]
                    if index > 0 {
                        PharosListDivider()
                    }
                    HStack(spacing: PharosSpacing.m) {
                        Text(String(p.pid))
                            .font(PharosFont.technical)
                            .foregroundStyle(PharosColor.textSecondary)
                            .frame(width: 56, alignment: .leading)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(p.name)
                                .font(PharosFont.rowLabel)
                            if !p.arguments.isEmpty {
                                Text(p.arguments.joined(separator: " "))
                                    .font(PharosFont.technical)
                                    .foregroundStyle(PharosColor.textTertiary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                    .textSelection(.enabled)
                                    .help(p.arguments.joined(separator: " "))
                            }
                        }
                        Spacer(minLength: PharosSpacing.s)
                        if isListener {
                            PortChips(ports: p.ports)
                                .frame(maxWidth: 160, alignment: .trailing)
                                .fixedSize()
                        } else {
                            Text(l10n.helper)
                                .font(PharosFont.caption)
                                .foregroundStyle(PharosColor.textTertiary)
                        }
                        Text(ByteFormat.short(p.memoryBytes))
                            .font(PharosFont.captionDigits)
                            .fontWeight(.medium)
                            .frame(width: 52, alignment: .trailing)
                    }
                    .padding(.vertical, PharosSpacing.s)
                }
            }
        }
    }
}

/// Lightweight top traffic-light veil over the solid `PharosColor.surface` sidebar.
/// Uses a pure vector gradient instead of `CABackdropLayer` (`NSVisualEffectView`)
/// so `WindowServer` never has to run backdrop sampling passes during Mission Control.
private struct TunableFrostedHeader: View {
    var transparency: Double

    var body: some View {
        let strength = min(1.0, max(0.0, 1.0 - transparency * 0.35))
        LinearGradient(
            stops: [
                .init(color: PharosColor.surface.opacity(0.96 * strength), location: 0.0),
                .init(color: PharosColor.surface.opacity(0.82 * strength), location: 0.65),
                .init(color: PharosColor.surface.opacity(0.35 * strength), location: 0.85),
                .init(color: PharosColor.surface.opacity(0.0), location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

private struct PharosSidebarSectionHeader<Trailing: View>: View {
    let title: String
    var isCollapsed: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewBuilder var trailing: Trailing

    var body: some View {
        // Layout width comes solely from the flexible hairline so collapsed 72pt never overflows;
        // expanded title + trailing sit in an overlay that never affects parent width.
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: 18)
            .overlay(alignment: .center) {
                Rectangle()
                    .fill(PharosColor.separator.opacity(0.32))
                    .frame(height: 0.5)
                    .opacity(isCollapsed ? 1 : 0)
                    .animation(
                        reduceMotion ? nil : (isCollapsed ? .easeOut(duration: 0.16).delay(0.06) : .easeOut(duration: 0.10)),
                        value: isCollapsed
                    )
            }
            .overlay(alignment: .leading) {
                HStack {
                    Text(title)
                        .font(PharosFont.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(PharosColor.textTertiary)
                        .textCase(.none)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 0)
                    trailing
                }
                .opacity(isCollapsed ? 0 : 1)
                .animation(
                    reduceMotion ? nil : (isCollapsed ? .easeOut(duration: 0.10) : .easeOut(duration: 0.18).delay(0.06)),
                    value: isCollapsed
                )
                .allowsHitTesting(!isCollapsed)
            }
            .clipped()
            .padding(.top, PharosSpacing.xs)
    }
}

private extension PharosSidebarSectionHeader where Trailing == EmptyView {
    init(title: String, isCollapsed: Bool = false) {
        self.init(title: title, isCollapsed: isCollapsed) { EmptyView() }
    }
}

private struct PharosSidebarRow: View {
    let icon: String
    let title: String
    var badge: String? = nil
    var extraBadge: String? = nil
    var badgeIcon: String? = nil
    var badgeColor: Color? = nil
    let isSelected: Bool
    var isCollapsed: Bool = false
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    var body: some View {
        let isDark = colorScheme == .dark
        let rowRadius: CGFloat = isCollapsed ? 17 : PharosRadius.control
        let rowShape = RoundedRectangle(cornerRadius: rowRadius, style: .continuous)

        Button(action: action) {
            // Base layout contains ONLY the 24pt icon so collapsed 44pt inner width never overflows;
            // trailing title & badges live in an overlay fixed at x=44pt and are masked cleanly during morph.
            HStack(spacing: 0) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: isSelected && isCollapsed ? .semibold : .regular))
                        .foregroundStyle(isSelected ? (isCollapsed ? PharosColor.textPrimary : PharosColor.accent) : (isHovered ? PharosColor.textPrimary : PharosColor.textSecondary))
                        .frame(width: 24, height: 24, alignment: .center)

                    Circle()
                        .fill(badgeColor ?? PharosColor.warning)
                        .frame(width: 6, height: 6)
                        .overlay(Circle().strokeBorder(PharosColor.surface, lineWidth: 1))
                        .offset(x: 2, y: 0)
                        .opacity(isCollapsed && badgeIcon != nil && badgeColor != nil ? 1 : 0)
                }
                .frame(width: 24, height: 24, alignment: .center)

                Spacer(minLength: 0)
            }
            .padding(.leading, 10)
            .frame(maxWidth: .infinity, minHeight: 34, maxHeight: 34, alignment: .leading)
            .overlay(alignment: .leading) {
                HStack(spacing: PharosSpacing.s) {
                    Text(title)
                        .font(PharosFont.rowLabel)
                        .fontWeight(isSelected ? .semibold : .regular)
                        .foregroundStyle(PharosColor.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    if let badgeIcon {
                        Image(systemName: badgeIcon)
                            .font(.system(size: 10))
                            .foregroundStyle(badgeColor ?? PharosColor.textSecondary)
                    }
                    if let badge {
                        Text(badge)
                            .font(PharosFont.captionDigits)
                            .foregroundStyle(badgeColor ?? PharosColor.textSecondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                Capsule().fill(
                                    isSelected
                                        ? PharosColor.surface
                                        : (badgeColor != nil ? badgeColor!.opacity(0.14) : PharosColor.fill.opacity(0.8))
                                )
                            )
                            .overlay(
                                Capsule().strokeBorder(badgeColor?.opacity(0.35) ?? Color.clear, lineWidth: 0.5)
                            )
                    }
                    if let extraBadge {
                        Text(extraBadge)
                            .font(PharosFont.captionDigits)
                            .foregroundStyle(PharosColor.textSecondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(
                                Capsule().fill(isSelected ? PharosColor.surface : PharosColor.fill.opacity(0.8))
                            )
                    }
                }
                .frame(width: 154, alignment: .leading)
                .padding(.leading, 44)
                .opacity(isCollapsed ? 0 : 1)
                .animation(
                    reduceMotion ? nil : (isCollapsed ? .easeOut(duration: 0.09) : .easeOut(duration: 0.18).delay(0.06)),
                    value: isCollapsed
                )
                .allowsHitTesting(!isCollapsed)
            }
            .clipped()
            .contentShape(rowShape)
            .background(
                rowShape
                    .fill(rowBackground(isDark: isDark))
            )
            .overlay(
                rowShape
                    .strokeBorder(rowBorder(isDark: isDark), lineWidth: isCollapsed && isSelected ? 0.8 : 0.5)
            )
            .shadow(
                color: Color.black.opacity((isCollapsed && isSelected) ? (isDark ? 0.32 : 0.085) : 0.0),
                radius: 4,
                x: 0,
                y: 1.5
            )
        }
        .buttonStyle(.plain)
        .help(isCollapsed ? title : "")
        .accessibilityLabel(title)
        .onHover { isHovered = $0 }
    }

    private func rowBackground(isDark: Bool) -> Color {
        if isSelected {
            if isCollapsed {
                return isDark ? PharosColor.fillPressed : PharosColor.surface
            }
            return PharosColor.fill
        }
        if isHovered {
            return PharosColor.fill.opacity(isCollapsed ? 0.65 : 0.4)
        }
        return Color.clear
    }

    private func rowBorder(isDark: Bool) -> Color {
        if isSelected {
            if isCollapsed {
                return isDark ? Color.white.opacity(0.22) : PharosColor.separator.opacity(0.42)
            }
            return PharosColor.separator.opacity(0.3)
        }
        return Color.clear
    }
}

private struct FavoriteSidebarRow: View {
    @ObservedObject private var l10n = L10n.shared
    let status: FavoriteStatus
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: PharosSpacing.s) {
                RunDot(running: status.isRunning)
                Text(status.favorite.name)
                    .font(PharosFont.rowLabel)
                    .fontWeight(isSelected ? .semibold : .regular)
                    .foregroundStyle(PharosColor.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(status.isRunning
                     ? status.ports.prefix(2).map { ":\($0.port)" }.joined(separator: " ")
                     : l10n.stoppedShort)
                    .font(PharosFont.captionDigits)
                    .foregroundStyle(PharosColor.textSecondary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(
                        Capsule().fill(isSelected ? PharosColor.surface : PharosColor.fill.opacity(0.8))
                    )
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .contentShape(Rectangle())
            .background(
                RoundedRectangle(cornerRadius: PharosRadius.control, style: .continuous)
                    .fill(isSelected
                          ? PharosColor.fill
                          : (isHovered ? PharosColor.fill.opacity(0.4) : Color.clear))
            )
            .overlay(
                RoundedRectangle(cornerRadius: PharosRadius.control, style: .continuous)
                    .stroke(isSelected ? PharosColor.separator.opacity(0.3) : Color.clear, lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

private struct ProjectSidebarRow: View {
    let project: Project
    let isPinned: Bool
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: PharosSpacing.s) {
                Image(systemName: isPinned ? "star.fill" : "play.circle")
                    .font(.system(size: 14))
                    .foregroundStyle(isSelected ? PharosColor.accent : (isPinned ? Color.yellow : PharosColor.textSecondary))
                    .frame(width: 20, alignment: .center)
                Text(project.name)
                    .font(PharosFont.rowLabel)
                    .fontWeight(isSelected ? .semibold : .regular)
                    .foregroundStyle(PharosColor.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(ByteFormat.short(project.memoryBytes))
                    .font(PharosFont.captionDigits)
                    .foregroundStyle(PharosColor.textSecondary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(
                        Capsule().fill(isSelected ? PharosColor.surface : PharosColor.fill.opacity(0.8))
                    )
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .contentShape(Rectangle())
            .background(
                RoundedRectangle(cornerRadius: PharosRadius.control, style: .continuous)
                    .fill(isSelected
                          ? PharosColor.fill
                          : (isHovered ? PharosColor.fill.opacity(0.4) : Color.clear))
            )
            .overlay(
                RoundedRectangle(cornerRadius: PharosRadius.control, style: .continuous)
                    .stroke(isSelected ? PharosColor.separator.opacity(0.3) : Color.clear, lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

