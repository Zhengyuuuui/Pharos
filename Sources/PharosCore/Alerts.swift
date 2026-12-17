import Foundation

/// Decides when to raise a local notification. Pure logic over successive
/// scans so it can be unit-tested; the app layer only delivers the result.
/// Each condition fires once when it starts, then re-arms only after it clears,
/// so a machine that stays under pressure isn't notified every poll.
public struct AlertState: Sendable {
    public enum Alert: Equatable, Sendable {
        case memoryPressure(used: UInt64, total: UInt64)
        case diskAlmostFull(name: String, path: String, available: UInt64)
        case favoriteStopped(id: String, name: String, ports: [UInt16])
        case thermalOverheat(peakCelsius: Double, culpritName: String?)
        case daemonBloat(count: Int, reclaimableBytes: UInt64, topDaemon: String)
    }

    public static let memoryUsedFraction = 0.85
    public static let diskFullFraction = 0.95
    /// Re-arm a little below the trigger so a disk hovering at 95 % doesn't flap.
    public static let diskClearFraction = 0.93

    public static let thermalTriggerCelsius = 85.0
    public static let thermalClearCelsius = 80.0

    public static let daemonBloatTriggerBytes: UInt64 = 500 * 1024 * 1024 // 500 MB

    public static func clampMemoryThreshold(_ value: Double) -> Double {
        min(max(value, 0.60), 0.95)
    }

    public static func clampThermalThreshold(_ value: Double) -> Double {
        min(max(value, 65.0), 105.0)
    }

    public static func clampBloatThresholdMB(_ mb: Int) -> Int {
        min(max(mb, 200), 2000)
    }

    public static func clampDiskThreshold(_ value: Double) -> Double {
        min(max(value, 0.65), 0.98)
    }

    private var memoryHigh = false
    private var memoryCriticalEscalated = false
    private var fullDisks: Set<String> = []
    private var runningFavorites: Set<String>?
    private var thermalHigh = false
    private var daemonBloatHigh = false
    private var lastBloatBytes: UInt64 = 0

    public init() {}

    public mutating func update(
        memory: SystemMemoryStats?,
        volumes: [DiskVolume],
        favorites: [(id: String, name: String, ports: [UInt16])],
        runningFavoriteIDs: Set<String>,
        stoppedByUser: Set<String>,
        peakChipTemperature: Double? = nil,
        topCulpritName: String? = nil,
        daemonBloat: (count: Int, reclaimableBytes: UInt64, topDaemon: String)? = nil,
        diskThreshold: Double = AlertState.diskFullFraction,
        memoryThreshold: Double? = nil,
        thermalThreshold: Double = AlertState.thermalTriggerCelsius,
        daemonBloatThresholdBytes: UInt64 = AlertState.daemonBloatTriggerBytes
    ) -> [Alert] {
        var out: [Alert] = []

        if let m = memory {
            let high: Bool
            if let memLimit = memoryThreshold {
                let clampedLimit = Self.clampMemoryThreshold(memLimit)
                let clearLimit = max(0.40, clampedLimit - 0.05)
                if m.usedFraction >= clampedLimit || m.pressure == .critical {
                    high = true
                } else if m.usedFraction < clearLimit && m.pressure != .critical {
                    high = false
                } else {
                    high = memoryHigh
                }
            } else {
                high = m.pressure != .normal
            }
            let criticalNow = m.pressure == .critical || m.usedFraction >= 0.92
            if high && !memoryHigh {
                out.append(.memoryPressure(used: m.used, total: m.total))
                memoryCriticalEscalated = criticalNow
            } else if criticalNow && !memoryCriticalEscalated {
                out.append(.memoryPressure(used: m.used, total: m.total))
                memoryCriticalEscalated = true
            }
            if !high {
                memoryCriticalEscalated = false
            }
            memoryHigh = high
        }

        // Read-only disk images report themselves as full; that's not actionable.
        let clampedDisk = Self.clampDiskThreshold(diskThreshold)
        let clearThreshold = max(0.50, clampedDisk - 0.02)
        for v in volumes where v.kind != .diskImage && !v.isReadOnly {
            if v.usedFraction >= clampedDisk {
                if !fullDisks.contains(v.path) {
                    fullDisks.insert(v.path)
                    out.append(.diskAlmostFull(name: v.name, path: v.path, available: v.available))
                }
            } else if v.usedFraction < clearThreshold {
                fullDisks.remove(v.path)
            }
        }
        fullDisks.formIntersection(volumes.map(\.path))

        // First scan only records the baseline: favorites already stopped at
        // launch didn't "stop unexpectedly".
        if let before = runningFavorites {
            for f in favorites where before.contains(f.id) && !runningFavoriteIDs.contains(f.id)
                && !stoppedByUser.contains(f.id) {
                out.append(.favoriteStopped(id: f.id, name: f.name, ports: f.ports))
            }
        }
        runningFavorites = runningFavoriteIDs

        // Thermal overheat
        let clampedThermal = Self.clampThermalThreshold(thermalThreshold)
        let thermalClear = max(50.0, clampedThermal - 5.0)
        if let temp = peakChipTemperature {
            if temp >= clampedThermal {
                if !thermalHigh {
                    thermalHigh = true
                    out.append(.thermalOverheat(peakCelsius: temp, culpritName: topCulpritName))
                }
            } else if temp < thermalClear {
                thermalHigh = false
            }
        }

        // Daemon bloat
        let bloatTrigger = max(UInt64(100 * 1024 * 1024), daemonBloatThresholdBytes)
        if let bloat = daemonBloat {
            if bloat.reclaimableBytes >= bloatTrigger {
                let significantIncrease = daemonBloatHigh && (bloat.reclaimableBytes >= lastBloatBytes + (300 * 1024 * 1024))
                if !daemonBloatHigh || significantIncrease {
                    daemonBloatHigh = true
                    lastBloatBytes = bloat.reclaimableBytes
                    out.append(.daemonBloat(count: bloat.count, reclaimableBytes: bloat.reclaimableBytes, topDaemon: bloat.topDaemon))
                }
            } else if bloat.reclaimableBytes < (bloatTrigger / 2) {
                daemonBloatHigh = false
                lastBloatBytes = 0
            }
        } else {
            daemonBloatHigh = false
            lastBloatBytes = 0
        }

        return out
    }
}

