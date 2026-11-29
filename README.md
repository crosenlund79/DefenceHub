# DefenceHub

An alien monitoring terminal looking down on Earth — an acquisition that must survive until the fleet arrives. A reimagining of the Ludum Dare entry *Earth Assimilation Readiness Protocol* (original Unity source preserved in `UnityInpiration/`).

**Status:** Mission 001 "Preparing the Acquisition" — first playable prototype. Godot **4.7.2**, GDScript, Windows x64.

## Play

- **Windows build:** download the `DefenceHub-windows-x64` artifact from the latest *Windows build* run under GitHub Actions, unzip, run `DefenceHub.exe`.
- **From source:** open the folder in Godot 4.7.x and press Play (main scene `src/ui/main.tscn`).

| Input | Action |
| --- | --- |
| Mouse | Select signals on the map or in *Active tracks*; press console buttons |
| `1`/`Q` · `2`/`W` · `3`/`E` · `4`/`R` | Scan · Ground · Orbital · File: no action |
| `Tab` / `Shift+Tab` | Cycle tracks |
| `Esc` | Suspend operation |

## Layout

| Path | Responsibility |
| --- | --- |
| `src/core/` | Headless rules: `Simulation` (incidents, interventions, stability/escalation, evaluation), `World` (sites and damage), `Incident`, `IntelReport` (what the operator is shown), `CommandVoice` (fleet transmissions), `Balance` (every tunable number), `SiteData` (88 sites recovered from the original map) |
| `src/ui/` | Presentation: `main` (screen flow, CRT overlay), `MapView`, `GameScreen`, `MainMenu`, `ResultsScreen`, `Look` (palette/theme), `Widgets`, `AudioDirector` |
| `src/assets/` | `AssetResolver`: runtime `custom/` overrides with `template_` fallbacks |
| `assets/` | Default graphics, audio (original jam sounds + generated cues) and CC0 Pixel Operator fonts |
| `tests/run_tests.gd` | Headless checks (see `tests/README.md`) |
| `.github/workflows/windows-build.yml` | Imports, tests and exports the portable Windows build as an artifact |

**Balancing:** edit defaults in `src/core/balance.gd`. All values are provisional.

**Replacing art/audio:** drop files into `custom/graphics/` or `custom/audio/` (in the project, or next to the exported `.exe`) using the logical names listed in `tools/build/README_CUSTOM.txt`, then restart. Contract: `assets/README.md`.

## Build locally

```bash
godot --headless --path . --import
```

```bash
godot --headless --path . --export-release "Windows Desktop" build/windows/DefenceHub.exe
```

Requires the Godot 4.7.2 export templates (`windows_release_x86_64.exe`).

## Working rules

Development follows `CLAUDE.md` and `docs/GODOT_CLAUDE_GUIDELINES.md`; decisions and approvals are recorded in `docs/PROJECT_BRIEF.md`, deferred observations in `docs/BACKLOG.md`.
