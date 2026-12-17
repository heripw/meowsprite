# Changelog

All notable changes to **MeowSprite** are documented in this file.
Versioning follows [Semantic Versioning](https://semver.org/) (`MAJOR.MINOR.PATCH`).

## [1.0.0] - 2026-12-17 — Initial Release (Cat Edition)

### Added
- **3 Cute Chibi Cat Variants:** Snowy White (`Putih`), Ginger Tabby (`Orange`), and Light Silver Gray (`Abu-abu Muda`) rendered via a 60 FPS 2D Vector Rig (`CatCharacterRenderer`) with collars, headwear, contextual props, and optional retro Pixel-Art filter.
- **Rich Cursor Interactions:** Real-time eye & head tracking, proximity paw-batting, back-and-forth rub petting (`^ ω ^` + floating hearts), scruff pick-up & drag with velocity-driven pendulum physics and Dock gravity landing, polite step-aside, Laser Toy mode, and click/double-click/right-click menus.
- **4 Movement Modes:** `Follow Cursor`, `Bottom / Dock Wanderer`, `Free Roam`, and `Fixed Corner / Perch`.
- **8 Smart Notification Modules:**
  1. Focus / Pomodoro Timer (Work, Short Break, Long Break, Auto-Cycle, live Menu Bar & paw countdown badge)
  2. Break, Hydration & 20-20-20 Eye-Rest Reminders
  3. Sleep / Wind-Down Schedule
  4. Real-Time Weather Updates via Open-Meteo (zero API key, city search + optional CoreLocation) with contextual weather costumes & particles
  5. System Monitoring via native Darwin Mach (`host_statistics` CPU %) & IOKit (`IOPSCopyPowerSourcesInfo` Battery % & charging)
  6. Calendar Alerts via Apple EventKit + built-in Local Events
  7. Custom Alarms & Quick Countdown Timer
  8. Bilingual (Bahasa Indonesia & English) Daily Motivational Quotes
- **Ecosystem Features:** Smart Themes (`Work`, `Study`, `Gaming / DND`, `Chill`, `Custom`), Ghost Mode (`⌥⌘G`), Multi-Monitor selector, Launch at Login (`SMAppService`), Built-in **Sprite Studio** (GIF/PNG importer & `.catsprite` export/import), and serverless **Poke Friends** (`MeowCode` + opt-in Apple Bonjour Wi-Fi discovery).
- **Automated Unit Tests & Release Packaging:** 27 core unit tests (`swift run MeowSpriteTests`) and version-aware macOS `.app` / `.zip` bundler (`Scripts/build-app.sh`).
