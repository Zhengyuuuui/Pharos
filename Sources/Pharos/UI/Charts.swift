import Charts
import SwiftUI
import PharosCore

enum ChartFormat {
    static func gb(_ bytes: UInt64) -> Double { Double(bytes) / 1_073_741_824 }
    static func mb(_ bytes: UInt64) -> Double { Double(bytes) / 1_048_576 }
}

/// Used (App / Wired / Compressed, solid) vs. Available. Cached files sit inside
/// the available part as a light tint: macOS reclaims them on demand, so
/// drawing them as solid made the machine look nearly full.
struct MemoryCompositionBar: View {
    @ObservedObject private var l10n = L10n.shared
    let stats: SystemMemoryStats
    var height: CGFloat = 14
    var showLegend = true

    private struct Segment: Identifiable {
        let name: String
        let bytes: UInt64
        let color: Color
        var id: String { name }
    }

    static let cachedColor = Color.green.opacity(0.28)
    static let freeColor = Color.green.opacity(0.10)

    private var usedSegments: [Segment] {
        [
            Segment(name: l10n.appMemory, bytes: stats.appMemory, color: .blue),
            Segment(name: l10n.wiredMemory, bytes: stats.wired, color: .orange),
            Segment(name: l10n.compressedMemory, bytes: stats.compressed, color: .purple),
        ]
    }

    private var availableSegments: [Segment] {
        [
            Segment(name: l10n.cachedReclaimable, bytes: stats.cachedFiles, color: Self.cachedColor),
            Segment(name: l10n.freeMemory, bytes: stats.free, color: Self.freeColor),
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if showLegend {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(l10n.used) \(ByteFormat.short(stats.used))")
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        .pharosNumericTextTransition()
                        .animation(.easeInOut(duration: 0.2), value: stats.used)
                    Spacer()
                    Text("\(l10n.availableMemory) \(ByteFormat.short(stats.available))")
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.green)
                        .pharosNumericTextTransition()
                        .animation(.easeInOut(duration: 0.2), value: stats.available)
                }
            }

            GeometryReader { geo in
                let total = Double(max(1, stats.total))
                HStack(spacing: 0) {
                    ForEach(usedSegments + availableSegments) { s in
                        Rectangle()
                            .fill(s.color)
                            .frame(width: geo.size.width * Double(s.bytes) / total)
                    }
                    Spacer(minLength: 0)
                }
                .overlay(alignment: .leading) {
                    // Boundary between used and available.
                    Rectangle()
                        .fill(Color.primary.opacity(0.6))
                        .frame(width: 1.5)
                        .offset(x: geo.size.width * Double(stats.used) / total)
                }
            }
            .frame(height: height)
            .background(Self.freeColor)
            .clipShape(RoundedRectangle(cornerRadius: height / 3))
            .animation(.spring(response: 0.45, dampingFraction: 0.82), value: stats.used)

            if showLegend {
                HStack(alignment: .top) {
                    legend(usedSegments)
                    Spacer()
                    legend(availableSegments)
                }
            }
        }
    }

    private func legend(_ segments: [Segment]) -> some View {
        HStack(spacing: 10) {
            ForEach(segments) { s in
                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 2).fill(s.color).frame(width: 9, height: 9)
                    Text("\(s.name) \(ByteFormat.short(s.bytes))")
                        .font(.system(size: 10).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .pharosNumericTextTransition()
                        .animation(.easeInOut(duration: 0.2), value: s.bytes)
                }
            }
        }
    }
}

/// Machine "Memory Used" over time, with total memory as the y ceiling.
struct SystemTrendChart: View {
    @ObservedObject private var l10n = L10n.shared
    let samples: [MemorySample]
    let total: UInt64
    var compact = false

    var body: some View {
        if #available(macOS 13.0, *) {
            chartsBody
        } else {
            LegacyLineTrendCanvas(
                values: samples.map { ChartFormat.gb($0.systemUsed) },
                maxValue: max(1, ChartFormat.gb(total)),
                color: .blue,
                unitLabel: "G",
                compact: compact
            )
        }
    }

    @available(macOS 13.0, *)
    private var chartsBody: some View {
        Chart(samples) { s in
            AreaMark(x: .value(l10n.time, s.date),
                     y: .value(l10n.used, ChartFormat.gb(s.systemUsed)))
                .foregroundStyle(.linearGradient(colors: [.blue.opacity(0.35), .blue.opacity(0.05)],
                                                 startPoint: .top, endPoint: .bottom))
                .interpolationMethod(.monotone)
            LineMark(x: .value(l10n.time, s.date),
                     y: .value(l10n.used, ChartFormat.gb(s.systemUsed)))
                .foregroundStyle(.blue)
                .interpolationMethod(.monotone)
        }
        .chartYScale(domain: 0...max(1, ChartFormat.gb(total)))
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: compact ? 2 : 4)) { v in
                AxisGridLine()
                AxisValueLabel { if let d = v.as(Double.self) { Text("\(Int(d))G") } }
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: compact ? 3 : 6)) { _ in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.hour().minute())
            }
        }
        .animation(.easeInOut(duration: 0.35), value: samples.count)
    }
}

