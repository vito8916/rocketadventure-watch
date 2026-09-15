import Foundation

enum MissionRoute: String, CaseIterable {
    case candy, frozen, magma
    var stage: Int {
        switch self {
        case .candy: 1
        case .frozen: 2
        case .magma: 3
        }
    }
    var title: String {
        switch self {
        case .candy: "Candy Planet"
        case .frozen: "Frozen Planet"
        case .magma: "Magma Planet"
        }
    }
    var challenge: String {
        switch self {
        case .candy: "STEADY HAZARDS"
        case .frozen: "DRIFTING ICE"
        case .magma: "FAST ROCKS + SHARDS"
        }
    }
    var symbol: String {
        switch self {
        case .candy: "🍭"
        case .frozen: "❄️"
        case .magma: "🌋"
        }
    }
    var next: MissionRoute? {
        switch self {
        case .candy: .frozen
        case .frozen: .magma
        case .magma: nil
        }
    }
    func isUnlocked(candyDiscovered: Bool, frozenDiscovered: Bool) -> Bool {
        switch self {
        case .candy: true
        case .frozen: candyDiscovered
        case .magma: frozenDiscovered
        }
    }
    var unlockHint: String {
        switch self {
        case .candy: "Ready to launch"
        case .frozen: "Reach Candy Planet to unlock"
        case .magma: "Reach Frozen Planet to unlock"
        }
    }
}

/// Independent weapon and shield timers; rendering never owns gameplay cooldowns.
struct Mission {
    let route: MissionRoute
    static let duration: Double = 120
    static let weaponRechargeDuration: Double = 0.5
    static let shieldRechargeDuration: Double = 8
    let maxLives: Int
    let weaponRecharge: Double
    let shieldRecharge: Double
    private(set) var elapsed: Double = 0
    private(set) var weaponCooldown: Double = 0
    private(set) var shieldCooldown: Double = 0
    private(set) var weaponFlash: Double = 0
    private(set) var impactNotice: Double = 0
    private(set) var lastImpact: Impact = .ignored
    private(set) var lives: Int
    private(set) var stardust = 0
    private(set) var shotsFired = 0
    private(set) var destroyed = 0
    private(set) var nearMisses = 0
    private(set) var shieldBlocks = 0
    private(set) var hullHits = 0
    private(set) var immunity: Double = 0
    var weaponReady: Bool { weaponCooldown == 0 }
    var shieldReady: Bool { shieldCooldown == 0 }
    var weaponCharge: Double { 1 - weaponCooldown / weaponRecharge }
    var shieldCharge: Double { 1 - shieldCooldown / shieldRecharge }
    var progress: Double { min(1, elapsed / Self.duration) }
    var finished: Bool { lives == 0 || progress >= 1 }
    var arrived: Bool { lives > 0 && progress >= 1 }
    var region: String {
        switch progress {
        case ..<0.15: "EARTH ORBIT"
        case ..<0.5: "DEEP SPACE"
        case ..<0.8: "\(route.title.uppercased()) SYSTEM"
        default: "\(route.title.uppercased()) APPROACH"
        }
    }
    init(route: MissionRoute = .candy, hullLevel: Int = 0, laserLevel: Int = 0, shieldLevel: Int = 0) {
        self.route = route
        maxLives = 3 + min(3, max(0, hullLevel))
        lives = maxLives
        weaponRecharge = max(0.25, Self.weaponRechargeDuration - Double(min(3, max(0, laserLevel))) * 0.06)
        shieldRecharge = max(4.5, Self.shieldRechargeDuration - Double(min(3, max(0, shieldLevel))) * 1.1)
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
        weaponCooldown = weaponRecharge
        weaponFlash = 0.2
        shotsFired += 1
        return true
    }
    enum Impact { case ignored, shield, hull }
    mutating func collide() -> Impact {
        guard !finished, immunity == 0 else { return .ignored }
        immunity = 1.2
        impactNotice = 1.5
        if shieldReady {
            shieldCooldown = shieldRecharge
            lastImpact = .shield
            shieldBlocks += 1
        } else {
            lives -= 1
            lastImpact = .hull
            hullHits += 1
        }
        return lastImpact
    }
    mutating func reward(_ amount: Int) { stardust += max(0, amount) }
    mutating func recordDestroy() { destroyed += 1; reward(3) }
    mutating func recordNearMiss() { nearMisses += 1; reward(5) }
}
