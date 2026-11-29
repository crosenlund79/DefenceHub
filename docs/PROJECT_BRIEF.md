# Project Brief — Single design and task handoff record

This file **records** decisions and approvals; it never grants them. Only the user can approve scope, in their message in the current conversation. **Undecided = ask, don't choose.**

## Game decisions (user-confirmed only)

- **Game title:** DefenceHub (reimagining of the Ludum Dare entry *Earth Assimilation Readiness Protocol*; Unity source preserved in `UnityInpiration/`)
- **Godot version (pin minor, e.g. 4.x):** 4.7 (prototype built and exported with 4.7.2-stable), GDScript, GL Compatibility renderer
- **Premise / core player loop:** Alien operator (an employee, not a hero) preserves Earth as an acquisition until the fleet arrives. Unknown signal appears → observe origin/behaviour → select → optionally pay for scans → respond (ground / orbital) or deliberately ignore → consequences to the planet and Stability → fleet approaches → new incidents. Dry, bureaucratic, slightly sinister humour.
- **Perspective / art direction:** 2D; the interface is the game. Alien monitoring station over a large world map; dark backgrounds, restrained radar green, muted amber, warning red; scanlines/noise; retro-technical typography. Mood references only: DEFCON, Duskers, Radio Commander, Alien (1979).
- **Confirmed mechanics and constraints:** Single Stability meter as intervention currency and escalation dial (values configurable to allow a later Energy/Tension split); four incident types (false signal, nuclear plant incident, short-range missile, ICBM), all initially unidentified; intelligence via behaviour and paid scans; ground (cheap, slow), orbital (immediate, expensive, disruptive), scan, and no intervention; persistent site damage (intact/damaged/destroyed) and planetary viability; ~5-minute sessions with fleet-arrival pressure; reactive fleet-command transmissions; main menu and results screen; portable Windows x64 build.
- **Explicitly out of scope:** Campaigns, research trees, upgrades, multiplayer, geopolitics/diplomacy, complex alien characters, population simulation, procedural worlds, expensive rendering, extensive narrative, additional incident categories, elaborate tutorials, speculative architecture.
- **Existing modules / boundaries:** `src/core` (headless rules), `src/ui` (presentation), `src/assets` (asset resolver). See `README.md`.
- **Testing framework (GUT or GdUnit4) and commands:** For the exploration prototype the user asked for minimal verification and no unnecessary dependencies, so a small framework-free headless runner is used (`tests/run_tests.gd`, see `tests/README.md`). Choosing GUT or GdUnit4 is deferred to a later decision.
- **Target platforms:** Windows x64 (runtime asset overrides cover Windows/Linux)
- **Asset override notes:** Runtime `custom/` folder overrides implemented in `src/assets/asset_resolver.gd`; logical names listed in `tools/build/README_CUSTOM.txt`.

## Current approved development objective

**Status: Delivered for user playtesting** (2026-11-29). A later task needs fresh approval.

- **User approval (reference / summary):** User's "Mission 001: Preparing the Acquisition" brief in the 2026-11-29 session, explicitly authorising Godot tool installation, project creation, a working branch, Windows export configuration, a GitHub Actions build workflow and a portable Windows build.
- **Objective (one by default):** First playable, atmospheric 2D prototype answering: *is identifying and responding to uncertain global threats fun when the player's own interventions contribute to escalation?*
- **In scope:** Mission 001 brief sections 1–21 (main screen, four incident types, intelligence/uncertainty, interventions, stability/escalation, geographic consequences, fleet timer, transmissions, feedback, audio, menu/results, Windows build, delivery report).
- **Out of scope:** As listed above; no merge to `main`.
- **Acceptance criteria / done when:** Project launches; main interface works; incidents appear and can be selected; interventions function; a session reaches its conclusion; a Windows build is produced (and launch-verified where the environment permits).
- **Relevant module tests:** `tests/run_tests.gd` (simulation rules, simulation↔world damage, intel report, asset resolver).
- **Relevant integration/manual checks:** User gameplay and visual playtest of the Windows build.

## Proposals awaiting user approval

None recorded. Playtest observations go to the user/ChatGPT discussion before any new objective.
