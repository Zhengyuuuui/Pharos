import SwiftUI
import PharosCore

/// Upstream signal trunk for Clash / Mihomo daemon.
/// Renders as a matte obsidian console strip when live (and quiet recessed stone when offline),
/// showing core identity, port/TUN telemetry, real-time throughput, and quick actions without nested cards.
struct ClashDashboardSection: View {
    @ObservedObject private var clash = ClashStore.shared
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var showConfigSheet = false

    var body: some View {
        let snap = clash.snapshot
        let isOnline = snap.isRunning
        let shape = RoundedRectangle(cornerRadius: PharosRadius.card, style: .continuous)

        let bg: Color = {
            if isOnline {
                return scheme == .dark
                    ? Color(red: 0.145, green: 0.168, blue: 0.198)
                    : Color(red: 0.206, green: 0.284, blue: 0.362)
            }
            return scheme == .dark
                ? Color(red: 0.155, green: 0.160, blue: 0.168)
                : Color(red: 0.918, green: 0.928, blue: 0.942)
        }()
        let usesLightInk = isOnline || scheme == .dark
        let primaryText: Color = usesLightInk ? Color.white.opacity(0.96) : PharosColor.textPrimary
        let secondaryText: Color = usesLightInk ? Color.white.opacity(0.62) : PharosColor.textSecondary
        let tertiaryText: Color = usesLightInk ? Color.white.opacity(0.42) : PharosColor.textTertiary
        let buttonFill: Color = usesLightInk ? Color.white.opacity(0.12) : Color.black.opacity(0.055)
        let borderColor: Color = usesLightInk
            ? Color.white.opacity(scheme == .dark ? 0.14 : 0.08)
            : PharosColor.separator.opacity(contrast == .increased ? 0.85 : 0.30)

        VStack(alignment: .leading, spacing: PharosSpacing.s) {
            HStack(alignment: .center, spacing: PharosSpacing.m) {
                // Live signal anchor dot
                Circle()
                    .fill(isOnline ? PharosColor.success : tertiaryText)
                    .frame(width: 7, height: 7)
                    .shadow(color: isOnline ? PharosColor.success.opacity(0.55) : .clear, radius: 4)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(coreTitle(snap))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(primaryText)
                            .lineLimit(1)

                        if clash.isManualMode {
                            Text(l10n.clashManualModeBadge)
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundStyle(secondaryText)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(Capsule(style: .continuous).fill(buttonFill))
                        }
                    }

                    if isOnline {
                        Text(onlineTelemetry(snap))
                            .font(.system(size: 11).monospacedDigit())
                            .foregroundStyle(secondaryText)
                            .lineLimit(1)
                    } else {
                        Text(l10n.clashClientStoppedHint)
                            .font(.system(size: 11))
                            .foregroundStyle(tertiaryText)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }

                Spacer(minLength: PharosSpacing.s)

                if isOnline {
                    HStack(spacing: 12) {
                        HStack(spacing: 3) {
                            Text("↑")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(tertiaryText)
                            Text("\(ByteFormat.short(snap.uploadBytesPerSec))/s")
                                .font(.system(size: 11.5, weight: .medium, design: .monospaced).monospacedDigit())
                                .foregroundStyle(secondaryText)
                        }
                        HStack(spacing: 3) {
                            Text("↓")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(primaryText)
                            Text("\(ByteFormat.short(snap.downloadBytesPerSec))/s")
                                .font(.system(size: 11.5, weight: .semibold, design: .monospaced).monospacedDigit())
                                .foregroundStyle(primaryText)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(0.08))
                    )
                    .fixedSize()
                }

                HStack(spacing: 6) {
                    if isOnline {
                        Button {
                            Task { await clash.refreshNodes() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(primaryText.opacity(0.88))
                                .frame(width: 26, height: 26)
                                .background(Circle().fill(buttonFill))
                        }
                        .buttonStyle(.plain)
                        .disabled(clash.isOperating)
                        .help(l10n.clashRefreshNodes)
                    }

                    Button {
                        showConfigSheet = true
                    } label: {
                        Text(l10n.clashConfigCore)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(primaryText.opacity(0.92))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule(style: .continuous).fill(buttonFill))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, PharosSpacing.l)
            .padding(.vertical, PharosSpacing.m + 1)
            .background(shape.fill(bg))
            .overlay(shape.strokeBorder(borderColor, lineWidth: 0.5))
            .background(
                shape
                    .fill(scheme == .dark ? Color.clear : Color.black.opacity(isOnline ? 0.09 : 0.025))
                    .offset(y: isOnline ? 2 : 1)
            )

            // Banners (only shown when active)
            if let note = clash.notificationBanner {
                PharosBanner(kind: .info, text: note) {
                    PharosCloseButton(help: l10n.dismiss) { clash.notificationBanner = nil }
                }
                .task(id: note) {
                    try? await Task.sleep(for: .seconds(3))
                    clash.notificationBanner = nil
                }
            }
            if let err = clash.errorMessage {
                PharosBanner(kind: .error, text: err) {
                    PharosCloseButton(help: l10n.dismiss) { clash.errorMessage = nil }
                }
            }
        }
        .sheet(isPresented: $showConfigSheet) {
            ClashConfigSheet(isPresented: $showConfigSheet)
        }
        .onAppear {
            clash.viewAppeared()
        }
        .onDisappear {
            clash.viewDisappeared()
        }
    }

    private func coreTitle(_ snap: ClashStatusSnapshot) -> String {
        if clash.isManualMode { return clash.manualClientName }
        if let kind = snap.clientKind { return kind.rawValue }
        return snap.isRunning ? "Mihomo Core" : l10n.clashCoreOffline
    }

    private func onlineTelemetry(_ snap: ClashStatusSnapshot) -> String {
        var parts: [String] = [
            l10n.clashNodesCount(clash.nodes.count),
            ":\(snap.mixedPort)"
        ]
        if snap.isTunEnabled {
            parts.append("TUN")
        }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Core Configuration Modal Sheet

private struct ClashConfigSheet: View {
    @Binding var isPresented: Bool
    @ObservedObject private var clash = ClashStore.shared
    @ObservedObject private var l10n = L10n.shared

    @State private var isManual: Bool = false
    @State private var endpoint: String = ""
    @State private var secret: String = ""
    @State private var isSecretVisible: Bool = false
    @State private var mixedPortStr: String = ""
    @State private var clientName: String = ""
    @State private var configPath: String = ""

    @State private var isTesting = false
    @State private var testResult: (success: Bool, message: String)? = nil

    var body: some View {
        VStack(spacing: PharosSpacing.m) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(l10n.clashConfigTitle)
                        .font(PharosFont.sectionTitle)
                    Text(l10n.clashConfigSubtitle)
                        .font(PharosFont.caption)
                        .foregroundStyle(PharosColor.textSecondary)
                }
                Spacer()
                PharosCloseButton(help: l10n.dismiss) {
                    isPresented = false
                }
            }
            .padding(.bottom, 2)

            Picker("", selection: $isManual) {
                Text(l10n.clashModeAuto).tag(false)
                Text(l10n.clashModeManual).tag(true)
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            if !isManual {
                VStack(alignment: .leading, spacing: 10) {
                    Text(l10n.clashAutoDetectHint)
                        .font(PharosFont.caption)
                        .foregroundStyle(PharosColor.textSecondary)
                        .lineSpacing(3)
                        .padding(PharosSpacing.m)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: PharosRadius.control, style: .continuous)
                                .fill(PharosColor.fill)
                        )

                    if let ep = clash.endpoint {
                        HStack(spacing: 6) {
                            Text(l10n.clashEndpointLabel + ":")
                                .font(PharosFont.caption)
                                .foregroundStyle(PharosColor.textTertiary)
                            Text(ep.displayString)
                                .font(PharosFont.captionDigits)
                                .foregroundStyle(PharosColor.textPrimary)
                        }
                        .padding(.horizontal, 4)
                    }
                }
                .padding(.vertical, 6)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(l10n.clashEndpointLabel)
                            .font(PharosFont.caption)
                            .foregroundStyle(PharosColor.textSecondary)
                        TextField(l10n.clashEndpointPlaceholder, text: $endpoint)
                            .textFieldStyle(.roundedBorder)
                            .font(PharosFont.rowLabel)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(l10n.clashSecretLabel)
                            .font(PharosFont.caption)
                            .foregroundStyle(PharosColor.textSecondary)
                        HStack(spacing: 6) {
                            if isSecretVisible {
                                TextField(l10n.clashSecretPlaceholder, text: $secret)
                                    .textFieldStyle(.roundedBorder)
                                    .font(PharosFont.rowLabel)
                            } else {
                                SecureField(l10n.clashSecretPlaceholder, text: $secret)
                                    .textFieldStyle(.roundedBorder)
                                    .font(PharosFont.rowLabel)
                            }
                            Button {
                                isSecretVisible.toggle()
                            } label: {
                                Image(systemName: isSecretVisible ? "eye.slash" : "eye")
                                    .font(.system(size: 13))
                                    .foregroundStyle(PharosColor.textSecondary)
                                    .frame(width: 24, height: 24)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(l10n.clashMixedPortLabel)
                                .font(PharosFont.caption)
                                .foregroundStyle(PharosColor.textSecondary)
                            TextField("7890", text: $mixedPortStr)
                                .textFieldStyle(.roundedBorder)
                                .font(PharosFont.rowLabel)
                                .frame(width: 100)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(l10n.clashClientNameLabel)
                                .font(PharosFont.caption)
                                .foregroundStyle(PharosColor.textSecondary)
                            TextField("Clash Verge Rev / Sing-Box", text: $clientName)
                                .textFieldStyle(.roundedBorder)
                                .font(PharosFont.rowLabel)
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(l10n.clashConfigPathLabel)
                            .font(PharosFont.caption)
                            .foregroundStyle(PharosColor.textSecondary)
                        TextField(l10n.clashConfigPathPlaceholder, text: $configPath)
                            .textFieldStyle(.roundedBorder)
                            .font(PharosFont.rowLabel)
                    }

                    HStack(spacing: 10) {
                        Button {
                            testCurrentConnection()
                        } label: {
                            HStack(spacing: 5) {
                                if isTesting {
                                    ProgressView().controlSize(.mini)
                                }
                                Text(isTesting ? l10n.clashTesting : l10n.clashTestConnection)
                            }
                        }
                        .buttonStyle(.pharos)
                        .controlSize(.small)
                        .disabled(isTesting || endpoint.trimmingCharacters(in: .whitespaces).isEmpty)

                        if let res = testResult {
                            Text(res.success ? l10n.clashTestSuccess : "\(l10n.clashTestFailed): \(res.message)")
                                .font(PharosFont.caption)
                                .foregroundStyle(res.success ? PharosColor.success : PharosColor.error)
                                .lineLimit(1)
                        }
                    }
                    .padding(.top, 2)
                }
            }

            Spacer(minLength: 8)

            HStack(spacing: PharosSpacing.s) {
                Spacer()

                Button(l10n.cancel) {
                    isPresented = false
                }
                .buttonStyle(.pharos)
                .controlSize(.regular)

                Button(l10n.clashSaveAndApply) {
                    saveAndApply()
                }
                .buttonStyle(.pharosPrimary)
                .controlSize(.regular)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(PharosSpacing.l)
        .frame(width: 460)
        .onAppear {
            isManual = clash.isManualMode
            endpoint = clash.manualEndpoint
            secret = clash.manualSecret
            mixedPortStr = String(clash.manualMixedPort)
            clientName = clash.manualClientName
            configPath = clash.manualConfigPath
        }
    }

    private func testCurrentConnection() {
        guard !isTesting else { return }
        isTesting = true
        testResult = nil
        let targetEndpoint = endpoint
        let targetSecret = secret
        Task {
            let res = await clash.testConnection(endpoint: targetEndpoint, secret: targetSecret)
            await MainActor.run {
                testResult = res
                isTesting = false
            }
        }
    }

    private func saveAndApply() {
        clash.isManualMode = isManual
        if isManual {
            clash.manualEndpoint = endpoint.trimmingCharacters(in: .whitespaces)
            clash.manualSecret = secret.trimmingCharacters(in: .whitespaces)
            clash.manualConfigPath = configPath.trimmingCharacters(in: .whitespaces)
            if let p = Int(mixedPortStr.trimmingCharacters(in: .whitespaces)), p > 0 {
                clash.manualMixedPort = p
            }
            let trimmedName = clientName.trimmingCharacters(in: .whitespaces)
            if !trimmedName.isEmpty {
                clash.manualClientName = trimmedName
            }
        }
        Task {
            await clash.refresh()
        }
        isPresented = false
    }
}
