# Rocket Adventure for Apple Watch

A two-minute space flight built with SwiftUI and SpriteKit for watchOS 26. Start with Candy Planet, unlock Frozen by arriving at Candy, and unlock Magma by arriving at Frozen. Earn Stardust for Rocket Lab upgrades.

## Run and play

Open `RocketAdventureWatch.xcodeproj` in Xcode 27, select the **RocketAdventureWatch Watch App** scheme, and run on a watchOS 26 or newer Watch or simulator. A physical Watch needs a configured signing team.

- Turn the Digital Crown or drag horizontally to steer. The laser fires automatically at destructible targets ahead.
- When only one planet is unlocked, tap it to fly. With several available, tap a planet to select it, then tap the same card again when it shows the play icon. Locked planets show the destination you need to reach first.
- The shield blocks one collision, then recharges. Another collision during its recharge costs a heart. Laser and shield recharge independently; their dotted rings fill toward readiness, with each system name below its icon.
- Obstacles with a thick, bright outline cannot be destroyed. Candy starts fast and grows dense; Frozen adds frequent paired waves that drift sideways; Magma has the shortest gaps, the fastest debris, and frequent fragments from destroyed rocks. Each route increases its pressure near the destination.
- Destroy an obstacle for 3 Stardust, narrowly dodge one for 5, and arrive for a 100 Stardust bonus. Ended flights bank the Stardust earned.
- Rocket Lab spends banked Stardust on more hearts, quicker laser recharge, or quicker shield recharge. The three upgrade purchases double by tier: Shield costs 600/1,200/2,400; Laser 700/1,400/2,800; Hull 800/1,600/3,200. Classic is owned from the start. Blue Comet costs 2,000 Stardust and Pink Comet costs 3,000; each is bought once and can then be selected freely. Each rocket has its own upgrade levels and starts at Mk 1 without losing upgrades on other rockets.
- Pause to resume or end a flight. Leaving the app pauses the mission until you resume.
- Rocket Lab, Flight records, Flight guide, and flight results use watchOS `NavigationStack` navigation, including the standard system back control.

Flight reports show distance, Stardust, shots fired, obstacles destroyed, near misses, shield saves, and hull hits. Flight records save cumulative totals and a distance record for each destination. The **Reset game** button asks for confirmation, then clears all progress, Stardust, rockets, upgrades, unlocked destinations, and settings. Progress persists locally; an active flight is not restored after app termination.

## Code and assets

- `Mission.swift`: flight state, recharge, damage, rewards, and flight counters.
- `RocketLab.swift`: upgrade levels and prices.
- `RocketSkin.swift`: rocket art and Blue Comet purchase price.
- `Difficulty.swift`: separate route curves for speed, frequency, toughness, themed hazards, sideways drift, and fragmentation.
- `GameScene.swift`: routes, procedural scenery, ships, obstacles, steering, shots, and collisions.
- `ContentView.swift`: mission selection, Rocket Lab, HUD, guide, results, and saved records.
- `GameAudio.swift`: welcome music, a song for each route, event sounds, saved mute and volume settings, and audio interruptions.
- `Tests/main.swift`: executable checks for mission and difficulty rules.

The supplied PNG rocket art is in `Assets.xcassets`, including 1x/2x/3x sizes for Classic, Blue Comet, and Pink Comet. `Icon.png` is flattened and resized to the required 1024×1024 watchOS app icon. Audio is in `Audio`: `welcome-song.mp3` for menus; `level-1-song.wav` for Candy, `level-2-song.mp3` for Frozen, and `level-3-song.wav` for Magma; `fire-sound.mp3`; and WAV effects for collision, shield block, obstacle explosion, upgrades, and confirmation. Each route song loops until the flight ends or pauses. The build uses copied assets and does not depend on the external `assets` folder. Original source files are unchanged.

Music and effects have separate switches and volume sliders in Flight guide. Audio pauses when the app is inactive; interruptions pause the flight for manual resume.

## Verify

```sh
CLANG_MODULE_CACHE_PATH=/tmp/rocket-clang-cache SWIFT_MODULE_CACHE_PATH=/tmp/rocket-swift-cache \
  swiftc 'RocketAdventureWatch Watch App/Mission.swift' \
  'RocketAdventureWatch Watch App/RocketLab.swift' \
  'RocketAdventureWatch Watch App/Difficulty.swift' \
  'RocketAdventureWatch Watch App/RocketSkin.swift' Tests/main.swift \
  -o /tmp/rocket-mission-tests
/tmp/rocket-mission-tests

xcodebuild -project RocketAdventureWatch.xcodeproj \
  -scheme 'RocketAdventureWatch Watch App' \
  -destination 'generic/platform=watchOS Simulator' \
  -derivedDataPath /tmp/RocketAdventureBuild \
  CODE_SIGNING_ALLOWED=NO build
```

## Branch checkpoints

Each phase starts from the preceding phase and has its own commit. `main` stays at the known playable baseline (`8e6046e`). The branch chain is:

`main` → `codex/rocket-lab` → `codex/mission-variety` → `codex/progressive-difficulty` → `codex/visual-improvements` → `codex/audio-improvements` → `codex/results-statistics` → `codex/rocket-progression` → `codex/route-music` → `codex/remove-oval-sky` → `codex/menu-navigation-scores` → `codex/difficulty-identities` → `codex/challenge-close-icon` → `codex/native-watch-navigation`.

Check out any earlier branch to return to that completed stage. The latest branch includes all changes.
