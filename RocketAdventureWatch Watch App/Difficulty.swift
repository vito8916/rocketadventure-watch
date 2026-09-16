import Foundation

/// Each destination changes both the pressure and the way hazards move.
enum Difficulty {
    private static func progress(_ value: Double) -> Double { min(1, max(0, value)) }

    static func spawnInterval(progress: Double, route: MissionRoute) -> Double {
        let p = self.progress(progress)
        return switch route {
        case .candy: 1.18 - p * 0.48
        case .frozen: 0.95 - p * 0.42
        case .magma: 0.82 - p * 0.36
        }
    }
    static func obstacleSpeed(progress: Double, route: MissionRoute) -> Double {
        let p = self.progress(progress)
        return switch route {
        case .candy: 54 + p * 38
        case .frozen: 68 + p * 46
        case .magma: 82 + p * 52
        }
    }
    static func indestructibleChance(progress: Double, route: MissionRoute) -> Double {
        let p = self.progress(progress)
        return switch route {
        case .candy: 0.12 + p * 0.15
        case .frozen: 0.16 + p * 0.17
        case .magma: 0.18 + p * 0.18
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
        route == .frozen ? 38 + self.progress(progress) * 48 : 0
    }
    static func fragmentChance(progress: Double, route: MissionRoute) -> Double {
        route == .magma ? 0.65 + self.progress(progress) * 0.30 : 0
    }
    static func waveChance(progress: Double, route: MissionRoute) -> Double {
        let p = self.progress(progress)
        return switch route {
        case .candy: 0.05 + p * 0.15
        case .frozen: 0.22 + p * 0.28
        case .magma: 0.30 + p * 0.35
        }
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
