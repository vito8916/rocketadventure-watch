import Foundation

/// A gradual curve keeps the first part approachable and the approach challenging.
enum Difficulty {
    static func spawnInterval(progress: Double, route: MissionRoute) -> Double {
        let p = min(1, max(0, progress))
        let routeOffset = route == .magma ? 0.08 : 0
        return max(0.62, 1.25 - p * 0.55 - routeOffset)
    }
    static func obstacleSpeed(progress: Double) -> Double {
        45 + min(1, max(0, progress)) * 38
    }
    static func indestructibleChance(progress: Double) -> Double {
        0.12 + min(1, max(0, progress)) * 0.18
    }
    static func field(progress: Double) -> String {
        switch progress {
        case ..<0.33: "CALM"
        case ..<0.7: "ACTIVE"
        default: "INTENSE"
        }
    }
}