/// Stacked area of dev-project memory over time (top N + Other).
struct DevTrendChart: View {
    @ObservedObject private var l10n = L10n.shared
    let history: MemoryHistory
    var limit = 6
    var compact = false

    var body: some View {
        if #available(macOS 13.0, *) {
            chartsBody
        } else {
            let (names, points) = history.projectSeries(limit: limit, otherName: l10n.other)
            let totalsByDate: [Double] = {
                var byDate: [Date: Double] = [:]
                for p in points { byDate[p.date, default: 0] += ChartFormat.mb(p.bytes) }
                return byDate.keys.sorted().compactMap { byDate[$0] }
            }()
            VStack(alignment: .leading, spacing: 6) {
                LegacyLineTrendCanvas(
                    values: totalsByDate,
                    maxValue: max(1, totalsByDate.max() ?? 1),
                    color: .indigo,
                    unitLabel: "M",
                    compact: compact
                )
                if !compact && !names.isEmpty {
                    let colors = Palette.colors(names.count)
                    HStack(spacing: 10) {
                        ForEach(Array(names.prefix(4).enumerated()), id: \.offset) { idx, name in
                            HStack(spacing: 4) {
                                Circle().fill(colors[idx]).frame(width: 6, height: 6)
                                Text(name).font(.system(size: 9.5)).foregroundStyle(.secondary).lineLimit(1)
                            }
                        }
                    }
                }
            }
        }
    }

    @available(macOS 13.0, *)
    private var chartsBody: some View {
        let (names, points) = history.projectSeries(limit: limit, otherName: l10n.other)
        return Chart(points, id: \.self) { p in
            AreaMark(x: .value(l10n.time, p.date),
                     y: .value("MB", ChartFormat.mb(p.bytes)),
                     stacking: .standard)
                .foregroundStyle(by: .value(l10n.project, p.series))
                .interpolationMethod(.monotone)
        }
        .chartForegroundStyleScale(domain: names, range: Palette.colors(names.count))
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: compact ? 2 : 4)) { v in
                AxisGridLine()
                AxisValueLabel { if let d = v.as(Double.self) { Text(Self.mbLabel(d)) } }
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: compact ? 3 : 6)) { _ in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.hour().minute())
            }
        }
        .chartLegend(compact ? .hidden : .visible)
        .animation(.easeInOut(duration: 0.35), value: points.count)
    }

    static func mbLabel(_ mb: Double) -> String {
        mb >= 1024 ? String(format: "%.1fG", mb / 1024) : "\(Int(mb))M"
    }
}

/// Horizontal bars: current memory per dev project.
struct ProjectMemoryBars: View {
    @ObservedObject private var l10n = L10n.shared
    let projects: [Project]

    var body: some View {
        let sorted = projects.sorted { $0.memoryBytes > $1.memoryBytes }
        if #available(macOS 13.0, *) {
            chartsBody(sorted)
        } else {
            let maxBytes = max(1, sorted.map(\.memoryBytes).max() ?? 1)
            let colors = Palette.colors(sorted.count)
            VStack(spacing: 6) {
                ForEach(Array(sorted.enumerated()), id: \.element.id) { idx, p in
                    LegacyHorizontalBarRow(
                        label: p.name,
                        valueText: ByteFormat.short(p.memoryBytes),
                        fraction: Double(p.memoryBytes) / Double(maxBytes),
                        color: colors[idx]
                    )
                }
            }
        }
    }

    @available(macOS 13.0, *)
    private func chartsBody(_ sorted: [Project]) -> some View {
        let names = sorted.map(\.name)
        return Chart(sorted) { p in
            BarMark(x: .value("MB", ChartFormat.mb(p.memoryBytes)),
                    y: .value(l10n.project, p.name))
                .foregroundStyle(by: .value(l10n.project, p.name))
                .annotation(position: .trailing, spacing: 4) {
                    Text(ByteFormat.short(p.memoryBytes))
                        .font(.system(size: 10).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
        }
        .chartForegroundStyleScale(domain: names, range: Palette.colors(names.count))
        .chartLegend(.hidden)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { v in
                AxisGridLine()
                AxisValueLabel { if let d = v.as(Double.self) { Text(DevTrendChart.mbLabel(d)) } }
            }
        }
        .frame(height: max(80, CGFloat(sorted.count) * 24 + 24))
        .animation(.spring(response: 0.45, dampingFraction: 0.82), value: sorted.map(\.memoryBytes))
    }
}

