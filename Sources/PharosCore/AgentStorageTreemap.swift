import CoreGraphics
import Foundation

/// Pure layout calculator for the AI Agent storage stone mosaic and scope breakdown.
public enum AgentStorageTreemap {
    public struct Tile: Identifiable, Sendable {
        public let summary: AgentEditorSummary
        public let frame: CGRect

        public var id: String { summary.id }
    }

    public struct ScopeTotals: Equatable, Sendable {
        public let workspaceBytes: UInt64
        public let globalBytes: UInt64
        public let cacheBytes: UInt64

        public var totalBytes: UInt64 {
            workspaceBytes + globalBytes + cacheBytes
        }

        public init(workspaceBytes: UInt64, globalBytes: UInt64, cacheBytes: UInt64) {
            self.workspaceBytes = workspaceBytes
            self.globalBytes = globalBytes
            self.cacheBytes = cacheBytes
        }
    }

    public static func ordered(_ summaries: [AgentEditorSummary]) -> [AgentEditorSummary] {
        summaries.sorted {
            $0.totalBytes == $1.totalBytes ? $0.id < $1.id : $0.totalBytes > $1.totalBytes
        }
    }

    /// Computes non-overlapping mosaic tiles in descending storage order.
    public static func tiles(for summaries: [AgentEditorSummary], in bounds: CGRect) -> [Tile] {
        let items = ordered(summaries.filter { $0.totalBytes > 0 })
        guard !items.isEmpty, bounds.width > 0, bounds.height > 0 else { return [] }
        let weight = items.reduce(0.0) { $0 + Double($1.totalBytes) }
        var tiles: [Tile] = []
        place(items[...], weight: weight, in: bounds, edge: .minXEdge, into: &tiles)
        return tiles
    }

    public static func scopeTotals(for summaries: [AgentEditorSummary]) -> ScopeTotals {
        var ws: UInt64 = 0
        var glob: UInt64 = 0
        var cache: UInt64 = 0
        for s in summaries {
            ws += s.workspaceBytes
            glob += s.globalBytes
            cache += s.cacheBytes
        }
        return ScopeTotals(workspaceBytes: ws, globalBytes: glob, cacheBytes: cache)
    }

    private static func place(
        _ items: ArraySlice<AgentEditorSummary>,
        weight: Double,
        in bounds: CGRect,
        edge: CGRectEdge,
        into tiles: inout [Tile]
    ) {
        if items.count == 1, let summary = items.first {
            tiles.append(Tile(summary: summary, frame: bounds))
            return
        }

        let half = weight / 2
        var split = items.startIndex
        var leadingWeight = 0.0
        while split < items.endIndex - 1 {
            let nextWeight = leadingWeight + Double(items[split].totalBytes)
            if split > items.startIndex && abs(nextWeight - half) >= abs(leadingWeight - half) {
                break
            }
            leadingWeight = nextWeight
            split += 1
        }

        let trailingItems = items[split...]
        let trailingWeight = trailingItems.reduce(0.0) { $0 + Double($1.totalBytes) }
        let length = edge == .minXEdge ? bounds.width : bounds.height
        let distance = length * (leadingWeight / max(1, leadingWeight + trailingWeight))
        let (leading, trailing) = bounds.divided(atDistance: distance, from: edge)
        let nextEdge: CGRectEdge = edge == .minXEdge ? .minYEdge : .minXEdge

        place(items[..<split], weight: leadingWeight, in: leading, edge: nextEdge, into: &tiles)
        place(trailingItems, weight: trailingWeight, in: trailing, edge: nextEdge, into: &tiles)
    }
}

/// Pure layout planner for unified interlocking proportional Bento grids.
/// Keeps large-capacity anchors and smaller items inside one continuous visual canvas
/// (no separated tiers) with mathematically proportional width weights.
public enum AgentBentoLayout {
    public struct WeightedItem<T>: Identifiable where T: Identifiable {
        public let item: T
        public let weightFraction: Double
        public var id: T.ID { item.id }

        public init(item: T, weightFraction: Double) {
            self.item = item
            self.weightFraction = weightFraction
        }
    }

    public enum Row<T: Identifiable> {
        /// Single full-width hero item (when total count == 1).
        case soloHero(T)
        /// Weighted side-by-side pair (when total count == 2).
        case weightedPair(left: T, right: T, leftFraction: Double)
        /// Interlocking 3-item anchor: tall primary card on the left, two stacked companions on the right.
        case interlockingHero(lead: T, topRight: T, bottomRight: T, leadFraction: Double)
        /// Proportional 2–3 card medium row where larger items receive wider columns.
        case weightedRow([WeightedItem<T>])
        /// Uniform 4-slot compact tile row (same card family, smaller height).
        case compactRow([T])
    }

