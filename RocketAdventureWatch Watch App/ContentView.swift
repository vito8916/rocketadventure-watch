import SwiftUI
import SpriteKit
import AVFAudio

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("bestProgress") private var bestProgress = 0.0
    @AppStorage("bestStardust") private var bestStardust = 0
    @AppStorage("totalStardust") private var totalStardust = 0
    @AppStorage("candyDiscovered") private var candyDiscovered = false
    @AppStorage("hapticsEnabled") private var haptics = true
    @AppStorage("musicEnabled") private var musicEnabled = true
    @AppStorage("soundEffectsEnabled") private var soundEffectsEnabled = true
    @State private var audio = GameAudio()
    @State private var audioInterrupted = false
    @State private var scene: GameScene?
    @State private var mission = Mission()
    @State private var screen: Screen = .menu
    @State private var paused = false
    @State private var crown = 0.0
    @FocusState private var steeringFocused: Bool

    private enum Screen { case menu, flight, results, guide }
    private let cyan = Color(red: 0.35, green: 0.95, blue: 0.94)

    var body: some View {
        ZStack {
            Color(red: 0.025, green: 0.035, blue: 0.10).ignoresSafeArea()
            switch screen {
            case .menu: menu
            case .guide: guide
            case .flight: flight
            case .results: results
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active && screen == .flight { pause() }
            syncAudio()
        }
        .onAppear { syncAudio() }
        .onDisappear { audio.suspend() }
        .onChange(of: screen) { _, _ in syncAudio() }
        .onChange(of: paused) { _, _ in syncAudio() }
        .onChange(of: musicEnabled) { _, _ in syncAudio() }
        .onChange(of: soundEffectsEnabled) { _, _ in syncAudio() }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.didBecomeInactiveNotification)) { notification in
            guard let context = notification.userInfo?[AVAudioSession.deactivationContextKey] as? AVAudioSession.DeactivationContext,
                  context.source == .system else { return }
            audioInterrupted = true
            if screen == .flight { pause() }
            audio.suspend()
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.resumptionRecommendationNotification)) { notification in
            guard let context = notification.userInfo?[AVAudioSession.resumptionContextKey] as? AVAudioSession.ResumptionContext,
                  context.recommendation == .shouldResume else { return }
            audioInterrupted = false
            syncAudio()
        }
    }

    private var menu: some View {
        ScrollView {
            VStack(spacing: 9) {
                Text("✦  MISSION 01  ✦")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .tracking(2).foregroundStyle(cyan)
                Text("ROCKET\nADVENTURE")
                    .font(.system(size: 23, weight: .black, design: .rounded))
                    .multilineTextAlignment(.center).lineSpacing(-3)
                HStack(spacing: 14) {
                    Text("🌎").font(.system(size: 26))
                    Image("main-rocket")
                        .resizable().scaledToFit().frame(width: 21, height: 36)
                        .accessibilityLabel("Your rocket")
                    Text("🍭").font(.system(size: 26))
                }
                Text("Earth → Candy Planet")
                    .font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                Button(action: launch) {
                    Label("Launch", systemImage: "paperplane.fill").fontWeight(.bold)
                }.tint(cyan).buttonStyle(.borderedProminent).foregroundStyle(.black)
                musicButton
                Button("Flight guide") { screen = .guide }
                    .font(.system(size: 11)).buttonStyle(.plain).foregroundStyle(.secondary)
                if bestProgress > 0 {
                    Text("BEST \(Int(bestProgress * 100))%  ·  ✦ \(bestStardust)")
                        .font(.system(size: 9, design: .monospaced)).foregroundStyle(cyan)
                }
            }.padding(.horizontal, 8)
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
                            ForEach(0..<3) { i in
                                Image(systemName: i < mission.lives ? "heart.fill" : "heart")
                                    .foregroundStyle(i < mission.lives ? .pink : .gray)
                            }
                            Spacer()
                            Text("\(Int(mission.progress * 100))%")
                                .monospacedDigit().foregroundStyle(cyan)
                                .accessibilityLabel("Mission progress \(Int(mission.progress * 100)) percent")
                            // Reserve the separate pause button's full touch target.
                            Color.clear.frame(width: 44, height: 44)
                        }
                        .font(.system(size: 10, weight: .bold))
                        .offset(y: -10)
                        HStack(alignment: .top) {
                            VStack(spacing: 8) {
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
                        Spacer()

                    }
                    .padding(.horizontal, 10)
                    .padding(.bottom, 4)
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
                         : mission.region)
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
                    Text("🍭").font(.system(size: 35))
                } else {
                    Image("main-rocket").resizable().scaledToFit().frame(height: 40)
                }
                Text(mission.arrived ? "CANDY PLANET\nDISCOVERED" : "FLIGHT COMPLETE")
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .multilineTextAlignment(.center)
                Text(mission.arrived ? "A sweet new world awaits." : "Refuel. Rebuild. Fly again.")
                    .font(.system(size: 10)).foregroundStyle(.secondary)
                HStack {
                    metric("DISTANCE", "\(Int(mission.progress * 100))%")
                    Spacer()
                    metric("STARDUST", "✦ \(mission.stardust)")
                }.padding(.horizontal, 10)
                Button("Fly again", action: launch)
                    .tint(cyan).buttonStyle(.borderedProminent).foregroundStyle(.black)
                Button("Mission control") { scene = nil; screen = .menu }
                    .font(.system(size: 11)).buttonStyle(.plain).foregroundStyle(.secondary)
            }.padding(.horizontal, 6)
        }
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(spacing: 3) {
            Text(title).font(.system(size: 8, weight: .bold, design: .monospaced)).foregroundStyle(.secondary)
            Text(value).font(.system(size: 18, weight: .bold, design: .rounded)).foregroundStyle(cyan)
        }
    }

    private var guide: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("FLIGHT GUIDE").font(.system(size: 17, weight: .black, design: .rounded))
                Text("Turn the Crown or drag to steer. Reach Candy Planet in two minutes.")
                Text("LASER: always equipped. Fires automatically at destructible targets ahead, then recharges for 0.8 seconds. FIRING flashes when a shot launches.")
                Text("SHIELD: blocks one collision, then recharges for 8 seconds. Another hit while it recharges costs one heart. Firing never drains your shield.")
                Text("The dotted rings fill as each system recharges. READY means it can act; a countdown means it is recharging.")
                Text("Avoid orange-rimmed rocks and lollipops: lasers cannot destroy them.")
                Text("Earn Stardust by destroying obstacles, narrowly dodging them, and arriving safely.")
                Toggle("Music", isOn: $musicEnabled).tint(cyan)
                Toggle("Sound effects", isOn: $soundEffectsEnabled).tint(cyan)
                Toggle("Haptics", isOn: $haptics).tint(cyan)
                Text("BANK  ✦ \(totalStardust)").foregroundStyle(cyan)
                if candyDiscovered { Text("Candy Planet discovered ✓").foregroundStyle(cyan) }
                Button("Back") { screen = .menu }
            }.font(.system(size: 12)).padding(.horizontal, 6)
        }
    }

    private func syncAudio() {
        audio.update(track: screen == .flight ? .journey : .welcome,
                     musicEnabled: musicEnabled, effectsEnabled: soundEffectsEnabled,
                     audible: scenePhase == .active && !audioInterrupted && (screen != .flight || !paused))
    }

    private func launch() {
        audioInterrupted = false
        audio.restartJourney()
        let newScene = GameScene(size: CGSize(width: 198, height: 242))
        newScene.scaleMode = .resizeFill
        newScene.prepare()
        newScene.haptics = haptics
        newScene.onFire = { [audio] in audio.playFire() }
        newScene.onUpdate = { mission = $0 }
        newScene.onFinish = { finish($0) }
        mission = Mission()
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
        totalStardust += result.stardust
        candyDiscovered = candyDiscovered || result.arrived
        screen = .results
    }
}

/// Independent charge, a named system, and an explicit ready/countdown state.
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
            Text(title.uppercased())
                .font(.system(size: 6, weight: .bold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.7))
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
            Text(status)
                .font(.system(size: 7, weight: .bold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(tint)
        }
        .frame(width: 36)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(status == "READY" ? "Ready" : (status == "FIRING" ? "Firing" : "Recharging, \(status) remaining"))
    }
}

#Preview { ContentView() }
