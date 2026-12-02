import CoreGraphics
import PharosCore

func testProjectMemoryTreemap() {
    func project(_ id: String, _ memory: UInt64) -> Project {
        Project(id: id, name: id, directory: nil, listeners: [], helpers: [], ports: [], memoryBytes: memory)
    }

    let bounds = CGRect(x: 8, y: 12, width: 620, height: 196)
    let projects = [
        project("redis-server", 25), project("frontend", 420), project("qoder2api", 640),
        project("worker", 130), project("mongod", 260), project("proxy", 85), project("idle", 0)
    ]
    let tiles = ProjectMemoryTreemap.tiles(for: projects, in: bounds)
    expectEq(tiles.map(\.id), ["qoder2api", "frontend", "mongod", "worker", "proxy", "redis-server"],
             "tiles descend by memory, with zero-memory projects available in the picker")
    expectEq(ProjectMemoryTreemap.ordered(projects).last?.id, "idle", "the picker includes zero-memory projects")
    let plotArea = bounds.width * bounds.height
    let total = Double(projects.reduce(UInt64(0)) { $0 + $1.memoryBytes })
    for tile in tiles {
        let actual = tile.frame.width * tile.frame.height / plotArea
        expect(abs(actual - Double(tile.project.memoryBytes) / total) < 1e-10, "\(tile.id) has proportional area")
        expect(bounds.insetBy(dx: -1e-8, dy: -1e-8).contains(tile.frame), "\(tile.id) stays within the mosaic")
    }
    for (index, tile) in tiles.enumerated() {
        expect(tiles.dropFirst(index + 1).allSatisfy { other in
            let intersection = tile.frame.intersection(other.frame)
            return intersection.isNull || intersection.width < 1e-8 || intersection.height < 1e-8
        }, "\(tile.id) does not overlap another tile")
    }
    expectEq(tiles.reduce(CGRect.null) { $0.union($1.frame) }, bounds, "the mosaic covers the available card")
    expectEq(tiles.first?.frame.height, bounds.height, "the largest example tile spans the left side")
    expect(ProjectMemoryTreemap.tiles(for: [project("idle", 0)], in: bounds).isEmpty,
           "zero memory does not fabricate a visible block")
    expect(ProjectMemoryTreemap.tiles(for: projects, in: .zero).isEmpty, "zero-sized layout omits tiles")

    let tied = ProjectMemoryTreemap.tiles(for: [project("b", 1), project("a", 1)], in: bounds)
    expectEq(tied.map(\.id), ["a", "b"], "equal values have a stable order")

    let denseTiles = ProjectMemoryTreemap.tiles(for: (1...180).map { project("project-\($0)", UInt64($0)) },
                                                  in: bounds)
    expectEq(denseTiles.map(\.project.memoryBytes), (1...180).reversed().map(UInt64.init),
             "recursive layout preserves the order used to shade tiles largest to smallest")
}
