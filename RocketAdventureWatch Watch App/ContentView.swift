import SwiftUI
import SpriteKit
import AVFAudio

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("bestProgress") private var bestProgress = 0.0
    @AppStorage("bestStardust") private var bestStardust = 0
    @AppStorage("totalStardust") private var totalStardust = 0
    @AppStorage("candyDiscovered") private var candyDiscovered = false
    @AppStorage("frozenDiscovered") private var frozenDiscovered = false
    @AppStorage("hapticsEnabled") private var haptics = true
    @AppStorage("musicEnabled") private var musicEnabled = true
    @AppStorage("soundEffectsEnabled") private var soundEffectsEnabled = true
    @AppStorage("musicVolume") private var musicVolume = 0.35
    @AppStorage("effectVolume") private var effectVolume = 0.65
    @AppStorage("hullLevel") private var hullLevel = 0
    @AppStorage("laserLevel") private var laserLevel = 0
    @AppStorage("shieldLevel") private var shieldLevel = 0
    @AppStorage("rocketSkin") private var rocketSkinRaw = RocketSkin.classic.rawValue
    @AppStorage("blueRocketOwned") private var blueRocketOwned = false
    @AppStorage("blueHullLevel") private var blueHullLevel = 0
    @AppStorage("blueLaserLevel") private var blueLaserLevel = 0
    @AppStorage("blueShieldLevel") private var blueShieldLevel = 0
    @AppStorage("pinkRocketOwned") private var pinkRocketOwned = false
    @AppStorage("pinkHullLevel") private var pinkHullLevel = 0
    @AppStorage("pinkLaserLevel") private var pinkLaserLevel = 0
    @AppStorage("pinkShieldLevel") private var pinkShieldLevel = 0
    @AppStorage("flightsCompleted") private var flightsCompleted = 0
    @AppStorage("successfulArrivals") private var successfulArrivals = 0
    @AppStorage("obstaclesDestroyed") private var obstaclesDestroyed = 0
    @AppStorage("nearMissesTotal") private var nearMissesTotal = 0
    @AppStorage("shieldBlocksTotal") private var shieldBlocksTotal = 0
    @AppStorage("stardustEarned") private var stardustEarned = 0
    @AppStorage("flightSecondsTotal") private var flightSecondsTotal = 0
    @AppStorage("bestCandyProgress") private var bestCandyProgress = 0.0
    @AppStorage("bestFrozenProgress") private var bestFrozenProgress = 0.0
    @AppStorage("bestMagmaProgress") private var bestMagmaProgress = 0.0
    @AppStorage("routeRecordMigrated") private var routeRecordMigrated = false
    @State private var audio = GameAudio()
    @State private var audioInterrupted = false
    @State private var scene: GameScene?
    @State private var mission = Mission()
    @State private var selectedMission: MissionRoute?
    @State private var screen: Screen = .menu
    @State private var navigationPath: [Destination] = []
    @State private var paused = false
    @State private var showResetGame = false
    @State private var crown = 0.0
    @FocusState private var steeringFocused: Bool

    private enum Screen { case menu, flight }
    private enum Destination: Hashable { case guide, lab, stats, results }
    private let cyan = Color(red: 0.35, green: 0.95, blue: 0.94)
    private var rocketSkin: RocketSkin {
        let selected = RocketSkin(rawValue: rocketSkinRaw) ?? .classic
        return owns(selected) ? selected : .classic
    }
    private func owns(_ skin: RocketSkin) -> Bool {
        switch skin {
        case .classic: true
        case .blue: blueRocketOwned
        case .pink: pinkRocketOwned
        }
    }
    private func isUnlocked(_ route: MissionRoute) -> Bool {
        route.isUnlocked(candyDiscovered: candyDiscovered, frozenDiscovered: frozenDiscovered)
    }

    private var needsMissionConfirmation: Bool {
        MissionRoute.allCases.filter { isUnlocked($0) }.count > 1
    }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            ZStack {
                Color(red: 0.025, green: 0.035, blue: 0.10).ignoresSafeArea()
                switch screen {
                case .menu: menu
                case .flight: flight
                }
            }
            .navigationDestination(for: Destination.self) { destination in
                ZStack {
                    Color(red: 0.025, green: 0.035, blue: 0.10).ignoresSafeArea()
                    switch destination {
                    case .guide: guide
                    case .lab: lab
                    case .stats: stats
                    case .results: results
                    }
                }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active && screen == .flight { pause() }
            syncAudio()
        }
        .onAppear {
            // Earlier versions offered only Candy Planet, so their global best belongs there.
            if !routeRecordMigrated {
                bestCandyProgress = max(bestCandyProgress, bestProgress)
                routeRecordMigrated = true
            }
            // Earlier releases allowed every route; keep stages already completed.
            if bestCandyProgress >= 1 { candyDiscovered = true }
            if bestFrozenProgress >= 1 || bestMagmaProgress >= 1 {
                candyDiscovered = true
                frozenDiscovered = true
            }
            // A saved selection must still be owned; earlier Blue purchases stay owned.
            if !owns(RocketSkin(rawValue: rocketSkinRaw) ?? .classic) {
                rocketSkinRaw = RocketSkin.classic.rawValue
            }
            syncAudio()
        }
        .onDisappear { audio.suspend() }
        .onChange(of: screen) { _, _ in syncAudio() }
        .onChange(of: paused) { _, _ in syncAudio() }
        .onChange(of: musicEnabled) { _, _ in syncAudio() }
        .onChange(of: soundEffectsEnabled) { _, _ in syncAudio() }
        .onChange(of: musicVolume) { _, _ in syncAudio() }
        .onChange(of: effectVolume) { _, _ in syncAudio() }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { notification in
            guard let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
            if type == .began {
                audioInterrupted = true
                if screen == .flight { pause() }
                audio.suspend()
            } else {
                audioInterrupted = false
                syncAudio()
            }
        }
        .alert("Reset game?", isPresented: $showResetGame) {
            Button("Cancel", role: .cancel) { }
            Button("Erase all progress", role: .destructive, action: resetGame)
        } message: {
            Text("Erase records, Stardust, unlocked planets, rockets, upgrades, and settings? This cannot be undone.")
        }
    }

    private var menu: some View {
        ScrollViewReader { scroll in
            missionMenu
                .onChange(of: selectedMission) { _, route in
                    guard let route else { return }
                    withAnimation(.easeInOut(duration: 0.2)) {
                        scroll.scrollTo(route, anchor: .bottom)
                    }
                }
        }
    }

    private var missionMenu: some View {
        ScrollView {
            VStack(spacing: 7) {
                Text("ROCKET ADVENTURE")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .lineLimit(1).minimumScaleFactor(0.8)
                Text(needsMissionConfirmation ? "Choose a planet" : "Tap a planet to fly")
                    .font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                ForEach(MissionRoute.allCases, id: \.self) { route in
                    missionButton(route)
                        .id(route)
                }
                NavigationLink(value: Destination.lab) {
                    HStack {
                        Text("Rocket Lab")
                        Spacer()
                        Text("✦ \(totalStardust)")
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(cyan.opacity(0.10), in: RoundedRectangle(cornerRadius: 11))
                    .contentShape(RoundedRectangle(cornerRadius: 11))
                }
                .buttonStyle(.plain).foregroundStyle(cyan)
                NavigationLink(value: Destination.stats) {
                    Text("Flight records")
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 12)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .background(cyan.opacity(0.10), in: RoundedRectangle(cornerRadius: 11))
                        .contentShape(RoundedRectangle(cornerRadius: 11))
                }
                .buttonStyle(.plain).foregroundStyle(cyan)
                musicButton
                NavigationLink(value: Destination.guide) {
                    Text("Flight guide").font(.system(size: 11))
                }
                .buttonStyle(.plain).foregroundStyle(.secondary)
                if bestProgress > 0 {
                    Text("BEST \(Int(bestProgress * 100))%  ·  ✦ \(bestStardust)")
                        .font(.system(size: 9, design: .monospaced)).foregroundStyle(cyan)
                }
            }.padding(.horizontal, 8).padding(.top, 10)
        }
    }

    private func planetArt(_ name: String, size: CGFloat) -> some View {
        Image(decorative: name)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
    }

    private func missionButton(_ route: MissionRoute) -> some View {
        let unlocked = isUnlocked(route)
        let selected = unlocked && needsMissionConfirmation && selectedMission == route
        let launchesDirectly = unlocked && !needsMissionConfirmation
        let symbol = unlocked ? (launchesDirectly ? "play.circle.fill" : (selected ? "checkmark.circle.fill" : "chevron.right")) : "lock.fill"
        return VStack(spacing: 0) {
            Button {
                if launchesDirectly {
                    launch(route)
                } else {
                    selectedMission = route
                }
            } label: {
                HStack(spacing: 7) {
                    planetArt(route.planetImage, size: 26)
                        .opacity(unlocked ? 1 : 0.55)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(route.title)
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(unlocked ? .white : .gray)
                        Text(unlocked ? route.challenge : route.unlockHint)
                            .font(.system(size: 8, weight: .medium, design: .monospaced))
                            .foregroundStyle(unlocked ? cyan : .secondary)
                    }
                    Spacer(minLength: 2)
                    Image(systemName: symbol)
                        .font(.system(size: launchesDirectly || selected ? 19 : 12, weight: .semibold))
                        .foregroundStyle(unlocked ? cyan : .gray)
                        .frame(width: 20)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 9).padding(.vertical, 7)
                .frame(maxWidth: .infinity, minHeight: 47, alignment: .leading)
                .contentShape(RoundedRectangle(cornerRadius: 11))
            }
            .buttonStyle(.plain)
            .disabled(!unlocked)
            .accessibilityLabel(launchesDirectly ? "Fly to \(route.title)" : (unlocked ? route.title : "\(route.title), locked"))
            .accessibilityHint(unlocked ? route.challenge : route.unlockHint)
            .accessibilityAddTraits(selected ? .isSelected : [])

            if selected {
                Button {
                    launch(route)
                } label: {
                    Label("Play", systemImage: "play.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(cyan, in: RoundedRectangle(cornerRadius: 8))
                        .contentShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .padding([.horizontal, .bottom], 7)
                .accessibilityLabel("Play \(route.title)")
            }
        }
        .background(unlocked ? cyan.opacity(0.14) : .white.opacity(0.05),
                    in: RoundedRectangle(cornerRadius: 11))
        .overlay {
            RoundedRectangle(cornerRadius: 11)
                .strokeBorder(selected || launchesDirectly ? cyan.opacity(0.7) : .white.opacity(0.12), lineWidth: 1)
                .allowsHitTesting(false)
        }
    }

    private var flight: some View {
        GeometryReader { geometry in
            if let scene {
                ZStack {
                    SpriteView(scene: scene, isPaused: paused || scenePhase != .active, preferredFramesPerSecond: 30)
                        .ignoresSafeArea()
                        .focusable(!paused)
                        .focused($steeringFocused)
                        .digitalCrownRotation($crown, onChange: { event in
                            guard !paused else { return }
                            scene.steering = CGFloat(max(-1, min(1, event.velocity * 0.12)))
                        }, onIdle: { scene.steering = 0 })
                        .gesture(DragGesture(minimumDistance: 2)
                            .onChanged { value in
                                guard !paused else { return }
                                scene.drag(to: value.location.x / geometry.size.width)
                            }
                            .onEnded { _ in scene.endDrag() })
                        .allowsHitTesting(!paused)

                    // Readouts pass touches through to the flight surface.
                    VStack {
                        HStack(spacing: 2) {
                            HStack(spacing: 2) {
                                ForEach(0..<mission.maxLives, id: \.self) { i in
                                    Image(systemName: i < mission.lives ? "heart.fill" : "heart")
                                        .foregroundStyle(i < mission.lives ? .pink : .gray)
                                }
                            }
                            .offset(y: -17)
                            Spacer()
                            // Reserve the separate pause button's full touch target.
                            Color.clear.frame(width: 44, height: 44)
                        }
                        .font(.system(size: 10, weight: .bold))
                        .offset(y: -10)
                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .allowsHitTesting(false)

                    VStack {
                        HStack(alignment: .top) {
                            VStack(spacing: 4) {
                                SystemStatusRing(
                                    title: "Shield", icon: "shield.fill",
                                    progress: mission.shieldCharge,
                                    status: mission.shieldReady ? "READY" : "\(Int(ceil(mission.shieldCooldown)))s",
                                    tint: cyan, flashing: mission.impactNotice > 0 && mission.lastImpact == .shield
                                )
                                SystemStatusRing(
                                    title: "Laser", icon: "scope",
                                    progress: mission.weaponCharge,
                                    status: mission.weaponFlash > 0 ? "FIRING" : (mission.weaponReady ? "READY" : String(format: "%.1fs", mission.weaponCooldown)),
                                    tint: .orange, flashing: mission.weaponFlash > 0
                                )
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 8) {
                                Text("\(Int(mission.progress * 100))%")
                                    .font(.system(size: 10, weight: .bold))
                                    .monospacedDigit().foregroundStyle(cyan)
                                    .accessibilityLabel("Mission progress \(Int(mission.progress * 100)) percent")
                                HStack(spacing: 3) {
                                    Image(systemName: "sparkle")
                                    Text("\(mission.stardust)")
                                        .monospacedDigit()
                                }
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundStyle(.yellow)
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel("Stardust earned this flight")
                                .accessibilityValue("\(mission.stardust)")
                            }
                            .padding(.top, 12)
                        }
                        .padding(.top, 12)
                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .allowsHitTesting(false)

                    VStack {
                        HStack {
                            Spacer()
                            Button(action: pause) {
                                Image(systemName: "pause.fill")
                                    .font(.system(size: 12, weight: .bold))
                                    .offset(y: -10)
                                    // Keep the full touch target inside the safe area.
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Pause mission")
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .allowsHitTesting(!paused)

                    Text(mission.impactNotice > 0
                         ? (mission.lastImpact == .shield ? "SHIELD BLOCKED HIT" : "HIT · −1 HEART")
                         : "\(mission.region) · \(Difficulty.field(progress: mission.progress, route: mission.route))")
                        .font(.system(size: 8, weight: .semibold, design: .monospaced))
                        .foregroundStyle(mission.impactNotice > 0
                                         ? (mission.lastImpact == .shield ? cyan : .pink)
                                         : .white.opacity(0.5))
                        // Position against the display edge, including the bottom safe area.
                        .position(x: geometry.size.width / 2,
                                  y: geometry.size.height + geometry.safeAreaInsets.bottom - 10)
                        .allowsHitTesting(false)

                    if paused { pauseOverlay }
                }
                .frame(width: geometry.size.width, height: geometry.size.height)
            }
        }
    }

    private var musicButton: some View {
        Button {
            musicEnabled.toggle()
        } label: {
            Label(musicEnabled ? "Mute music" : "Unmute music",
                  systemImage: musicEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                .font(.system(size: 11, weight: .medium))
                .frame(maxWidth: .infinity, minHeight: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(cyan)
        .accessibilityValue(musicEnabled ? "Music on" : "Music muted")
    }

    private var pauseOverlay: some View {
        ZStack {
            Color.black.opacity(0.85).ignoresSafeArea()
            VStack(spacing: 10) {
                Text("FLIGHT PAUSED").font(.system(size: 15, weight: .black, design: .rounded))
                Button("Resume") {
                    audioInterrupted = false
                    scene?.resetClock()
                    scene?.isPaused = false
                    paused = false
                    steeringFocused = true
                }.tint(cyan).buttonStyle(.borderedProminent).foregroundStyle(.black)
                musicButton
                Button("End flight") { finish(scene?.mission ?? mission) }
                    .buttonStyle(.plain).font(.footnote).foregroundStyle(.secondary)
            }.padding(12)
        }
    }

    private var results: some View {
        ScrollView {
            VStack(spacing: 8) {
                if mission.arrived {
                    planetArt(mission.route.planetImage, size: 44)
                } else {
                    Image(rocketSkin.image).resizable().scaledToFit().frame(height: 40)
                }
                Text(mission.arrived ? "\(mission.route.title.uppercased())\nDISCOVERED" : "FLIGHT COMPLETE")
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .multilineTextAlignment(.center)
                Text(mission.arrived
                     ? (mission.route.next == nil ? "You reached every planet." : "The next planet is unlocked!")
                     : "Refuel. Rebuild. Fly again.")
                    .font(.system(size: 10)).foregroundStyle(.secondary)
                HStack {
                    metric("DISTANCE", "\(Int(mission.progress * 100))%")
                    Spacer()
                    metric("STARDUST", "✦ \(mission.stardust)")
                }.padding(.horizontal, 10)
                Text("FLIGHT REPORT")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(.secondary)
                HStack {
                    reportMetric("DESTROYED", mission.destroyed)
                    reportMetric("NEAR MISSES", mission.nearMisses)
                }
                HStack {
                    reportMetric("SHIELD SAVES", mission.shieldBlocks)
                    reportMetric("HULL HITS", mission.hullHits)
                }
                Text("AUTO SHOTS  \(mission.shotsFired)  ·  FLIGHT  \(Int(mission.elapsed))s")
                    .font(.system(size: 8, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                Button("Fly again") { launch(mission.route) }
                    .tint(cyan).buttonStyle(.borderedProminent).foregroundStyle(.black)
                if mission.arrived, let next = mission.route.next {
                    Button("Next: \(next.title)") { launch(next) }
                    .font(.system(size: 11, weight: .semibold))
                    .tint(cyan).buttonStyle(.bordered)
                }
                Button("Upgrade rocket") {
                    scene = nil
                    navigationPath.append(.lab)
                }
                    .font(.system(size: 11)).foregroundStyle(cyan)
                Button("All flight records") {
                    scene = nil
                    navigationPath.append(.stats)
                }
                    .font(.system(size: 11)).foregroundStyle(cyan)
            }.padding(.horizontal, 6)
        }
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(spacing: 3) {
            Text(title).font(.system(size: 8, weight: .bold, design: .monospaced)).foregroundStyle(.secondary)
            Text(value).font(.system(size: 18, weight: .bold, design: .rounded)).foregroundStyle(cyan)
        }
    }

    private func reportMetric(_ title: String, _ value: Int) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.system(size: 7, weight: .bold, design: .monospaced))
                .foregroundStyle(.secondary)
            Text("\(value)").font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(cyan)
        }
        .frame(maxWidth: .infinity)
        .padding(5)
        .background(cyan.opacity(0.08), in: RoundedRectangle(cornerRadius: 7))
    }

    private var stats: some View {
        ScrollView {
            VStack(spacing: 9) {
                HStack {
                    metric("FLIGHTS", "\(flightsCompleted)")
                    Spacer()
                    metric("ARRIVALS", "\(successfulArrivals)")
                }
                Text("TIME IN SPACE  \(flightSecondsTotal / 60)m \(flightSecondsTotal % 60)s")
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                HStack {
                    reportMetric("DESTROYED", obstaclesDestroyed)
                    reportMetric("NEAR MISSES", nearMissesTotal)
                }
                HStack {
                    reportMetric("SHIELD SAVES", shieldBlocksTotal)
                    reportMetric("✦ EARNED", stardustEarned)
                }
                Text("DISTANCE RECORDS")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(.secondary)
                recordRow(.candy, bestCandyProgress)
                recordRow(.frozen, bestFrozenProgress)
                recordRow(.magma, bestMagmaProgress)
                Button("Reset game") { showResetGame = true }
                    .font(.system(size: 11, weight: .semibold))
                    .tint(.red).buttonStyle(.bordered)
            }.padding(.horizontal, 6)
        }
        .navigationTitle("Flight Records")
    }

    private func recordRow(_ route: MissionRoute, _ progress: Double) -> some View {
        HStack(spacing: 5) {
            planetArt(route.planetImage, size: 16)
            Text(route.title)
            Spacer()
            Text("\(Int(progress * 100))%")
                .monospacedDigit().foregroundStyle(cyan)
        }
        .font(.system(size: 10, weight: .semibold))
        .padding(6)
        .background(cyan.opacity(0.08), in: RoundedRectangle(cornerRadius: 7))
    }

    private var lab: some View {
        ScrollView {
            VStack(spacing: 8) {
                Text("STARDUST BANK  ✦ \(totalStardust)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(cyan)
                Text("CHOOSE ROCKET").font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(.secondary)
                VStack(spacing: 6) {
                    ForEach(RocketSkin.allCases, id: \.self) { skin in
                        let owned = owns(skin)
                        Button {
                            chooseRocket(skin)
                        } label: {
                            HStack(spacing: 10) {
                                Image(skin.image).resizable().scaledToFit().frame(width: 32, height: 48)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(skin.title).font(.system(size: 11, weight: .semibold))
                                    Text(skin == rocketSkin ? "IN USE"
                                         : (owned ? "SELECT" : "BUY  ✦ \(skin.purchasePrice)"))
                                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                                        .foregroundStyle(skin == rocketSkin ? cyan : .secondary)
                                }
                                Spacer(minLength: 0)
                            }
                            .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
                            .padding(.horizontal, 10)
                            .background(skin == rocketSkin ? cyan.opacity(0.14) : .white.opacity(0.05),
                                        in: RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10)
                                .stroke(skin == rocketSkin ? cyan : .white.opacity(0.12), lineWidth: 1))
                            .contentShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                        .disabled(!owned && totalStardust < skin.purchasePrice)
                        .accessibilityAddTraits(rocketSkin == skin ? .isSelected : [])
                        .accessibilityHint(!owned
                                           ? "Purchase for \(skin.purchasePrice) Stardust. Upgrades start at level one."
                                           : "Select this rocket")
                    }
                }
                Text("UPGRADES FOR \(rocketSkin.title.uppercased())")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(.secondary)
                Text("Each rocket keeps its own upgrades")
                    .font(.system(size: 8)).foregroundStyle(.secondary)
                ForEach(RocketUpgrade.allCases, id: \.self) { upgrade in
                    let level = level(for: upgrade)
                    VStack(alignment: .leading, spacing: 3) {
                        Label("\(upgrade.title) Mk \(level + 1)", systemImage: upgrade.symbol)
                            .font(.system(size: 12, weight: .bold))
                        Text(upgrade.detail).font(.system(size: 9)).foregroundStyle(.secondary)
                        if let price = upgrade.price(for: level) {
                            Button("Upgrade  ✦ \(price)") { purchase(upgrade) }
                                .font(.system(size: 10, weight: .semibold))
                                .disabled(totalStardust < price)
                                .tint(cyan).buttonStyle(.bordered)
                        } else {
                            Text("MAX LEVEL").font(.system(size: 9, weight: .bold)).foregroundStyle(cyan)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(7)
                    .background(cyan.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
                }
            }.padding(.horizontal, 6)
        }
        .navigationTitle("Rocket Lab")
    }

    private func level(for upgrade: RocketUpgrade) -> Int {
        switch (rocketSkin, upgrade) {
        case (.classic, .hull): hullLevel
        case (.classic, .laser): laserLevel
        case (.classic, .shield): shieldLevel
        case (.blue, .hull): blueHullLevel
        case (.blue, .laser): blueLaserLevel
        case (.blue, .shield): blueShieldLevel
        case (.pink, .hull): pinkHullLevel
        case (.pink, .laser): pinkLaserLevel
        case (.pink, .shield): pinkShieldLevel
        }
    }

    private func chooseRocket(_ skin: RocketSkin) {
        if !owns(skin) {
            guard totalStardust >= skin.purchasePrice else { return }
            totalStardust -= skin.purchasePrice
            switch skin {
            case .classic: break
            case .blue: blueRocketOwned = true
            case .pink: pinkRocketOwned = true
            }
            audio.play(.upgrade)
        }
        rocketSkinRaw = skin.rawValue
    }

    private func purchase(_ upgrade: RocketUpgrade) {
        guard let price = upgrade.price(for: level(for: upgrade)),
              totalStardust >= price else { return }
        totalStardust -= price
        switch (rocketSkin, upgrade) {
        case (.classic, .hull): hullLevel += 1
        case (.classic, .laser): laserLevel += 1
        case (.classic, .shield): shieldLevel += 1
        case (.blue, .hull): blueHullLevel += 1
        case (.blue, .laser): blueLaserLevel += 1
        case (.blue, .shield): blueShieldLevel += 1
        case (.pink, .hull): pinkHullLevel += 1
        case (.pink, .laser): pinkLaserLevel += 1
        case (.pink, .shield): pinkShieldLevel += 1
        }
        audio.play(.upgrade)
    }

    private var guide: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Turn the Crown or drag to steer. Reach your chosen planet in two minutes.")
                Text("Reach Candy Planet to unlock Frozen Planet. Reach Frozen Planet to unlock Magma Planet.")
                Text("Buy Blue Comet or Pink Comet once in Rocket Lab. Upgrades belong to each rocket: a new rocket begins at Mk 1, while the others keep their own upgrades.")
                Text("LASER: always equipped. Fires automatically at destructible targets ahead. Its base recharge is 0.5 seconds; Rocket Lab upgrades make it faster. The laser icon flashes when a shot launches.")
                Text("SHIELD: blocks one collision, then recharges. Its base recharge is 8 seconds; upgrades make it faster. Another hit while it recharges costs one heart. Firing never drains your shield.")
                Text("The dotted rings fill as each system recharges. A full ring means it is ready; the icons flash when a shield blocks a hit or the laser fires.")
                Text("Cracked obstacles break in one shot. Two plates mean two shots. Avoid the heavy obstacles with an orange rim: lasers cannot destroy them.")
                Text("Candy starts fast and becomes dense. Frozen sends paired waves of drifting ice. Magma launches the fastest waves, and destroyed rocks often split into shards. Every route intensifies near the planet.")
                Text("Earn Stardust by destroying obstacles, narrowly dodging them, and arriving safely.")
                Toggle("Music", isOn: $musicEnabled).tint(cyan)
                if musicEnabled {
                    Text("Music volume")
                    Slider(value: $musicVolume, in: 0...1).tint(cyan)
                }
                Toggle("Sound effects", isOn: $soundEffectsEnabled).tint(cyan)
                if soundEffectsEnabled {
                    Text("Effects volume")
                    Slider(value: $effectVolume, in: 0...1).tint(cyan)
                }
                Toggle("Haptics", isOn: $haptics).tint(cyan)
                Text("BANK  ✦ \(totalStardust)").foregroundStyle(cyan)
                if candyDiscovered { Text("Candy Planet discovered ✓").foregroundStyle(cyan) }
                if let privacyURL = URL(string: "https://rocketadventure.victoralvarado.dev/privacy"),
                   let supportURL = URL(string: "https://rocketadventure.victoralvarado.dev/support") {
                    Link("Privacy Policy", destination: privacyURL)
                    Link("Support", destination: supportURL)
                }
            }.font(.system(size: 12)).padding(.horizontal, 6)
        }
        .navigationTitle("Flight Guide")
    }

    private func resetGame() {
        bestProgress = 0
        bestStardust = 0
        totalStardust = 0
        candyDiscovered = false
        frozenDiscovered = false
        haptics = true
        musicEnabled = true
        soundEffectsEnabled = true
        musicVolume = 0.35
        effectVolume = 0.65
        hullLevel = 0
        laserLevel = 0
        shieldLevel = 0
        rocketSkinRaw = RocketSkin.classic.rawValue
        blueRocketOwned = false
        blueHullLevel = 0
        blueLaserLevel = 0
        blueShieldLevel = 0
        pinkRocketOwned = false
        pinkHullLevel = 0
        pinkLaserLevel = 0
        pinkShieldLevel = 0
        bestCandyProgress = 0
        bestFrozenProgress = 0
        bestMagmaProgress = 0
        flightsCompleted = 0
        successfulArrivals = 0
        obstaclesDestroyed = 0
        nearMissesTotal = 0
        shieldBlocksTotal = 0
        stardustEarned = 0
        flightSecondsTotal = 0
        // Do not import pre-reset records again when the home screen reappears.
        routeRecordMigrated = true
        selectedMission = nil
        mission = Mission()
        scene = nil
        paused = false
        audioInterrupted = false
        crown = 0
        steeringFocused = false
        screen = .menu
        navigationPath.removeAll()
    }

    private func syncAudio() {
        audio.update(track: screen == .flight ? .forRoute(mission.route) : .welcome,
                     musicEnabled: musicEnabled, effectsEnabled: soundEffectsEnabled,
                     musicVolume: musicVolume, effectVolume: effectVolume,
                     audible: scenePhase == .active && !audioInterrupted && (screen != .flight || !paused))
    }

    private func launch(_ route: MissionRoute) {
        guard screen == .menu, isUnlocked(route) else { return }
        selectedMission = nil
        navigationPath.removeAll()
        audioInterrupted = false
        audio.play(.confirm)
        audio.restartJourney(for: route)
        let newScene = GameScene(size: CGSize(width: 198, height: 242))
        newScene.mission = Mission(route: route,
                                   hullLevel: level(for: .hull),
                                   laserLevel: level(for: .laser),
                                   shieldLevel: level(for: .shield))
        newScene.rocketSkin = rocketSkin
        newScene.scaleMode = .resizeFill
        newScene.prepare()
        newScene.haptics = haptics
        newScene.onFire = { [audio] in audio.play(.fire) }
        newScene.onEffect = { [audio] effect in audio.play(effect) }
        newScene.onUpdate = { mission = $0 }
        newScene.onFinish = { finish($0) }
        mission = newScene.mission
        crown = 0
        paused = false
        scene = newScene
        screen = .flight
        steeringFocused = true
    }

    private func pause() {
        guard screen == .flight else { return }
        paused = true
        scene?.isPaused = true
        scene?.resetClock()
        steeringFocused = false
    }

    private func finish(_ result: Mission) {
        guard screen == .flight else { return }
        mission = result
        paused = true
        scene?.isPaused = true
        bestProgress = max(bestProgress, result.progress)
        bestStardust = max(bestStardust, result.stardust)
        switch result.route {
        case .candy: bestCandyProgress = max(bestCandyProgress, result.progress)
        case .frozen: bestFrozenProgress = max(bestFrozenProgress, result.progress)
        case .magma: bestMagmaProgress = max(bestMagmaProgress, result.progress)
        }
        totalStardust += result.stardust
        stardustEarned += result.stardust
        flightsCompleted += 1
        if result.arrived { successfulArrivals += 1 }
        obstaclesDestroyed += result.destroyed
        nearMissesTotal += result.nearMisses
        shieldBlocksTotal += result.shieldBlocks
        flightSecondsTotal += Int(result.elapsed.rounded())
        candyDiscovered = candyDiscovered || (result.arrived && result.route == .candy)
        frozenDiscovered = frozenDiscovered || (result.arrived && result.route == .frozen)
        scene = nil
        screen = .menu
        navigationPath.append(.results)
    }
}

/// Independent charge for each system; readiness remains available to VoiceOver.
private struct SystemStatusRing: View {
    let title: String
    let icon: String
    let progress: Double
    let status: String
    let tint: Color
    let flashing: Bool

    private var fraction: Double { min(1, max(0, progress)) }
    private let dotCount = 12

    var body: some View {
        VStack(spacing: 2) {
            ZStack {
                Circle().fill(flashing ? tint.opacity(0.35) : .black.opacity(0.2))
                ForEach(0..<dotCount, id: \.self) { index in
                    Circle()
                        .fill(Double(index + 1) / Double(dotCount) <= fraction ? tint : tint.opacity(0.18))
                        .frame(width: 2.5, height: 2.5)
                        .offset(y: -13)
                        .rotationEffect(.degrees(Double(index) * 360 / Double(dotCount)))
                }
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(flashing ? .white : tint.opacity(fraction >= 1 ? 1 : 0.5))
                    .scaleEffect(flashing ? 1.2 : 1)
            }
            .frame(width: 30, height: 30)
            Text(title.uppercased())
                .font(.system(size: 7, weight: .bold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.7))
        }
        .frame(width: 36)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(status == "READY" ? "Ready" : (status == "FIRING" ? "Firing" : "Recharging, \(status) remaining"))
    }
}

#Preview { ContentView() }
