import SpriteKit
import WatchKit

final class GameScene: SKScene {
    var mission = Mission()
    var rocketSkin: RocketSkin = .classic
    var onUpdate: ((Mission) -> Void)?
    var onFinish: ((Mission) -> Void)?
    var onFire: (() -> Void)?
    var onEffect: ((GameAudio.Effect) -> Void)?
    var haptics = true
    var steering: CGFloat = 0
    private let rocket = SKNode()
    private let shield = SKShapeNode(circleOfRadius: 23)
    private var obstacles: [Obstacle] = []
    private var shots: [SKShapeNode] = []
    private var stars: [SKShapeNode] = []
    private var lastTime: TimeInterval = 0
    private var spawnClock: Double = 1.25
    private var hudClock: Double = 0
    private var velocity: CGFloat = 0
    private var dragTarget: CGFloat?
    private var ready = false
    private let earth = SKShapeNode(circleOfRadius: 75)
    private let candyPlanet = SKShapeNode(circleOfRadius: 52)

    private struct Obstacle {
        let node: SKNode
        let radius: CGFloat
        var health: Int
        var drift: CGFloat
        let speed: CGFloat
        var checkedDodge = false
        var fragmentsOnDestroy = false
    }

    func prepare() {
        guard !ready else { return }
        ready = true
        spawnClock = Difficulty.spawnInterval(progress: 0, route: mission.route)
        backgroundColor = SKColor(red: 0.025, green: 0.035, blue: 0.10, alpha: 1)
        for _ in 0..<48 {
            let star = SKShapeNode(circleOfRadius: CGFloat.random(in: 0.5...1.3))
            star.fillColor = .white
            star.strokeColor = .clear
            star.alpha = CGFloat.random(in: 0.2...0.8)
            star.position = CGPoint(x: .random(in: 0...size.width), y: .random(in: 0...size.height))
            star.zPosition = -5
            addChild(star)
            stars.append(star)
        }
        earth.fillColor = SKColor(red: 0.08, green: 0.4, blue: 0.75, alpha: 1)
        earth.strokeColor = .cyan
        earth.glowWidth = 4
        earth.zPosition = -3
        addChild(earth)
        for point in [CGPoint(x: -25, y: 25), CGPoint(x: 20, y: 45), CGPoint(x: 35, y: -10)] {
            let land = SKShapeNode(ellipseOf: CGSize(width: 35, height: 22))
            land.position = point
            land.fillColor = .green
            land.strokeColor = .clear
            earth.addChild(land)
        }
        switch mission.route {
        case .candy:
            candyPlanet.fillColor = .magenta
            candyPlanet.strokeColor = .purple
        case .frozen:
            candyPlanet.fillColor = .cyan
            candyPlanet.strokeColor = .white
        case .magma:
            candyPlanet.fillColor = .orange
            candyPlanet.strokeColor = .red
        }
        candyPlanet.glowWidth = 6
        candyPlanet.zPosition = -3
        let rings = SKShapeNode(ellipseOf: CGSize(width: 138, height: 32))
        rings.strokeColor = mission.route == .candy ? .green : (mission.route == .frozen ? .white : .orange)
        rings.lineWidth = 5
        rings.zRotation = -.pi / 7
        if mission.route == .candy {
            candyPlanet.addChild(rings)
        } else {
            for point in [CGPoint(x: -25, y: 18), CGPoint(x: 19, y: 26), CGPoint(x: 8, y: -23)] {
                let feature = SKShapeNode(circleOfRadius: mission.route == .frozen ? 11 : 7)
                feature.position = point
                feature.fillColor = mission.route == .frozen ? .white.withAlphaComponent(0.45) : .red
                feature.strokeColor = .clear
                candyPlanet.addChild(feature)
            }
        }
        addChild(candyPlanet)
        let rocketTexture = SKTexture(imageNamed: rocketSkin.image)
        let body = SKSpriteNode(texture: rocketTexture)
        let aspect = rocketTexture.size().height / max(1, rocketTexture.size().width)
        body.size = CGSize(width: 24, height: 24 * aspect)
        rocket.addChild(body)

        let flame = SKSpriteNode(imageNamed: rocketSkin.flame)
        flame.size = rocketSkin == .classic ? CGSize(width: 9, height: 18) : CGSize(width: 11, height: 20)
        flame.anchorPoint = CGPoint(x: 0.5, y: 1)
        flame.position.y = -body.size.height / 2 + 2
        flame.zPosition = -1
        flame.run(.repeatForever(.sequence([
            .scaleY(to: 0.7, duration: 0.12), .scaleY(to: 1, duration: 0.12)
        ])))
        rocket.addChild(flame)
        for name in rocketSkin.particles {
            let exhaust = SKEmitterNode()
            exhaust.particleTexture = SKTexture(imageNamed: name)
            exhaust.particleBirthRate = rocketSkin == .classic ? 8 : 5
            exhaust.particleLifetime = 0.35
            exhaust.particleLifetimeRange = 0.1
            exhaust.particleSpeed = 35
            exhaust.particleSpeedRange = 10
            exhaust.emissionAngle = -.pi / 2
            exhaust.emissionAngleRange = 0.2
            exhaust.particleScale = 0.1
            exhaust.particleScaleSpeed = -0.15
            exhaust.particleAlphaSpeed = -2
            exhaust.particlePositionRange = CGVector(dx: 5, dy: 0)
            exhaust.position.y = flame.position.y - 12
            exhaust.zPosition = -2
            rocket.addChild(exhaust)
        }
        shield.strokeColor = .cyan
        shield.lineWidth = 2
        shield.glowWidth = 3
        shield.alpha = 0
        rocket.addChild(shield)
        rocket.zPosition = 5
        rocket.position = CGPoint(x: size.width / 2, y: size.height * 0.23)
        addChild(rocket)
    }

