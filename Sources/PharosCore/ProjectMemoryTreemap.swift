import CoreGraphics

public enum ProjectMemoryTreemap {
    public struct Tile: Identifiable, Sendable {
        public let project: Project
        public let frame: CGRect

        public var id: Project.ID { project.id }
    }

    public static func ordered(_ projects: [Project]) -> [Project] {
        projects.sorted {
            $0.memoryBytes == $1.memoryBytes ? $0.id < $1.id : $0.memoryBytes > $1.memoryBytes
        }
    }

    /// Returns the visible projects in descending memory order.
    public static func tiles(for projects: [Project], in bounds: CGRect) -> [Tile] {
        let projects = ordered(projects.filter { $0.memoryBytes > 0 })
        guard !projects.isEmpty, bounds.width > 0, bounds.height > 0 else { return [] }
        let weight = projects.reduce(0.0) { $0 + Double($1.memoryBytes) }
        var tiles: [Tile] = []
        place(projects[...], weight: weight, in: bounds, edge: .minXEdge, into: &tiles)
        return tiles
    }

    private static func place(
        _ projects: ArraySlice<Project>, weight: Double, in bounds: CGRect,
        edge: CGRectEdge, into tiles: inout [Tile]
    ) {
        if projects.count == 1, let project = projects.first {
            tiles.append(Tile(project: project, frame: bounds))
            return
        }

        // Split near half the memory to avoid turning the smaller projects into one long row.
        let half = weight / 2
        var split = projects.startIndex
        var leadingWeight = 0.0
        while split < projects.endIndex - 1 {
            let nextWeight = leadingWeight + Double(projects[split].memoryBytes)
            if split > projects.startIndex && abs(nextWeight - half) >= abs(leadingWeight - half) {
                break
            }
            leadingWeight = nextWeight
            split += 1
        }

        let trailingProjects = projects[split...]
        let trailingWeight = trailingProjects.reduce(0.0) { $0 + Double($1.memoryBytes) }
        let length = edge == .minXEdge ? bounds.width : bounds.height
        let distance = length * (leadingWeight / (leadingWeight + trailingWeight))
        let (leading, trailing) = bounds.divided(atDistance: distance, from: edge)
        let nextEdge: CGRectEdge = edge == .minXEdge ? .minYEdge : .minXEdge

        place(projects[..<split], weight: leadingWeight, in: leading, edge: nextEdge, into: &tiles)
        place(trailingProjects, weight: trailingWeight, in: trailing, edge: nextEdge, into: &tiles)
    }
}
