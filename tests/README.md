# Testing baseline (Godot 4)

Testing starts with the **first implemented module**, not with speculative starter-pack scaffolding.

- Pick **GUT or GdUnit4**, compatible with the pinned Godot 4.x minor version, once in `docs/PROJECT_BRIEF.md`.
- A **module** is an implemented component with one responsibility (usually `src/<module>/`). Give its essential logic headless automated tests where feasible.
- An **important interaction** is a contract between two or more modules that affects gameplay/state. Add automated integration tests for those contracts, updating them when either side changes.
- Visual, animation, audio and control **feel** also require a short, relevant **manual checklist**, since headless tests cannot establish quality of presentation.
- Document exact commands to run logic tests headlessly, and keep tests practical. Do not claim tests passed if Godot, the runner or dependencies are unavailable; state **not run and why**.
- Asset resolver tests must cover override precedence, missing/invalid fallback, supported formats and override-root selection, using an injected temporary folder (see `assets/README.md`). Exported-game verification follows guideline 4; if no export was approved, report it as pending.

## DefenceHub commands

The Mission 001 prototype uses a small framework-free runner (user asked for minimal verification and no extra dependencies; GUT/GdUnit4 choice deferred):

```bash
godot --headless --path . --import
godot --headless --path . -s tests/run_tests.gd
```

Exit code 0 means all checks passed. The "Failed to load image" error printed during the run is expected (it comes from the invalid-override test). Exported-build override verification (change a file in `custom/` next to the `.exe` and restart) is a manual check.
