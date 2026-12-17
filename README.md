# MeowSprite 🐱

A lightweight, privacy-first **macOS Smart Desktop Pet** built in 100% native Swift 6 (`AppKit` + `SwiftUI` + CoreGraphics `Canvas`), inspired by NotiSprite.

## Highlights (`v1.0.0`)
- **3 Cute Chibi Cat Coat Themes:** Putih (*Snowy White*), Orange (*Ginger Tabby*), and Abu-abu Muda (*Light Silver Gray*), plus collars, headwear, and optional Pixel-Art mode.
- **Interactive Cursor Play:** Eye & head tracking, playful paw-batting, rub-to-pet purring with floating hearts, scruff pick-up & drag physics with gravity landing above the Dock, Laser Toy mode, and Polite Step-Aside.
- **4 Movement Modes & Smart Themes:** `Follow Cursor`, `Bottom / Dock Wanderer`, `Free Roam`, `Fixed Corner`, plus one-click `Work`, `Study`, `Gaming / DND`, and `Chill` presets and Ghost Mode (`⌥⌘G`).
- **8 Smart Notification Modules:** Focus/Pomodoro timer, Hydration/Stretch/20-20-20 Eye-Rest, Sleep Wind-Down, Open-Meteo Weather animations, native CPU & Battery monitoring, Apple Calendar + Local Events, Alarms & Quick Timer, and Bilingual (ID/EN) Daily Quotes.
- **Built-in Sprite Studio & Poke Friends:** Import custom GIF/PNG sprites (`.catsprite`), and send visiting cats to friends via offline `MeowCode` or local Wi-Fi Bonjour.
- **100% Local & Privacy-First:** No login, no ads, no analytics.

## Requirements
- macOS 14.0 (Sonoma) or newer (Apple Silicon & Intel)
- Swift 6 toolchain (Xcode or macOS Command Line Tools)

## Build, Test & Package Release

```bash
# Run unit tests (27 tests)
swift run MeowSpriteTests

# Build release app & archive versioned .app + GitHub Release .zip
./Scripts/build-app.sh

# Launch built app
open build/MeowSprite.app
```

## Release Versioning Workflow
1. Update the semantic version inside `VERSION` (e.g. `1.0.0` → `1.1.0`) and document changes in `CHANGELOG.md`.
2. Run `./Scripts/build-app.sh` — it reads `VERSION` and archives the signed app and zip into `releases/v<VERSION>/MeowSprite-v<VERSION>-macOS.zip` without overwriting previous local versions.
3. Publish a GitHub Release tagged `v<VERSION>` and attach `releases/v<VERSION>/MeowSprite-v<VERSION>-macOS.zip`.
