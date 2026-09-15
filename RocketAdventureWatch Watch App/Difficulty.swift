import Foundation

/// Each destination changes both the pressure and the way hazards move.
enum Difficulty {
    private static func progress(_ value: Double) -> Double { min(1, max(0, value)) }

    static func spawnInterval(progress: Double, route: MissionRoute) -> Double {
        let p = self.progress(progress)
        return switch route {
        case .candy: 1.50 - p * 0.55
        case .frozen: 1.28 - p * 0.52
        case .magma: 1.15 - p * 0.52
        }
    }
    static func obstacleSpeed(progress: Double, route: MissionRoute) -> Double {
        let p = self.progress(progress)
        return switch route {
        case .candy: 42 + p * 26
        case .frozen: 50 + p * 32
        case .magma: 59 + p * 38
        }
    }
    static func indestructibleChance(progress: Double, route: MissionRoute) -> Double {
        let p = self.progress(progress)
        return switch route {
        case .candy: 0.07 + p * 0.12
        case .frozen: 0.10 + p * 0.14
        case .magma: 0.12 + p * 0.16
        }
    }
    static func themedChance(progress: Double, route: MissionRoute) -> Double {
        let p = self.progress(progress)
        return switch route {
        case .candy: min(1, max(0, (p - 0.30) / 0.55))
        case .frozen: p < 0.15 ? 0 : min(0.95, 0.40 + (p - 0.15) * 0.8)
        case .magma: p < 0.15 ? 0 : min(0.95, 0.45 + (p - 0.15) * 0.8)
        }
    }
    static func lateralDrift(progress: Double, route: MissionRoute) -> Double {
        route == .frozen ? 26 + self.progress(progress) * 36 : 0
    }
    static func fragmentChance(progress: Double, route: MissionRoute) -> Double {
        route == .magma ? 0.50 + self.progress(progress) * 0.35 : 0
    }
    static func field(progress: Double, route: MissionRoute) -> String {
        let p = self.progress(progress)
        return switch route {
        case .candy: p < 0.33 ? "CALM" : (p < 0.7 ? "ACTIVE" : "INTENSE")
        case .frozen: p < 0.33 ? "ICE" : (p < 0.7 ? "DRIFT" : "STORM")
        case .magma: p < 0.33 ? "HEAT" : (p < 0.7 ? "SURGE" : "ERUPTION")
        }
    }
}
