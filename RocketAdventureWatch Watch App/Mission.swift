import Foundation

/// Independent weapon and shield timers; rendering never owns gameplay cooldowns.
struct Mission {
    static let duration: Double = 120
    static let weaponRechargeDuration: Double = 0.8
    static let shieldRechargeDuration: Double = 8
    private(set) var elapsed: Double = 0
    private(set) var weaponCooldown: Double = 0
    private(set) var shieldCooldown: Double = 0
    private(set) var weaponFlash: Double = 0
    private(set) var impactNotice: Double = 0
    private(set) var lastImpact: Impact = .ignored
    private(set) var lives = 3
    private(set) var stardust = 0
    private(set) var immunity: Double = 0
    var weaponReady: Bool { weaponCooldown == 0 }
    var shieldReady: Bool { shieldCooldown == 0 }
    var weaponCharge: Double { 1 - weaponCooldown / Self.weaponRechargeDuration }
    var shieldCharge: Double { 1 - shieldCooldown / Self.shieldRechargeDuration }
    var progress: Double { min(1, elapsed / Self.duration) }
    var finished: Bool { lives == 0 || progress >= 1 }
    var arrived: Bool { lives > 0 && progress >= 1 }
    var region: String {
        switch progress {
        case ..<0.15: "EARTH ORBIT"
        case ..<0.5: "DEEP SPACE"
        case ..<0.8: "CANDY SYSTEM"
        default: "CANDY APPROACH"
        }
    }
    mutating func advance(_ seconds: Double) {
        guard !finished, seconds > 0 else { return }
        let dt = min(seconds, Self.duration - elapsed)
        elapsed += dt
        weaponCooldown = max(0, weaponCooldown - dt)
        shieldCooldown = max(0, shieldCooldown - dt)
        weaponFlash = max(0, weaponFlash - dt)
        impactNotice = max(0, impactNotice - dt)
        immunity = max(0, immunity - dt)
    }
    mutating func fire() -> Bool {
        guard !finished, weaponReady else { return false }
        weaponCooldown = Self.weaponRechargeDuration
        weaponFlash = 0.2
        return true
    }
    enum Impact { case ignored, shield, hull }
    mutating func collide() -> Impact {
        guard !finished, immunity == 0 else { return .ignored }
        immunity = 1.2
        impactNotice = 1.5
        if shieldReady {
            shieldCooldown = Self.shieldRechargeDuration
            lastImpact = .shield
        } else {
            lives -= 1
            lastImpact = .hull
        }
        return lastImpact
    }
    mutating func reward(_ amount: Int) { stardust += max(0, amount) }
}