/// Persistent in-app notification event entry, stored in `NotificationHistory` so users
/// can inspect alerts even after transient pressure or temperature spikes subside.
public struct NotificationRecord: Identifiable, Equatable, Codable, Sendable {
    public let id: String
    public let dedupeKey: String
    public let title: String
    public let subtitle: String
    public let icon: String
    public let isCritical: Bool
    public let targetKey: String
    public let timestamp: Date
    public var isRead: Bool

    public init(
        id: String = UUID().uuidString,
        dedupeKey: String,
        title: String,
        subtitle: String,
        icon: String,
        isCritical: Bool,
        targetKey: String,
        timestamp: Date = Date(),
        isRead: Bool = false
    ) {
        self.id = id
        self.dedupeKey = dedupeKey
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.isCritical = isCritical
        self.targetKey = targetKey
        self.timestamp = timestamp
        self.isRead = isRead
    }
}

/// Pure, bounded event timeline for the in-app Notification Center.
public struct NotificationHistory: Equatable, Codable, Sendable {
    public static let maxRecords = 30

    public private(set) var records: [NotificationRecord]

    public init(records: [NotificationRecord] = []) {
        self.records = Array(records.prefix(Self.maxRecords))
    }

    public var unreadCount: Int {
        records.reduce(0) { $0 + ($1.isRead ? 0 : 1) }
    }

    /// Inserts a new notification at the top unless an identical `dedupeKey` was recorded within `cooldown`.
    @discardableResult
    public mutating func record(_ item: NotificationRecord, cooldown: TimeInterval = 180) -> Bool {
        if let recent = records.first(where: { $0.dedupeKey == item.dedupeKey }),
           item.timestamp.timeIntervalSince(recent.timestamp) < cooldown {
            return false
        }
        records.insert(item, at: 0)
        if records.count > Self.maxRecords {
            records.removeLast(records.count - Self.maxRecords)
        }
        return true
    }

    public mutating func markRead(id: String) {
        guard let idx = records.firstIndex(where: { $0.id == id }) else { return }
        records[idx].isRead = true
    }

    public mutating func markAllRead() {
        for i in records.indices {
            records[i].isRead = true
        }
    }

    public mutating func remove(id: String) {
        records.removeAll { $0.id == id }
    }

    public mutating func clear() {
        records.removeAll()
    }
}