/// Horizontal bars: top apps by memory.
struct TopAppsChart: View {
    @ObservedObject private var l10n = L10n.shared
    let apps: [AppUsage]

    var body: some View {
        if #available(macOS 13.0, *) {
            chartsBody
        } else {
            let maxBytes = max(1, apps.map(\.memoryBytes).max() ?? 1)
            VStack(spacing: 6) {
                ForEach(apps) { a in
                    LegacyHorizontalBarRow(
                        label: a.name,
                        valueText: ByteFormat.short(a.memoryBytes),
                        fraction: Double(a.memoryBytes) / Double(maxBytes),
                        color: .accentColor
                    )
                }
            }
        }
    }

    @available(macOS 13.0, *)
    private var chartsBody: some View {
        Chart(apps) { a in
            BarMark(x: .value("MB", ChartFormat.mb(a.memoryBytes)),
                    y: .value(l10n.application, a.name))
                .foregroundStyle(Color.accentColor.gradient)
                .annotation(position: .trailing, spacing: 4) {
                    Text(ByteFormat.short(a.memoryBytes))
                        .font(.system(size: 10).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { v in
                AxisGridLine()
                AxisValueLabel { if let d = v.as(Double.self) { Text(DevTrendChart.mbLabel(d)) } }
            }
        }
        .frame(height: max(80, CGFloat(apps.count) * 24 + 24))
        .animation(.spring(response: 0.45, dampingFraction: 0.82), value: apps.map(\.memoryBytes))
    }
}

/// Memory-pressure gauge chip (green / yellow / red, like Activity Monitor).
struct PressureBadge: View {
    @ObservedObject private var l10n = L10n.shared
    let pressure: MemoryPressure

    private var color: Color {
        switch pressure {
        case .normal: return .green
        case .warning: return .yellow
        case .critical: return .red
        }
    }

    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text("\(l10n.pressure): \(l10n.pressureLabel(pressure))")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
        }
        .animation(.easeInOut(duration: 0.2), value: pressure)
    }
}

enum Palette {
    private static let base: [Color] = [.blue, .green, .orange, .purple, .pink, .teal, .indigo, .mint, .brown, .cyan, .red, .yellow]

    static func colors(_ n: Int) -> [Color] {
        (0..<max(n, 1)).map { base[$0 % base.count] }
    }
}

/// Pure SwiftUI/Canvas trend fallback used on macOS 12 Monterey where Swift Charts is unavailable.
private struct LegacyLineTrendCanvas: View {
    let values: [Double]
    let maxValue: Double
    let color: Color
    let unitLabel: String
    let compact: Bool

    var body: some View {
        GeometryReader { geo in
            let w = max(1, geo.size.width)
            let h = max(1, geo.size.height)
            ZStack(alignment: .topLeading) {
                Canvas { ctx, size in
                    guard values.count >= 2, maxValue > 0 else { return }
                    var line = Path()
                    var area = Path()
                    let stepX = size.width / CGFloat(values.count - 1)
                    for (idx, val) in values.enumerated() {
                        let x = CGFloat(idx) * stepX
                        let norm = max(0, min(1, val / maxValue))
                        let y = size.height - CGFloat(norm) * (size.height - 6) - 3
                        let pt = CGPoint(x: x, y: y)
                        if idx == 0 {
                            line.move(to: pt)
                            area.move(to: CGPoint(x: x, y: size.height))
                            area.addLine(to: pt)
                        } else {
                            line.addLine(to: pt)
                            area.addLine(to: pt)
                        }
                    }
                    area.addLine(to: CGPoint(x: size.width, y: size.height))
                    area.closeSubpath()
                    ctx.fill(area, with: .color(color.opacity(0.22)))
                    ctx.stroke(line, with: .color(color), lineWidth: 1.75)
                }
                if !compact, let peak = values.max() {
                    Text("\(Int(peak.rounded()))\(unitLabel)")
                        .font(.system(size: 9.5).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .padding(3)
                }
            }
            .frame(width: w, height: h)
        }
        .background(Color.primary.opacity(0.03))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}

private struct LegacyHorizontalBarRow: View {
    let label: String
    let valueText: String
    let fraction: Double
    let color: Color

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 11))
                .lineLimit(1)
                .frame(width: 110, alignment: .leading)
            GeometryReader { geo in
                RoundedRectangle(cornerRadius: 3)
                    .fill(color.opacity(0.85))
                    .frame(width: max(3, geo.size.width * max(0, min(1, fraction))))
            }
            .frame(height: 10)
            Text(valueText)
                .font(.system(size: 10).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 52, alignment: .trailing)
        }
    }
}
