# PZZZ — Engineering & GDScript Standards

Technical rules for scripts, scenes, shaders, external data files, and automated headless checks in this workspace.

---

## 1. Architecture & Layer Separation

```text
PZZZ/
├── assets/
│   └── branding/           # Custom SVG application icon
├── data/                   # External JSON configuration and definitions
│   ├── config/             # Grading company tables (PCA, VGS, CGA, LGA)
│   └── sets/               # Item catalog definitions
├── scripts/
│   ├── autoload/           # Global singletons (GameEvents, CardDatabase, AppSettings, DeskAudio)
│   ├── domain/             # Pure RefCounted models
│   ├── services/           # Pure RefCounted evaluation and generation logic
│   ├── utils/              # Orthonormal transform helpers (TransformAnimator)
│   ├── player/             # First-person motion rig and controller
│   ├── station/            # Desk station view & hover orchestrator
│   ├── room/               # Shared-primitive room geometry & preset applier
│   ├── cards/              # 3D presentation, LRU render cache, inspection, shelf
│   ├── packs/              # Articulated wrapper & stack reveal
│   ├── interactables/      # World interactables
│   └── ui/                 # HUD, overlays, and runtime graphics settings modal
│       └── hud/            # Self-contained HUD widgets (toasts, loupe, dashboard, bars) orchestrated by DeskHUD
├── scenes/                 # 3D scenes (.tscn)
├── shaders/                # Spatial shaders (.gdshader)
├── tests/                  # Automated headless test suite (run_tests.gd)
└── tools/                  # CLI verification scripts
```

### Strict Dependency Rules
1. **Pure Domain & Services:** Every script under `scripts/domain/` and `scripts/services/` must inherit from `RefCounted` (or `Resource`) and must never reference `Node`, `Node3D`, `Camera3D`, `MeshInstance3D`, or scene singletons.
2. **Decoupled Presentation:** 3D nodes read pure domain models for rendering and emit events via `GameEvents`; business formulas never live inside `Node3D` scripts.
3. **External JSON Data:** Tables, weights, multipliers, and catalog entries live in `data/` rather than hardcoded GDScript constants.
4. **PBR Energy Conservation in Spatial Shaders:** Inside `void light()` of `shader_type spatial`, divide `LIGHT_COLOR` by `PI` (`LIGHT_COLOR * (1.0 / PI) * ATTENUATION`) to match Godot 4 `StandardMaterial3D` radiance scaling.
5. **Orthonormal Transforms & Cache Cleanup:** Use `TransformAnimator` (`Quaternion.slerp`) for combined rotation/translation animations. Every class with static `Resource`/`Mesh`/`Material`/`Texture2D` caches must expose `clear_caches()` and be cleared before `quit()` in `tests/run_tests.gd`.

---

## 2. GDScript Static Typing Standards (Godot 4.7)
1. **Explicit static typing required** on all member variables, parameters, and return types.
2. **No `:=` on `Variant` expressions:** Never use `:=` with `JSON.parse_string()`, `dict.get()`, `dict[key]`, or `array[i]`. Always type explicitly (`var raw: Variant = ...`).
3. **Naming:** `snake_case` files/scenes, `PascalCase` `class_name`, `UPPER_SNAKE_CASE` constants/enums.
4. **Typed autoload access:** Fetch autoloads with their class (`var db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager`; likewise `CareerManager`, `AppSettingsManager`, `DeskAudioManager`) and call methods directly. Do not use `node.call("method", ...)`: a renamed method must fail at parse time, not silently.
5. **Headless hygiene:** Guard `Input.set_mouse_mode(...)`, `DisplayServer.window_set_icon(...)`, `RenderingServer.*` quality tweaks, and audio playback with `DisplayServer.get_name() != "headless"`. Free manually instantiated nodes before `quit()`.

---

## 3. Mandatory CLI Validation
On Windows, always invoke the console binary (`Godot_v4.7.2-stable_win64_console.exe`):
```powershell
powershell -ExecutionPolicy Bypass -File tools/verify.ps1
```
The script runs `--headless --import` followed by `--headless -s res://tests/run_tests.gd`. Exit code must be `0` with `0 FAIL` and zero leaked `ObjectDB`/RID instances.

---

## 4. Economy & Saves
1. **Balance check:** after changing card prices, hit weights, buyer/seller multipliers, fees, prospects or convention rules, run `tools/balance_sim.gd` (`--headless -s res://tools/balance_sim.gd -- 45 6 out.csv`). Targets: each pack worth ~75–85% of its price, and the `dealer` strategy must clearly beat `idle`, `ripper` and `blind` (including its worst seed).
2. **Save format changes:** bump `SaveService.SAVE_VERSION` and add a step to `SaveService.migrate()`; never make an older save unreadable. The first migration of a file leaves a `.v<N>.bak` copy.
3. **Dev tools never touch player saves:** scripts under `tools/` that run the game must call `CareerData.isolate_from_player_saves()` before changing career state. The same applies to `tests/run_tests.gd`: it redirects the three slots to `user://_test_slots/` (`SaveService.set_slots_dir_override`) and enables `SaveService.protect_player_saves`, which makes `SaveService.save_career()` and `delete_save()` refuse any write or delete on the real `career_save*.json` files. Never disable either in a test, and never pass `SaveService.DEFAULT_SAVE_PATH` or `get_slot_path()` results as scratch paths outside the suite's redirected slots.
4. **Shaders are not compiled headless:** `--headless` uses the dummy renderer, so `verify.ps1` cannot catch `.gdshader` errors. After editing any shader run `tools/shader_smoke.gd` with a window (see its header); it loads the studio on an isolated session and prints any `SHADER ERROR`.
