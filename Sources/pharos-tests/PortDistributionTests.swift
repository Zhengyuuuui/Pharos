import PharosCore

func testPortDistributionProfile() {
    func listener(_ pid: Int32, _ memory: UInt64, _ ports: [UInt16]) -> ProcessSnapshot {
        ProcessSnapshot(pid: pid, ppid: 1, name: "listener", memoryBytes: memory,
                        ports: ports.map { ListeningPort(port: $0, loopbackOnly: true) })
    }

    func project(_ id: String, name: String? = nil, listeners: [ProcessSnapshot],
                 additionalPorts: [ListeningPort] = []) -> Project {
        Project(id: id, name: name ?? id, directory: nil, listeners: listeners, helpers: [],
                ports: ListeningPort.merged(listeners.flatMap(\.ports) + additionalPorts),
                memoryBytes: 0)
    }

    let empty = PortDistributionProfile(projects: [project("idle", listeners: [listener(1, 10, [0])])])
    expect(empty.points.isEmpty && empty.layout(width: 600, height: 90).ridge.isEmpty,
           "empty port chart has no selectable points")

    let edges = PortDistributionProfile(projects: [project("edges", listeners: [listener(2, 10, [1, 80, .max])])])
    expectEq(PortDistributionProfile.portRange, 0...65535, "horizontal domain is fixed")
    expectEq(PortDistributionProfile.position(of: 0), 0, "zero is the left edge")
    expect(PortDistributionProfile.position(of: 1) > 0, "the first listening port has a position above zero")
    expectEq(PortDistributionProfile.position(of: .max), 1, "last port is at end of scale")
    let edgeLayout = edges.layout(width: 600, height: 90)
    expectEq(edgeLayout.groups(within: 16.0 / 600).map { $0.points.map(\.id.port) }, [[1, 80], [.max]],
             "low ports keep separate identities in a shared target and the last port stays selectable")
    expect(zip(edgeLayout.points, edges.points).allSatisfy { abs($0.position - $1.position) < 1e-12 },
           "well-separated points keep their horizontal positions")

    let shared = listener(3, 600, [8964, 8963, 8963])
    let qoder = project("qoder-primary", name: "qoder2api",
                        listeners: [listener(4, 180, [3588]), shared, shared])
    let other = project("qoder-secondary", name: "qoder2api", listeners: [listener(5, 300, [8964])],
                        additionalPorts: [ListeningPort(port: 8964, loopbackOnly: false)])
    let unknown = project("unknown", listeners: [],
                          additionalPorts: [ListeningPort(port: 27017, loopbackOnly: true)])
    let profile = PortDistributionProfile(projects: [qoder, other, unknown])
    let qoderPoints = profile.points.filter { $0.id.projectID == qoder.id }
    expectEq(qoderPoints.map(\.port.port), [3588, 8963, 8964], "each project port has a separate point")
    expectEq(qoderPoints.map(\.memoryBytes), [180, 600, 600], "each port uses the memory of its listener")
    expectEq(qoderPoints.map(\.height), [0.3, 1, 1], "point height uses memory, not port count")
    expect(qoderPoints.allSatisfy { $0.projectPortCount == 3 }, "show the full project port count at each point")
    expectEq(profile.points.first { $0.id.projectID == other.id }?.port.loopbackOnly, false,
             "same port number under a different project retains its scope")
    expectEq(profile.points.first { $0.id.projectID == unknown.id }?.memoryBytes, nil,
             "ports with missing samples stay selectable without a fabricated memory value")

    let layout = profile.layout(width: 600, height: 90)
    let groups = layout.groups(within: 16.0 / 600)
    let close = layout.points.filter { (8963...8964).contains($0.port.port) }
    expectEq(close.map(\.id.port), [8963, 8964, 8964], "nearby ports keep their numbers and order")
    expectEq(Set(close.map(\.id)).count, 3, "each nearby point can be selected independently")
    expectEq(groups.reduce(0) { $0 + $1.points.count }, profile.points.count, "every port has a hit target")
    expectEq(layout.ridge.map(\.height).max(), 1, "the ridge keeps the measured maximum height")
    expect(layout.points.allSatisfy { point in
        layout.ridge.contains { $0.position == point.position && $0.height == point.height }
    }, "every adjusted point, including listeners sharing a port number, is a ridge vertex")

    let adjacent = PortDistributionProfile(projects: [
        project("nearby", listeners: [listener(8, 600, [8963]), listener(9, 420, [8964])])
    ])
    let adjacentLayout = adjacent.layout(width: 600, height: 90)
    expectEq(adjacentLayout.ridge.filter { $0.height > 0 }.map(\.height), [1, 0.7],
             "the ridge passes through both adjacent ports at their exact heights")
    expect((adjacentLayout.points[1].position - adjacentLayout.points[0].position) * 600 > 35,
           "ports with a large height difference get horizontal space for the slope")
    expectEq(adjacentLayout.groups(within: 16.0 / 600).map { $0.points.map(\.id.port) }, [[8963], [8964]],
             "spread ports can each be targeted directly")
    expectEq(adjacentLayout.axisPosition(at: PortDistributionProfile.position(of: 8963)), adjacentLayout.points[0].position,
             "the axis follows the local horizontal adjustment")
    expectEq(adjacentLayout.axisPosition(at: 0), 0, "lower tick stays on the left edge")
    expectEq(adjacentLayout.axisPosition(at: 1), 1, "upper tick stays on the right edge")

    let equalHeight = PortDistributionProfile(projects: [
        project("equal", listeners: [listener(10, 600, [8963, 8964])])
    ]).layout(width: 600, height: 90)
    expectEq(equalHeight.groups(within: 16.0 / 600).first?.points.map(\.id.port), [8963, 8964],
             "points still too close to target separately share a popover")

    let crowded = PortDistributionProfile(projects: [
        project("crowded", listeners: (100...199).map {
            listener(Int32($0), $0.isMultiple(of: 2) ? 600 : 100, [UInt16($0)])
        })
    ]).layout(width: 180, height: 90)
    expectEq(crowded.points.count, 100, "small layouts keep every port")
    expect(crowded.points.allSatisfy { (0...1).contains($0.position) }, "spacing stays inside the plot")
    expect(zip(crowded.points, crowded.points.dropFirst()).allSatisfy { $0.position < $1.position },
           "the spacing budget preserves port order in a dense area")

    let multiple = PortDistributionProfile(projects: [
        project("shared-port", listeners: [listener(6, 400, [5000]), listener(7, 250, [5000])])
    ])
    expectEq(multiple.points.first?.memoryBytes, 650, "distinct listeners on the same port are counted once each")
}