    /// Computes normalized width fractions using square-root damping so big items are visibly wider
    /// while smaller peers always remain comfortably readable.
    public static func normalizedFractions(for weights: [UInt64], minFraction: Double = 0.24) -> [Double] {
        guard !weights.isEmpty else { return [] }
        if weights.count == 1 { return [1.0] }

        let damped = weights.map { sqrt(Double(max($0, 1))) }
        let sum = damped.reduce(0, +)
        guard sum > 0 else {
            return Array(repeating: 1.0 / Double(weights.count), count: weights.count)
        }

        let effectiveMin = min(minFraction, 0.95 / Double(weights.count))
        var pinned = Set<Int>()

        while pinned.count < weights.count {
            let remainingBudget = max(0.0, 1.0 - Double(pinned.count) * effectiveMin)
            var unpinnedSum = 0.0
            for i in damped.indices where !pinned.contains(i) {
                unpinnedSum += damped[i]
            }
            guard unpinnedSum > 0 else { break }

            var newlyPinned = false
            for i in damped.indices where !pinned.contains(i) {
                if remainingBudget * (damped[i] / unpinnedSum) < effectiveMin {
                    pinned.insert(i)
                    newlyPinned = true
                }
            }
            if !newlyPinned {
                return damped.indices.map { i in
                    pinned.contains(i) ? effectiveMin : remainingBudget * (damped[i] / unpinnedSum)
                }
            }
        }

        return Array(repeating: 1.0 / Double(weights.count), count: weights.count)
    }

    /// Builds a continuous interlocking Bento layout from items already in desired display order.
    public static func plan<T: Identifiable>(
        _ items: [T],
        weightOf: (T) -> UInt64
    ) -> [Row<T>] {
        guard !items.isEmpty else { return [] }

        if items.count == 1 {
            return [.soloHero(items[0])]
        }

        if items.count == 2 {
            let fracs = normalizedFractions(for: [weightOf(items[0]), weightOf(items[1])], minFraction: 0.36)
            let left = min(max(fracs[0], 0.36), 0.64)
            return [.weightedPair(left: items[0], right: items[1], leftFraction: left)]
        }

        var rows: [Row<T>] = []

        // Row 1: Interlocking 3-item anchor (#1 left tall + #2 & #3 stacked right)
        let w0 = weightOf(items[0])
        let wRight = weightOf(items[1]) + weightOf(items[2])
        let pairFracs = normalizedFractions(for: [w0, max(wRight, 1)], minFraction: 0.36)
        let leadFraction = min(max(pairFracs[0], 0.52), 0.64)
        rows.append(.interlockingHero(
            lead: items[0],
            topRight: items[1],
            bottomRight: items[2],
            leadFraction: leadFraction
        ))

        var cursor = 3

        // Row 2: Weighted medium row (up to 3 items, proportional widths)
        if cursor < items.count {
            let remaining = items.count - cursor
            let take = min(3, remaining)
            let slice = Array(items[cursor..<(cursor + take)])
            let fracs = normalizedFractions(for: slice.map(weightOf), minFraction: take == 3 ? 0.25 : 0.36)
            let weighted = zip(slice, fracs).map { WeightedItem(item: $0, weightFraction: $1) }
            rows.append(.weightedRow(weighted))
            cursor += take
        }

        // Row 3+: Compact 4-up Bento rows (continuous card family, smaller height)
        while cursor < items.count {
            let end = min(cursor + 4, items.count)
            rows.append(.compactRow(Array(items[cursor..<end])))
            cursor = end
        }

        return rows
    }
}

/// Pure perceptual storage-to-depth mapper for Bento card backgrounds.
/// Converts raw byte counts into a normalized [0, 1] visual depth so larger databases
/// command deeper surface tones without letting a single multi-GB outlier flatten
/// medium-sized peers to pure white, and without making tiny KB-only sets look heavy.
public enum AgentStorageDepth {
    /// Sub-64 KB databases sit near the lightest paper end of the scale.
    public static let floorBytes: Double = 65_536.0
    /// Sets whose largest item reaches >= 5 MB unlock the full [0, 1] depth spectrum.
    public static let fullRangeBytes: Double = 5_000_000.0
    /// Minimum spectrum ceiling for tiny KB-only sets so relative size remains legible.
    public static let minScaleCeiling: Double = 0.35

