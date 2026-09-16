import Foundation

var mission = Mission()
assert(mission.weaponReady && mission.shieldReady)
assert(mission.fire())
assert(mission.shotsFired == 1)
assert(!mission.weaponReady && mission.weaponFlash > 0)
assert(mission.shieldReady && mission.shieldCharge == 1)
assert(!mission.fire())
assert(mission.collide() == .shield)
assert(mission.shieldBlocks == 1 && mission.hullHits == 0)
assert(mission.lives == 3 && !mission.shieldReady)
let shieldCooldown = mission.shieldCooldown
assert(mission.collide() == .ignored)
assert(mission.shieldCooldown == shieldCooldown)
mission.advance(0.25)
assert(abs(mission.weaponCharge - 0.5) < 0.001)
assert(mission.weaponFlash == 0)
mission.advance(0.25)
assert(mission.weaponReady && !mission.shieldReady)
let remaining = mission.shieldCooldown
assert(mission.fire())
assert(mission.shieldCooldown == remaining)
mission.advance(0.75)
let weaponRemaining = mission.weaponCooldown
assert(mission.collide() == .hull)
assert(mission.hullHits == 1)
assert(mission.lives == 2 && mission.weaponCooldown == weaponRemaining)
assert(mission.lastImpact == .hull && mission.impactNotice > 0)
mission.advance(1.2)
assert(mission.collide() == .hull)
mission.advance(1.2)
assert(mission.collide() == .hull)
assert(mission.finished && !mission.arrived)
let elapsed = mission.elapsed
mission.advance(100)
assert(mission.elapsed == elapsed && !mission.fire())
var recharge = Mission()
assert(recharge.collide() == .shield)
recharge.advance(7.99)
assert(!recharge.shieldReady)
recharge.advance(0.02)
assert(recharge.shieldReady && recharge.shieldCharge == 1)
assert(recharge.collide() == .shield && recharge.lives == 3)
var arrival = Mission()
arrival.advance(200)
assert(arrival.arrived && arrival.progress == 1)
assert(arrival.collide() == .ignored && !arrival.fire())
var rewards = Mission()
rewards.reward(5)
rewards.reward(-10)
assert(rewards.stardust == 5)
rewards.recordDestroy()
rewards.recordNearMiss()
assert(rewards.destroyed == 1 && rewards.nearMisses == 1 && rewards.stardust == 13)
var upgraded = Mission(hullLevel: 1, laserLevel: 2, shieldLevel: 3)
assert(upgraded.lives == 4 && upgraded.maxLives == 4)
assert(abs(upgraded.weaponRecharge - 0.38) < 0.001)
assert(abs(upgraded.shieldRecharge - 4.7) < 0.001)
assert(upgraded.fire())
upgraded.advance(0.38)
assert(upgraded.weaponReady)
for (upgrade, basePrice) in [(RocketUpgrade.shield, 600), (.laser, 700), (.hull, 800)] {
    for level in 0..<RocketUpgrade.maxLevel {
        assert(upgrade.price(for: level) == basePrice * (1 << level))
    }
    assert(upgrade.price(for: -1) == nil)
    assert(upgrade.price(for: RocketUpgrade.maxLevel) == nil)
}
let frozen = Mission(route: .frozen)
let magma = Mission(route: .magma)
assert(frozen.route.title == "Frozen Planet")
assert(MissionRoute.candy.isUnlocked(candyDiscovered: false, frozenDiscovered: false))
assert(!MissionRoute.frozen.isUnlocked(candyDiscovered: false, frozenDiscovered: false))
assert(MissionRoute.frozen.isUnlocked(candyDiscovered: true, frozenDiscovered: false))
assert(!MissionRoute.magma.isUnlocked(candyDiscovered: true, frozenDiscovered: false))
assert(MissionRoute.magma.isUnlocked(candyDiscovered: true, frozenDiscovered: true))
assert(MissionRoute.candy.next == .frozen && MissionRoute.frozen.next == .magma)
assert(MissionRoute.magma.next == nil)
assert(RocketSkin.allCases == [.classic, .blue, .pink])
assert(RocketSkin.classic.purchasePrice == 0)
assert(RocketSkin.blue.purchasePrice == 2_000)
assert(RocketSkin.pink.purchasePrice == 3_000)
assert(RocketSkin.pink.image == "pink-rocket")
assert(RocketSkin.pink.flame == "pink-rocket-flames")
assert(RocketSkin.pink.particles == ["pink-flame-light", "pink-flame-dark"])
assert(magma.region == "EARTH ORBIT")
var approaching = Mission(route: .frozen)
approaching.advance(100)
assert(approaching.region == "FROZEN PLANET APPROACH")
for p in [0.0, 0.5, 1.0] {
    assert(Difficulty.spawnInterval(progress: p, route: .candy) >
           Difficulty.spawnInterval(progress: p, route: .frozen))
    assert(Difficulty.spawnInterval(progress: p, route: .frozen) >
           Difficulty.spawnInterval(progress: p, route: .magma))
    assert(Difficulty.obstacleSpeed(progress: p, route: .candy) <
           Difficulty.obstacleSpeed(progress: p, route: .frozen))
    assert(Difficulty.obstacleSpeed(progress: p, route: .frozen) <
           Difficulty.obstacleSpeed(progress: p, route: .magma))
    assert(Difficulty.indestructibleChance(progress: p, route: .candy) <
           Difficulty.indestructibleChance(progress: p, route: .frozen))
    assert(Difficulty.indestructibleChance(progress: p, route: .frozen) <
           Difficulty.indestructibleChance(progress: p, route: .magma))
}
assert(Difficulty.spawnInterval(progress: -1, route: .candy) == 1.18)
assert(Difficulty.spawnInterval(progress: 2, route: .magma) ==
       Difficulty.spawnInterval(progress: 1, route: .magma))
assert(Difficulty.spawnInterval(progress: 1, route: .candy) <
       Difficulty.spawnInterval(progress: 0, route: .candy))
assert(Difficulty.themedChance(progress: 0.2, route: .frozen) >
       Difficulty.themedChance(progress: 0.2, route: .candy))
assert(Difficulty.lateralDrift(progress: 0.5, route: .frozen) > 0)
assert(Difficulty.lateralDrift(progress: 0.5, route: .magma) == 0)
assert(Difficulty.fragmentChance(progress: 1, route: .magma) >
       Difficulty.fragmentChance(progress: 0, route: .magma))
assert(Difficulty.fragmentChance(progress: 1, route: .candy) == 0)
assert(Difficulty.waveChance(progress: 1, route: .magma) >
       Difficulty.waveChance(progress: 1, route: .frozen))
assert(Difficulty.waveChance(progress: 1, route: .frozen) >
       Difficulty.waveChance(progress: 1, route: .candy))
assert(Difficulty.field(progress: 0.8, route: .candy) == "INTENSE")
assert(Difficulty.field(progress: 0.8, route: .frozen) == "STORM")
assert(Difficulty.field(progress: 0.8, route: .magma) == "ERUPTION")
print("Mission checks passed: independent recharge, repeated shots, shield recovery, immunity, hull damage, feedback, arrival, terminal state, rewards")
