import Foundation

/// A nonpersistent 2D viewport fit in screen points.
public struct PlanViewFit: Equatable {
    public let zoom: Double
    public let panX: Double
    public let panY: Double
    public let fullyFits: Bool
}

public enum PlanViewport {
    /// Fits active-level wall extents and schematic furniture footprints, without changing the model.
    public static func fit(project: Project, levelID: UUID, width: Double, height: Double,
                           pointsPerMetre: Double = 60, minZoom: Double = 0.35,
                           maxZoom: Double = 3, margin: Double = 20) throws -> PlanViewFit? {
        try project.validate()
        guard project.levels.contains(where: { $0.id == levelID }) else { throw ProjectError.invalid("Level no longer exists.") }
        guard width.isFinite, height.isFinite, pointsPerMetre.isFinite, minZoom.isFinite, maxZoom.isFinite, margin.isFinite,
              width > 2 * margin, height > 2 * margin, pointsPerMetre > 0, minZoom > 0, maxZoom >= minZoom, margin >= 0 else { return nil }
        let wallPoints = project.walls(on: levelID).flatMap { wall -> [PlanPoint] in
            let r = wall.thickness / 2
            return [wall.start, wall.end].flatMap { point in
                [PlanPoint(x: point.x - r, y: point.y - r), PlanPoint(x: point.x + r, y: point.y + r)]
            }
        }
        let points = wallPoints + (project.furniture ?? []).filter { $0.levelID == levelID }.flatMap(\.footprint)
        guard let minX = points.map(\.x).min(), let maxX = points.map(\.x).max(),
              let minY = points.map(\.y).min(), let maxY = points.map(\.y).max() else { return nil }
        let extentX = max(maxX - minX, 0.1), extentY = max(maxY - minY, 0.1)
        guard extentX.isFinite, extentY.isFinite else { throw ProjectError.invalid("The drawing is too large to fit in the view.") }
        let requested = min((width - 2 * margin) / extentX, (height - 2 * margin) / extentY) / pointsPerMetre
        guard requested.isFinite else { throw ProjectError.invalid("The drawing is too large to fit in the view.") }
        let zoom = min(maxZoom, max(minZoom, requested))
        let panX = -(minX / 2 + maxX / 2) * pointsPerMetre * zoom
        let panY = -(minY / 2 + maxY / 2) * pointsPerMetre * zoom
        guard panX.isFinite, panY.isFinite else { throw ProjectError.invalid("The drawing is too far from the origin to fit in the view.") }
        return PlanViewFit(zoom: zoom, panX: panX, panY: panY, fullyFits: requested >= minZoom)
    }
}
