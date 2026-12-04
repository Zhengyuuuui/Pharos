import Foundation

public struct PortDistributionProfile: Sendable {
    public struct Point: Identifiable, Sendable {
        public struct ID: Hashable, Sendable {
            public let projectID: Project.ID
            public let port: UInt16
        }

        public let id: ID
        public let projectName: String
        public let projectPortCount: Int
        public let port: ListeningPort
        public let memoryBytes: UInt64?
        public let position: Double
        public let height: Double
    }

    public struct Group: Identifiable, Sendable {
        public let points: [Point]

        public var id: Point.ID { points[0].id }
        public var anchor: Point {
            points.max(by: { $0.height < $1.height }) ?? points[0]
        }
    }

    public struct RidgeVertex: Equatable, Sendable {
        public let position: Double
        public let height: Double
    }

    public struct Layout: Sendable {
        public let points: [Point]
        public let ridge: [RidgeVertex]
        fileprivate let scale: [(source: Double, display: Double)]

        public func axisPosition(at source: Double) -> Double {
            guard source > 0 else { return 0 }
            for (left, right) in zip(scale, scale.dropFirst()) where source <= right.source {
                let fraction = (source - left.source) / (right.source - left.source)
                return left.display + fraction * (right.display - left.display)
            }
            return 1
        }

        public func groups(within distance: Double) -> [Group] {
            var groups: [Group] = []
            var current: [Point] = []
            for point in points {
                if let first = current.first, point.position - first.position > distance {
                    groups.append(Group(points: current))
                    current = []
                }
                current.append(point)
            }
            if !current.isEmpty { groups.append(Group(points: current)) }
            return groups
        }
    }

    private struct SpacingBlock {
        var sum: Double
        var count: Int
        var mean: Double { sum / Double(count) }
    }

    public static let portRange: ClosedRange<UInt16> = 0...UInt16.max
    // The offset gives low ports space while keeping a compressed overview of the full range.
    private static let scaleOffset = 1000.0
    private static let scaleSpan = log1p(Double(portRange.upperBound) / scaleOffset)

    public let points: [Point]

    public init(projects: [Project]) {
        var endpoints: [(id: Project.ID, name: String, count: Int, port: ListeningPort, bytes: UInt64?)] = []
        for project in projects {
            let ports = ListeningPort.merged(project.ports.filter { $0.port > 0 })
            let memory = Self.listenerMemory(for: project)
            for port in ports {
                endpoints.append((id: project.id, name: project.name, count: ports.count,
                                  port: port, bytes: memory[port.port]))
            }
        }
        endpoints.sort {
            $0.port.port == $1.port.port ? $0.id < $1.id : $0.port.port < $1.port.port
        }

        let maximum = max(1, endpoints.compactMap(\.bytes).max() ?? 0)
        self.points = endpoints.map { endpoint in
            Point(id: Point.ID(projectID: endpoint.id, port: endpoint.port.port),
                  projectName: endpoint.name, projectPortCount: endpoint.count,
                  port: endpoint.port, memoryBytes: endpoint.bytes,
                  position: Self.position(of: endpoint.port.port),
                  height: Double(endpoint.bytes ?? 0) / Double(maximum))
        }
    }

    public static func position(of port: UInt16) -> Double {
        log1p(Double(port) / scaleOffset) / scaleSpan
    }

    public func layout(width: Double, height: Double) -> Layout {
        let ordered = points.sorted {
            $0.position == $1.position ? $0.height < $1.height : $0.position < $1.position
        }
        let positions = Self.spacedPositions(ordered, width: width, height: height)
        let adjusted = zip(ordered, positions).map { point, position in
            Point(id: point.id, projectName: point.projectName, projectPortCount: point.projectPortCount,
                  port: point.port, memoryBytes: point.memoryBytes, position: position, height: point.height)
        }

        var scale: [(source: Double, display: Double)] = [(0, 0)]
        var start = 0
        while start < ordered.count {
            let source = ordered[start].position
            var end = start + 1
            while end < ordered.count && ordered[end].position == source {
                end += 1
            }
            if source > 0 && source < 1 {
                scale.append((source, (positions[start] + positions[end - 1]) / 2))
            }
            start = end
        }
        scale.append((1, 1))
        return Layout(points: adjusted, ridge: Self.silhouette(adjusted), scale: scale)
    }

    private static func spacedPositions(_ points: [Point], width: Double, height: Double) -> [Double] {
        guard width > 0, points.count > 1 else { return points.map(\.position) }
        let gaps = zip(points, points.dropFirst()).map { left, right in
            let rise = abs(right.height - left.height) * height
            return min(76, max(6, 1.5 * rise)) / width
        }
        let scale = min(1, 0.70 / gaps.reduce(0, +))
        var offsets = [0.0]
        for gap in gaps {
            offsets.append(offsets[offsets.count - 1] + gap * scale)
        }

        // Subtracting the required gaps turns spacing into an ordered least-squares fit.
        // Merging only crossing blocks lets nearby points share the displacement.
        var blocks: [SpacingBlock] = []
        for (point, offset) in zip(points, offsets) {
            blocks.append(SpacingBlock(sum: point.position - offset, count: 1))
            while blocks.count > 1 && blocks[blocks.count - 2].mean > blocks[blocks.count - 1].mean {
                let right = blocks.removeLast()
                blocks[blocks.count - 1].sum += right.sum
                blocks[blocks.count - 1].count += right.count
            }
        }

        let upperBound = 1 - offsets[offsets.count - 1]
        var positions: [Double] = []
        for block in blocks {
            let origin = min(upperBound, max(0, block.mean))
            for _ in 0..<block.count {
                positions.append(origin + offsets[positions.count])
            }
        }
        return positions
    }

    private static func listenerMemory(for project: Project) -> [UInt16: UInt64] {
        var seen: [UInt16: Set<Int32>] = [:]
        var memory: [UInt16: UInt64] = [:]
        for listener in project.listeners {
            for port in listener.ports where seen[port.port, default: []].insert(listener.pid).inserted {
                let (total, overflow) = memory[port.port, default: 0].addingReportingOverflow(listener.memoryBytes)
                memory[port.port] = overflow ? .max : total
            }
        }
        return memory
    }

    private static func silhouette(_ points: [Point]) -> [RidgeVertex] {
        guard let first = points.first, let last = points.last else { return [] }
        let shoulder = 0.08
        var ridge: [RidgeVertex] = []
        if first.position > 0 {
            ridge.append(RidgeVertex(position: 0, height: 0))
            if first.position > shoulder {
                ridge.append(RidgeVertex(position: first.position - shoulder, height: 0))
            }
        }

        for point in points {
            // Wide gaps return to the baseline while every port remains a curve endpoint.
            if let previous = ridge.last, point.position - previous.position > 2 * shoulder {
                ridge.append(RidgeVertex(position: previous.position + shoulder, height: 0))
                ridge.append(RidgeVertex(position: point.position - shoulder, height: 0))
            }
            ridge.append(RidgeVertex(position: point.position, height: point.height))
        }

        if last.position < 1 {
            if last.position + shoulder < 1 {
                ridge.append(RidgeVertex(position: last.position + shoulder, height: 0))
            }
            ridge.append(RidgeVertex(position: 1, height: 0))
        }
        return ridge
    }
}
