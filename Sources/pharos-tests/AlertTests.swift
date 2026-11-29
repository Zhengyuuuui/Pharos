import Foundation
import PharosCore

func testAlerts() {
    let normal = SystemMemoryStats(total: 100, appMemory: 40, wired: 10, compressed: 0, cachedFiles: 0, pressure: .normal)
    let high = SystemMemoryStats(total: 100, appMemory: 80, wired: 15, compressed: 0, cachedFiles: 0, pressure: .warning)
    let disk = { (avail: UInt64) in DiskVolume(path: "/", name: "Macintosh HD", kind: .startup, total: 100, available: avail) }
    let dmg = DiskVolume(path: "/Volumes/X", name: "X", kind: .diskImage, total: 100, available: 1, isReadOnly: true)
    let fav = [(id: "a", name: "web", ports: [UInt16(3000)])]

    var s = AlertState()
    expectEq(s.update(memory: normal, volumes: [disk(50), dmg], favorites: fav, runningFavoriteIDs: [],
                      stoppedByUser: []), [], "first scan: baseline only; full disk image ignored")
    expectEq(s.update(memory: high, volumes: [disk(50)], favorites: fav, runningFavoriteIDs: ["a"], stoppedByUser: []),
             [.memoryPressure(used: 95, total: 100)], "pressure rises → one alert")
    expectEq(s.update(memory: high, volumes: [disk(50)], favorites: fav, runningFavoriteIDs: ["a"], stoppedByUser: []),
             [], "still high → no repeat")
    expectEq(s.update(memory: normal, volumes: [disk(4)], favorites: fav, runningFavoriteIDs: [], stoppedByUser: []),
             [.diskAlmostFull(name: "Macintosh HD", path: "/", available: 4),
              .favoriteStopped(id: "a", name: "web", ports: [3000])],
             "disk crosses 95 % and a running favorite disappears")
    expectEq(s.update(memory: normal, volumes: [disk(6)], favorites: fav, runningFavoriteIDs: [], stoppedByUser: []),
             [], "94 % is inside the hysteresis band → no re-alert")
    _ = s.update(memory: normal, volumes: [disk(10)], favorites: fav, runningFavoriteIDs: ["a"], stoppedByUser: [])
    expectEq(s.update(memory: normal, volumes: [disk(3)], favorites: fav, runningFavoriteIDs: [], stoppedByUser: ["a"]),
             [.diskAlmostFull(name: "Macintosh HD", path: "/", available: 3)],
             "re-armed after clearing; favorite stopped from Pharos isn't 'unexpected'")

    // Thermal overheat & hysteresis tests
    var thermalState = AlertState()
    expectEq(thermalState.update(memory: normal, volumes: [disk(50)], favorites: [], runningFavoriteIDs: [], stoppedByUser: [],
                                 peakChipTemperature: 88.5, topCulpritName: "clang"),
             [.thermalOverheat(peakCelsius: 88.5, culpritName: "clang")],
             "temperature >= 85°C triggers overheat alert")
    expectEq(thermalState.update(memory: normal, volumes: [disk(50)], favorites: [], runningFavoriteIDs: [], stoppedByUser: [],
                                 peakChipTemperature: 86.0, topCulpritName: "clang"),
             [], "temperature still >= 80°C stays armed → no repeat")
    _ = thermalState.update(memory: normal, volumes: [disk(50)], favorites: [], runningFavoriteIDs: [], stoppedByUser: [],
                            peakChipTemperature: 78.0)
    expectEq(thermalState.update(memory: normal, volumes: [disk(50)], favorites: [], runningFavoriteIDs: [], stoppedByUser: [],
                                 peakChipTemperature: 89.0, topCulpritName: "node"),
             [.thermalOverheat(peakCelsius: 89.0, culpritName: "node")],
             "temperature drops below 80°C clears and re-arms when spiking again")

    // Daemon bloat tests
    var bloatState = AlertState()
    let bloat600M = (count: 2, reclaimableBytes: UInt64(600 * 1024 * 1024), topDaemon: "mediaanalysisd")
    expectEq(bloatState.update(memory: normal, volumes: [disk(50)], favorites: [], runningFavoriteIDs: [], stoppedByUser: [],
                               daemonBloat: bloat600M),
             [.daemonBloat(count: 2, reclaimableBytes: UInt64(600 * 1024 * 1024), topDaemon: "mediaanalysisd")],
             "bloat >= 500 MB triggers alert")
    expectEq(bloatState.update(memory: normal, volumes: [disk(50)], favorites: [], runningFavoriteIDs: [], stoppedByUser: [],
                               daemonBloat: (count: 2, reclaimableBytes: UInt64(620 * 1024 * 1024), topDaemon: "mediaanalysisd")),
             [], "minor increase does not re-alert")
    _ = bloatState.update(memory: normal, volumes: [disk(50)], favorites: [], runningFavoriteIDs: [], stoppedByUser: [],
                          daemonBloat: (count: 1, reclaimableBytes: UInt64(100 * 1024 * 1024), topDaemon: "mediaanalysisd"))
    expectEq(bloatState.update(memory: normal, volumes: [disk(50)], favorites: [], runningFavoriteIDs: [], stoppedByUser: [],
                               daemonBloat: (count: 3, reclaimableBytes: UInt64(550 * 1024 * 1024), topDaemon: "photoanalysisd")),
             [.daemonBloat(count: 3, reclaimableBytes: UInt64(550 * 1024 * 1024), topDaemon: "photoanalysisd")],
             "re-arms after clearing below 250MB")

    // Custom disk threshold tests
    var customDiskState = AlertState()
    expectEq(customDiskState.update(memory: normal, volumes: [disk(12)], favorites: [], runningFavoriteIDs: [], stoppedByUser: [],
                                    diskThreshold: 0.85),
             [.diskAlmostFull(name: "Macintosh HD", path: "/", available: 12)],
             "custom 85% threshold alerts at 88% full")

    // Custom memory, thermal, and daemon bloat thresholds
    var customMemoryState = AlertState()
    let mem80NormalPressure = SystemMemoryStats(total: 100, appMemory: 70, wired: 10, compressed: 0, cachedFiles: 0, pressure: .normal)
    let mem72NormalPressure = SystemMemoryStats(total: 100, appMemory: 62, wired: 10, compressed: 0, cachedFiles: 0, pressure: .normal)
    expectEq(customMemoryState.update(memory: mem80NormalPressure, volumes: [], favorites: [], runningFavoriteIDs: [], stoppedByUser: [],
                                      memoryThreshold: 0.80),
             [.memoryPressure(used: 80, total: 100)],
             "custom 80% memory threshold alerts even when macOS pressure is normal")
    expectEq(customMemoryState.update(memory: mem72NormalPressure, volumes: [], favorites: [], runningFavoriteIDs: [], stoppedByUser: [],
                                      memoryThreshold: 0.80),
             [], "72% is below 75% hysteresis clear limit → clears without re-alert")
    expectEq(customMemoryState.update(memory: mem80NormalPressure, volumes: [], favorites: [], runningFavoriteIDs: [], stoppedByUser: [],
                                      memoryThreshold: 0.80),
             [.memoryPressure(used: 80, total: 100)],
             "re-arms after clearing below 75%")

    var customThermalState = AlertState()
    expectEq(customThermalState.update(memory: normal, volumes: [], favorites: [], runningFavoriteIDs: [], stoppedByUser: [],
                                       peakChipTemperature: 88.0, thermalThreshold: 92.0),
             [], "88°C does not trigger when thermal threshold is raised to 92°C")
    expectEq(customThermalState.update(memory: normal, volumes: [], favorites: [], runningFavoriteIDs: [], stoppedByUser: [],
                                       peakChipTemperature: 92.5, topCulpritName: "swiftc", thermalThreshold: 92.0),
             [.thermalOverheat(peakCelsius: 92.5, culpritName: "swiftc")],
             "92.5°C triggers at custom 92°C threshold")

    var customBloatState = AlertState()
    let bloat300M = (count: 1, reclaimableBytes: UInt64(300 * 1024 * 1024), topDaemon: "Spotlight")
    expectEq(customBloatState.update(memory: normal, volumes: [], favorites: [], runningFavoriteIDs: [], stoppedByUser: [],
                                     daemonBloat: bloat300M, daemonBloatThresholdBytes: UInt64(250 * 1024 * 1024)),
             [.daemonBloat(count: 1, reclaimableBytes: UInt64(300 * 1024 * 1024), topDaemon: "Spotlight")],
             "300 MB bloat triggers when custom threshold is 250 MB")

    // Clamp bounds sanity checks
    expectEq(AlertState.clampMemoryThreshold(0.30), 0.60, "memory min clamp 60%")
    expectEq(AlertState.clampMemoryThreshold(0.99), 0.95, "memory max clamp 95%")
    expectEq(AlertState.clampThermalThreshold(40.0), 65.0, "thermal min clamp 65°C")
    expectEq(AlertState.clampThermalThreshold(120.0), 105.0, "thermal max clamp 105°C")
    expectEq(AlertState.clampBloatThresholdMB(50), 200, "bloat min clamp 200 MB")
    expectEq(AlertState.clampBloatThresholdMB(4000), 2000, "bloat max clamp 2000 MB")

    // NotificationHistory tests
    var hist = NotificationHistory()
    let t0 = Date(timeIntervalSince1970: 5_000_000)
    let r1 = NotificationRecord(dedupeKey: "thermal", title: "Hot", subtitle: "88°C", icon: "flame", isCritical: true, targetKey: "thermals", timestamp: t0)
    expect(hist.record(r1, cooldown: 180), "first record accepted")
    expectEq(hist.unreadCount, 1, "unreadCount is 1")

    let r1Dup = NotificationRecord(dedupeKey: "thermal", title: "Hot", subtitle: "89°C", icon: "flame", isCritical: true, targetKey: "thermals", timestamp: t0.addingTimeInterval(60))
    expect(!hist.record(r1Dup, cooldown: 180), "duplicate within cooldown skipped")
    expectEq(hist.records.count, 1, "still 1 record")

    let r1After = NotificationRecord(dedupeKey: "thermal", title: "Hot", subtitle: "90°C", icon: "flame", isCritical: true, targetKey: "thermals", timestamp: t0.addingTimeInterval(200))
    expect(hist.record(r1After, cooldown: 180), "after cooldown accepted")
    expectEq(hist.records.count, 2, "newest inserted first")
    expectEq(hist.records.first?.subtitle, "90°C", "newest at index 0")

    hist.markRead(id: hist.records[0].id)
    expectEq(hist.unreadCount, 1, "markRead decrements unreadCount")
    hist.markAllRead()
    expectEq(hist.unreadCount, 0, "markAllRead clears all unread")

    // Capping at maxRecords (30)
    for i in 0..<40 {
        _ = hist.record(NotificationRecord(dedupeKey: "k:\(i)", title: "T\(i)", subtitle: "S", icon: "bell", isCritical: false, targetKey: "settings", timestamp: t0.addingTimeInterval(Double(i))), cooldown: 0)
    }
    expectEq(hist.records.count, NotificationHistory.maxRecords, "history capped at 30 records")
    hist.clear()
    expectEq(hist.records.count, 0, "clear empties history")
}