    override func didChangeSize(_ oldSize: CGSize) {
        rocket.position = CGPoint(x: size.width / 2, y: size.height * 0.23)
        for star in stars {
            star.position = CGPoint(x: .random(in: 0...size.width), y: .random(in: 0...size.height))
        }
    }

    private func polygon(_ points: [CGPoint]) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: points)
        path.closeSubpath()
        return path
    }

    func resetClock() { lastTime = 0; steering = 0; velocity = 0; dragTarget = nil }
    func drag(to fraction: CGFloat) { dragTarget = min(size.width - 19, max(19, fraction * size.width)) }
    func endDrag() { dragTarget = nil }

    override func update(_ currentTime: TimeInterval) {
        guard !mission.finished else { return }
        guard lastTime > 0 else { lastTime = currentTime; return }
        let dt = min(currentTime - lastTime, 1.0 / 15)
        lastTime = currentTime
        mission.advance(dt)
        let desired = dragTarget.map { ($0 - rocket.position.x) * 12 } ?? (steering * 180)
        velocity += (desired - velocity) * min(1, dt * 12)
        rocket.position.x = min(size.width - 19, max(19, rocket.position.x + velocity * dt))
        rocket.zRotation = -velocity / 900
        rocket.alpha = mission.immunity > 0 ? (sin(currentTime * 24) > 0 ? 0.5 : 1) : 1
        for star in stars {
            star.position.y -= (12 + star.alpha * 25) * dt
            if star.position.y < 0 { star.position.y = size.height }
        }
        earth.position = CGPoint(x: size.width * 0.3, y: -45 - mission.progress * 650)
        candyPlanet.position = CGPoint(x: size.width * 0.72, y: size.height + 75 - max(0, mission.progress - 0.65) * 300)
        switch mission.route {
        case .candy:
            backgroundColor = SKColor(red: 0.025 + mission.progress * 0.12, green: 0.035, blue: 0.10 + mission.progress * 0.12, alpha: 1)
        case .frozen:
            backgroundColor = SKColor(red: 0.025, green: 0.035 + mission.progress * 0.10, blue: 0.10 + mission.progress * 0.13, alpha: 1)
        case .magma:
            backgroundColor = SKColor(red: 0.025 + mission.progress * 0.17, green: 0.035 + mission.progress * 0.025, blue: 0.10, alpha: 1)
        }
        spawnClock -= dt
        if spawnClock <= 0 && mission.progress < 0.97 {
            let waveSize = Double.random(in: 0...1) <
                Difficulty.waveChance(progress: mission.progress, route: mission.route) ? 2 : 1
            for lane in 0..<waveSize { spawn(lane: lane, waveSize: waveSize) }
            spawnClock = Difficulty.spawnInterval(progress: mission.progress, route: mission.route)
                * Double.random(in: 0.85...1.15)
        }
        // Fire only at a destructible target in the forward corridor.
        if obstacles.contains(where: {
            $0.health > 0 && $0.node.position.y > rocket.position.y + 28 &&
            $0.node.position.y < size.height - 35 && abs($0.node.position.x - rocket.position.x) < $0.radius + 2
        }) && mission.fire() {
            onFire?()
            let shot = SKShapeNode(rectOf: CGSize(width: 3, height: 11), cornerRadius: 1.5)
            shot.fillColor = .cyan
            shot.strokeColor = .white
            shot.glowWidth = 2
            shot.position = CGPoint(x: rocket.position.x, y: rocket.position.y + 25)
            addChild(shot)
            shots.append(shot)
            // The muzzle flash makes the automatic shot visible on the ship as well.
            let flash = SKShapeNode(circleOfRadius: 6)
            flash.fillColor = .cyan
            flash.strokeColor = .white
            flash.glowWidth = 4
            flash.position = CGPoint(x: 0, y: 25)
            rocket.addChild(flash)
            flash.run(.sequence([.fadeOut(withDuration: 0.15), .removeFromParent()]))
        }
        for shot in shots { shot.position.y += 230 * dt }
        for i in obstacles.indices {
            obstacles[i].node.position.y -= obstacles[i].speed * dt
            obstacles[i].node.position.x += obstacles[i].drift * dt
            if obstacles[i].node.position.x < 15 || obstacles[i].node.position.x > size.width - 15 { obstacles[i].drift *= -1 }
            let node = obstacles[i].node
            for shot in shots where shot.parent != nil && node.parent != nil {
                if hypot(shot.position.x - node.position.x, shot.position.y - node.position.y) < obstacles[i].radius + 6 {
                    shot.removeFromParent()
                    if obstacles[i].health > 0 {
                        obstacles[i].health -= 1
                        if obstacles[i].health == 0 {
                            let color: SKColor = switch mission.route {
                            case .candy: .magenta
                            case .frozen: .cyan
                            case .magma: .orange
                            }
                            burst(at: node.position, color: color)
                            onEffect?(.explosion)
                            if obstacles[i].fragmentsOnDestroy {
                                spawnFragments(at: node.position)
                            }
                            node.removeFromParent()
                            mission.recordDestroy()
                        }
                    }
                }
            }
            guard node.parent != nil else { continue }
            let distance = hypot(node.position.x - rocket.position.x, node.position.y - rocket.position.y)
            if distance < obstacles[i].radius + 9 {
                let impact = mission.collide()
                if impact != .ignored {
                    node.removeFromParent()
                    burst(at: node.position, color: impact == .shield ? .cyan : .orange)
                    onEffect?(impact == .shield ? .shield : .impact)
                    if impact == .shield {
                        shield.removeAllActions()
                        shield.alpha = 1
                        shield.run(.fadeOut(withDuration: 0.6))
                    }
                    if haptics { WKInterfaceDevice.current().play(impact == .shield ? .click : .failure) }
                }
            } else if !obstacles[i].checkedDodge && node.position.y < rocket.position.y {
                obstacles[i].checkedDodge = true
                if distance < obstacles[i].radius + 27 && mission.immunity == 0 { mission.recordNearMiss() }
            }
            if node.position.y < -30 { node.removeFromParent() }
        }
        obstacles.removeAll { $0.node.parent == nil }
        shots.filter { $0.position.y > size.height + 20 }.forEach { $0.removeFromParent() }
        shots.removeAll { $0.parent == nil }
        hudClock += dt
        if hudClock > 0.1 || mission.finished { onUpdate?(mission); hudClock = 0 }
        if mission.finished {
            if mission.arrived { mission.reward(100) }
            if mission.arrived { onEffect?(.confirm) }
            if haptics { WKInterfaceDevice.current().play(mission.arrived ? .success : .failure) }
            onFinish?(mission)
        }
    }

    private func spawn(lane: Int = 0, waveSize: Int = 1) {
        let isDestination = Double.random(in: 0...1) <
            Difficulty.themedChance(progress: mission.progress, route: mission.route)
        let kind = Double.random(in: 0...1) <
            Difficulty.indestructibleChance(progress: mission.progress, route: mission.route)
            ? 2 : Int.random(in: 0...1)
        let radius: CGFloat = kind == 2 ? 15 : 11
        let node = SKNode()
        if isDestination || (mission.progress < 0.14 && kind == 0) {
            let symbols: [String]
            if !isDestination {
                symbols = ["🛰️", "☄️", "🪨"]
            } else {
                switch mission.route {
                case .candy: symbols = ["🍬", "🍩", "🍭"]
                case .frozen: symbols = ["🧊", "💎", "❄️"]
                case .magma: symbols = ["🔥", "🌋", "🪨"]
                }
            }
            let label = SKLabelNode(text: symbols[kind])
            label.fontSize = radius * 2
            label.verticalAlignmentMode = .center
            node.addChild(label)
        } else {
            let points = (0..<8).map { index -> CGPoint in
                let angle = CGFloat(index) * .pi / 4
                let r = radius * CGFloat.random(in: 0.75...1)
                return CGPoint(x: cos(angle) * r, y: sin(angle) * r)
            }
            let rock = SKShapeNode(path: polygon(points))
            rock.fillColor = kind == 2 ? .darkGray : SKColor(red: 0.42, green: 0.46, blue: 0.56, alpha: 1)
            rock.strokeColor = kind == 2 ? .orange : .lightGray
            rock.lineWidth = 1.5
            node.addChild(rock)
        }
        let x: CGFloat
        if waveSize == 1 {
            x = .random(in: 20...(size.width - 20))
        } else {
            let laneWidth = (size.width - 40) / CGFloat(waveSize)
            let laneStart = 20 + CGFloat(lane) * laneWidth
            x = laneStart + laneWidth / 2 + .random(in: -laneWidth * 0.20...laneWidth * 0.20)
        }
        node.position = CGPoint(x: x, y: size.height + 24 + CGFloat(lane) * 10)
        node.run(.repeatForever(.rotate(byAngle: 1, duration: 2)))
        addChild(node)
        let drift: CGFloat
        if mission.progress >= 0.15 && mission.route == .frozen {
            let direction: CGFloat = Bool.random() ? 1 : -1
            drift = direction * CGFloat(Difficulty.lateralDrift(progress: mission.progress, route: mission.route))
                * CGFloat.random(in: 0.75...1.05)
        } else {
            drift = 0
        }
        obstacles.append(Obstacle(node: node, radius: radius, health: kind == 2 ? -1 : kind + 1,
                                  drift: drift,
                                  speed: Difficulty.obstacleSpeed(progress: mission.progress, route: mission.route),
                                  fragmentsOnDestroy: isDestination && kind != 2 && mission.route == .magma &&
                                      Double.random(in: 0...1) < Difficulty.fragmentChance(progress: mission.progress, route: mission.route)))
    }

    private func spawnFragments(at point: CGPoint) {
        for side: CGFloat in [-1, 1] {
            let shard = SKShapeNode(circleOfRadius: 5)
            shard.fillColor = .orange
            shard.strokeColor = .red
            shard.position = point
            addChild(shard)
            obstacles.append(Obstacle(node: shard, radius: 5, health: 1, drift: side * 42,
                                      speed: Difficulty.obstacleSpeed(progress: mission.progress, route: .magma) + 15,
                                      fragmentsOnDestroy: false))
        }
    }

    private func burst(at point: CGPoint, color: SKColor) {
        for _ in 0..<7 {
            let spark = SKShapeNode(circleOfRadius: 2)
            spark.fillColor = color
            spark.strokeColor = .clear
            spark.position = point
            addChild(spark)
            spark.run(.sequence([.group([.moveBy(x: .random(in: -25...25), y: .random(in: -25...25), duration: 0.3), .fadeOut(withDuration: 0.3)]), .removeFromParent()]))
        }
    }
}