    public static func intensity(bytes: UInt64, maxBytes: UInt64) -> Double {
        guard bytes > 0, maxBytes > 0 else { return 0 }
        let clamped = min(bytes, maxBytes)
        let logVal = log10(1.0 + Double(clamped) / floorBytes)
        let logMax = log10(1.0 + Double(maxBytes) / floorBytes)
        guard logMax > 0 else { return 0 }

        let relative = min(1.0, max(0.0, logVal / logMax))
        let absLog = log10(1.0 + Double(maxBytes) / floorBytes)
        let fullLog = log10(1.0 + fullRangeBytes / floorBytes)
        let absScale = min(1.0, max(minScaleCeiling, absLog / fullLog))
        return min(1.0, max(0.0, relative * absScale))
    }
}

/// Pure tier partitioning for asymmetric editorial database presentation:
/// elevates dominant storage giants and attention items while keeping lightweight archives compact.
public enum AgentArchiveTiers {
    public struct Partition: Equatable {
        public let spotlights: [AgentDatabaseEntry]
        public let attention: [AgentDatabaseEntry]
        public let compact: [AgentDatabaseEntry]

        public init(
            spotlights: [AgentDatabaseEntry],
            attention: [AgentDatabaseEntry],
            compact: [AgentDatabaseEntry]
        ) {
            self.spotlights = spotlights
            self.attention = attention
            self.compact = compact
        }
    }

    public static let heavyAttentionThresholdBytes: UInt64 = 100_000_000
    public static let secondarySpotlightThresholdBytes: UInt64 = 50_000_000

    public static func partition(_ entries: [AgentDatabaseEntry]) -> Partition {
        guard !entries.isEmpty else {
            return Partition(spotlights: [], attention: [], compact: [])
        }
        // If there are only 1–2 entries total, spotlight all of them directly.
        if entries.count <= 2 {
            return Partition(spotlights: entries, attention: [], compact: [])
        }

        // Rank by fileSizeBytes descending to choose true storage spotlights regardless of current sort order.
        let bySize = entries.sorted {
            $0.fileSizeBytes != $1.fileSizeBytes ? $0.fileSizeBytes > $1.fileSizeBytes : $0.id < $1.id
        }
        var spotlightIDs: Set<String> = []
        if let first = bySize.first {
            spotlightIDs.insert(first.id)
            if bySize.count >= 2 {
                let second = bySize[1]
                let qualifies = second.fileSizeBytes >= secondarySpotlightThresholdBytes
                    || (first.fileSizeBytes > 0 && second.fileSizeBytes * 5 >= first.fileSizeBytes)
                if qualifies {
                    spotlightIDs.insert(second.id)
                }
            }
        }

        let spotlights = bySize.filter { spotlightIDs.contains($0.id) }
        var attention: [AgentDatabaseEntry] = []
        var compact: [AgentDatabaseEntry] = []

        for entry in entries where !spotlightIDs.contains(entry.id) {
            let needsAttention = entry.isOrphaned || (!entry.isEncrypted && entry.fileSizeBytes >= heavyAttentionThresholdBytes)
            if needsAttention {
                attention.append(entry)
            } else {
                compact.append(entry)
            }
        }

        return Partition(spotlights: spotlights, attention: attention, compact: compact)
    }
}

/// Pure chronological timeline grouping for editorial conversation display.
public enum AgentConversationTimeline {
    public enum Bucket: String, CaseIterable, Identifiable, Sendable {
        case today
        case pastWeek
        case thisMonth
        case earlier

        public var id: String { rawValue }
    }

    public struct Section: Identifiable, Equatable {
        public let bucket: Bucket
        public let items: [AgentConversationRef]
        public var id: Bucket { bucket }
    }

    public static func group(
        _ refs: [AgentConversationRef],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [Section] {
        let startOfToday = calendar.startOfDay(for: now)
        let sevenDaysAgo = calendar.date(byAdding: .day, value: -7, to: startOfToday) ?? startOfToday
        let thirtyDaysAgo = calendar.date(byAdding: .day, value: -30, to: startOfToday) ?? sevenDaysAgo

        var grouped: [Bucket: [AgentConversationRef]] = [:]
        for ref in refs {
            let bucket: Bucket
            if let date = ref.sortDate {
                if date >= startOfToday {
                    bucket = .today
                } else if date >= sevenDaysAgo {
                    bucket = .pastWeek
                } else if date >= thirtyDaysAgo {
                    bucket = .thisMonth
                } else {
                    bucket = .earlier
                }
            } else {
                bucket = .earlier
            }
            grouped[bucket, default: []].append(ref)
        }

        return Bucket.allCases.compactMap { bucket in
            guard let items = grouped[bucket], !items.isEmpty else { return nil }
            return Section(bucket: bucket, items: items)
        }
    }
}
