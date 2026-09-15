# Rocket Adventure for Apple Watch

First playable prototype: a two-minute flight from Earth to Candy Planet, built with SwiftUI and SpriteKit at 30 FPS.

## Play

Open `RocketAdventureWatch.xcodeproj` in Xcode 27. Select the **RocketAdventureWatch Watch App** scheme and a watchOS 26 or newer simulator, then run. For a physical Watch, configure your signing team.

- **Turn the Digital Crown** or **drag horizontally** to steer.
- Lasers automatically fire at destructible obstacles ahead.
- The laser recharges independently for 0.5 seconds after each shot; its indicator flashes FIRING and the ship shows a muzzle flash.
- The shield absorbs one impact, then recharges independently for 8 seconds. A hit while it recharges costs one of three hearts. Shooting cannot drain the shield.
- Each dotted ring is labeled LASER or SHIELD, with READY or a recharge countdown. Impact messages distinguish shield protection from heart loss.
- Impacts grant 1.2 seconds of immunity.
- Orange-rimmed rocks and lollipops cannot be destroyed.
- Destroy obstacles for 3 Stardust, narrowly dodge for 5, and arrive for a 100 Stardust bonus.
- Tap pause to resume or end a flight. Leaving the app pauses the mission and requires an explicit resume.

Mission records, total Stardust, Candy discovery, and haptic preference persist locally. Ending a flight banks its earned Stardust. Progress within an active flight is not restored after app termination.

## Structure

- `Mission.swift`: deterministic weapon/shield recharge, health, distance, and reward rules.
- `GameScene.swift`: procedural scenery, obstacles, steering, targeting, projectiles, collision checks, and effects.
- `ContentView.swift`: launch screen, guide, HUD, lifecycle pause, results, and local records.
- `GameAudio.swift`: looping screen music, laser sound, mute preferences, and audio session handling.
- `Tests/main.swift`: executable checks for core mission rules.

## Verify

```sh
swiftc -module-cache-path /tmp/rocket-swift-cache \
  'RocketAdventureWatch Watch App/Mission.swift' Tests/main.swift \
  -o /tmp/rocket-mission-tests
/tmp/rocket-mission-tests

xcodebuild -project RocketAdventureWatch.xcodeproj \
  -scheme 'RocketAdventureWatch Watch App' \
  -destination 'generic/platform=watchOS Simulator' \
  -derivedDataPath /tmp/RocketAdventureBuild \
  CODE_SIGNING_ALLOWED=NO build
```

Verified: watchOS simulator Debug build, simulator installation and launch, and mission rule checks. UI automation could not inspect Device Hub, so visual layout, Crown feel, gameplay balance, and real-device haptics/battery still need hands-on testing.

## Prototype scope

Includes the Earth-to-Candy route, three Candy obstacle variants, independent automatic weapons/shields, and saved records. Your supplied rocket, flame, and two particle images replace the prototype ship. Other scenery still mixes procedural shapes with emoji. Additional worlds, purchasable upgrades, remaining artwork, and an App Store icon are future work.

## Custom assets and audio

The supplied assets are copied into the app, so the build does not depend on the external assets folder. Images live in `Assets.xcassets`; audio lives in `Audio`. Originals are unchanged.

- `main-rocket.svg`: vector ship in flight, welcome screen, and unsuccessful flight results.
- `rocket-flames.png`: animated engine flame.
- `flame-particle-small.png` and `flame-particle-large.png`: lightweight exhaust particles.
- `welcome-song.mp3`: loops in mission control, the guide, and results.
- `level-1-song.wav`: loops during flight; pauses and resumes with the mission.
- `fire-sound.mp3`: plays once per actual laser shot.

Music and sound effects have separate saved toggles in Flight guide. Audio pauses when the app is inactive; no background audio mode is enabled. Interruptions pause an active flight, which requires manual resume. Playback volume and output routing still need verification on a physical Watch. All three bundled audio files were verified to decode successfully.
