# Decision Log

> **Claude sessions: read this whole file before resuming work.** Then read `docs/GDD.md`.
> It is append-only. To change a decision, add a new entry that supersedes the old one, and set the old entry's status to `Superseded by D-xxx`. Never rewrite history.
> Format: **ID, title**, then Date / Decision / Why / Consequences / Status.
> Roles: the **Game Director** (the human project owner) has final say on design, art and scope. **Claude** is lead developer and shares art duties.

---

### D-001 — Project scope
- **Date:** 2026-11-20
- **Decision:** PinGames is one bundle of arcade-inspired games for PC virtual pinball cabinets on Windows and Linux. The first three are a super-scaler racer (OutRun / Chase HQ style), a block breaker (Arkanoid style) and a vertical shmup (1943 / Raiden style). The games are *inspired by* those genres. We do not recreate their names, characters, art, music or levels.
- **Why:** These are the director's goals.
- **Consequences:** All assets are self-made (AI-generated) or royalty-free, and every asset's license is tracked in `assets/CREDITS.md`.
- **Status:** Accepted

### D-002 — Engine: Godot 4.7.2 + GDScript
- **Date:** 2026-11-20
- **Decision:** Use Godot 4.7.2 stable with GDScript. The binary lives at `C:\Users\Phoenixfox\Dev\Godot\Godot_v4.7.2-stable_win64(_console).exe`, and scripts can override it with the `GODOT_BIN` environment variable.
- **Why:** Godot opens native windows on chosen monitors (three.js in a browser can't do this reliably). It also has 3D with custom shaders, Win/Linux export, and is quick to iterate on in GDScript.
- **Consequences:** Export templates for 4.7.2 aren't installed yet; packaging is handled in M5.
- **Status:** Accepted

### D-003 — One app: game picker + `--game` CLI
- **Date:** 2026-11-20
- **Decision:** There is one executable. It opens on an attract/picker screen. `--game=<id>` launches a game directly. When launched that way, Exit quits the whole app instead of going back to the picker.
- **Why:** This supports both standalone use and cabinet frontends (PinUP Popper, PinballX), which launch one entry per game and expect the process to exit.
- **Consequences:** Every game is a module the shell loads (D-010).
- **Status:** Accepted

### D-004 — No-editor workflow
- **Date:** 2026-11-20
- **Decision:** The director never opens the Godot editor. Everything is authored as text:
  - `project.godot` is edited by hand.
  - Scenes are built in code, or written as small `.tscn` files.
  - Settings live in `pingames.cfg`.
  - Imports, runs, tests and exports happen through `scripts/`.
- **Why:** This is the director's requirement, and it keeps every change reviewable in git.
- **Consequences:** Don't add workflows that depend on the editor, such as editor-only import settings or tool scripts that must run in the editor. Input actions are created at runtime, not in `project.godot`.
- **Status:** Accepted

### D-005 — Rotation happens in-engine
- **Date:** 2026-11-20
- **Decision:** TABLE and BACKGLASS each render into a `SubViewport` at a fixed base size. TABLE is 1080x1920 (portrait), BACKGLASS is 1920x1080, and the DMD is at its dot resolution. A `ScreenView` control (`core/screen_view.gd`) draws each viewport into its OS window, fitted and rotated clockwise by 0, 90, 180 or 270 degrees.
- **Why:** Cabinet monitors are often left in landscape mode in Windows. Rotating inside the engine avoids depending on OS display rotation and matches how VPX works.
- **Consequences:** Games always author content in base coordinates. With `table_rotation = -1` (auto), the table is rotated 270 when its monitor is landscape.
- **Status:** Accepted

### D-006 — Screen layouts
- **Date:** 2026-11-20
- **Decision:** There are three layouts, set by `display.layout` or `--layout`:
  - `3screen`: TABLE is the main window (fullscreen). BACKGLASS and DMD each get a borderless window on their own monitor.
  - `2screen`: the DMD is drawn as a region of the BACKGLASS window (`display.dmd_region`).
  - `windowed`: see D-013.

  Monitor indexes and rotations are in `pingames.cfg`. A Display Setup wizard in the operator menu (M1) will set them using cabinet buttons only.
- **Why:** These cover the 2- and 3-monitor cabinet setups the director asked for, plus desktop development.
- **Consequences:** Secondary windows are `unfocusable`, so keyboard focus stays on TABLE. Input is read from the global `Input` singleton anyway (D-007). The original plan's single-window `dev` layout was dropped in favour of D-013.
- **Status:** Accepted

### D-007 — Logical input actions; 2+1 baseline
- **Date:** 2026-11-20
- **Decision:**
  - Gameplay reads only these logical actions through the `CabinetInput` autoload: `flip_l`, `flip_r`, `magna_l`, `magna_r`, `launch`, `start`, `coin`, `exit`.
  - Every game must be fully playable with `flip_l`, `flip_r` and `launch`. Magna saves are optional extras.
  - Start and Exit are guaranteed to exist.
  - Default bindings were superseded by D-019.
  - Bindings are text strings in `pingames.cfg [input]`, for example `key:Shift@left`, `joy:9` or `axis:4+`.
- **Why:** Cabinets differ, and the director's cabinet uses both a keyboard encoder and a HID board. There is no mouse or keyboard at play time.
- **Consequences:** Remapping goes into the operator menu in M1. Analog plunger and nudge input aren't supported yet; they can be added later as optional actions.
- **Status:** Accepted

### D-019 — Default bindings set by the director (refines D-007)
- **Date:** 2026-11-20
- **Decision:** These are the default bindings:

  | Action | Keyboard | Controller |
  |---|---|---|
  | flip_l | Left Shift | L1 (`joy:9`) |
  | flip_r | Right Shift | R1 (`joy:10`) |
  | magna_l | Left Ctrl | L2 (`axis:4+`) |
  | magna_r | Right Ctrl | R2 (`axis:5+`) |
  | launch | Space | Cross (`joy:0`) |
  | start | Enter | Circle (`joy:1`) |
  | exit | Backspace | Square (`joy:2`) |
  | coin | 5 | — |

- **Why:** The director specified them.
- **Consequences:** Claude assumed launch, start and exit follow the order the director listed them in. Confirm on the cabinet. The keys are deliberately not VPX's defaults (Enter for launch, Esc for exit).
- **Status:** Accepted

### D-008 — DMD output sinks
- **Date:** 2026-11-20
- **Decision:** The `Dmd` autoload owns a viewport at dot resolution (default 128x32, configurable). Its output goes to one of three sinks:
  - `window`: its own window, drawn with the `dmd_dots.gdshader` dot effect.
  - `backglass`: a region of the backglass window.
  - `hardware`: real LED DMDs such as ZeDMD or Pin2DMD, reached through libdmdutil's `dmdserver` over TCP (default port 6789).
- **Why:** GDScript can't talk to serial or USB DMD libraries directly, and `dmdserver` already supports the common devices.
- **Consequences:** `core/dmd/hardware_sink.gd` is a stub. **Verify the `dmdserver` protocol before implementing it (M5).** Shared DMD content should look good in monochrome.
- **Status:** Accepted (hardware part pending verification)

### D-009 — Translations loaded at runtime from CSV
- **Date:** 2026-11-20
- **Decision:**
  - All visible text uses `tr("KEY")`.
  - Keys live in `core/locale/strings.csv`, with a `keys` column and then one column per locale. Lines starting with `#` are comments.
  - The `I18n` autoload parses every CSV in `res://core/locale/` and `user://locale/` at runtime.
  - Only English ships for now.
- **Why:** New languages can be added as plain files, with no editor or import step. A test checks that every key used in code exists.
- **Consequences:** Godot also auto-imports the CSV into `*.translation` files. Those are git-ignored and unused. **The M5 export preset must include `*.csv` as non-resource files.** Fonts must cover the glyphs of future languages.
- **Status:** Accepted

### D-010 — Game module contract
- **Date:** 2026-11-20
- **Decision:**
  - Each game is `games/<id>/game.gd` and starts with `extends "res://core/game_module.gd"`. It overrides `get_info()`, `start(players)` and `on_action(action, pressed)`, and emits `score_changed` and `finished`.
  - Visual nodes are added with `add_to_table()` and `add_to_backglass()`, so they're cleaned up when the game ends.
  - Games are registered in `shell/main.gd` (`GAMES`).
  - **No `class_name`.** Scripts extend each other by path.
- **Why:** Godot's global class cache is built by the editor or the import step. Path-based `extends` always works from the command line.
- **Consequences:** A shared game module may not change another game's files.
- **Status:** Accepted

### D-011 — Repository and binary assets
- **Date:** 2026-11-20
- **Decision:** The code is in a private GitHub repo, `darkphoenixfox/PinGames`, on branch `main`. Binary assets (images, audio, models, fonts) are stored with Git LFS, as set in `.gitattributes`.
- **Why:** The director asked for this. LFS keeps clones small as AI-generated assets pile up.
- **Consequences:** Run `git lfs install` once on every machine that clones the repo.
- **Status:** Accepted

### D-012 — Art direction is chosen per game
- **Date:** 2026-11-20
- **Decision:** Each game picks its own visual style, set in its GDD section. Only the shell UI, the DMD style and the attract presentation are shared. The target fidelity is 3D models (cel-shaded or retro shaders allowed) mixed with scaled sprites.
- **Why:** The director chose this.
- **Status:** Accepted

### D-013 — `windowed` layout is the current default
- **Date:** 2026-11-20
- **Decision:** For now, all testing happens on one ultrawide monitor (5120x1440). `windowed` opens three separate OS windows on `display.windowed_monitor`, sized automatically from the usable area:
  - TABLE: 9:16 at full height, on the left.
  - BACKGLASS: 16:9, to the right of TABLE.
  - DMD: 4:1, under the BACKGLASS.
- **Why:** The director asked for this during M0.
- **Consequences:** The default `display.layout` is `windowed`. Switch to `3screen` or `2screen` when testing on the cabinet.
- **Status:** Accepted

### D-014 — Free play by default; coin mode is an operator option
- **Date:** 2026-11-20
- **Decision:** `operator.free_play = true`. When it is false, the `coin` action adds credits and Start uses one. The DMD shows FREE PLAY or INSERT COIN to match.
- **Status:** Accepted (credit logic arrives in M1)

### D-015 — Resolution and render scale
- **Date:** 2026-11-20
- **Decision:** The playfield monitor's resolution is unknown, so the app supports any resolution. TABLE's base coordinates are 1080x1920. `display.render_scale = "auto"` sizes the TABLE render target to match the output, clamped between 0.5x and 2x (2160x3840 at most). A number overrides it.
- **Why:** This covers 1080p and 4K playfields, and lets slower cabinet PCs render at a lower resolution.
- **Status:** Accepted

### D-016 — First vertical slice: block breaker
- **Date:** 2026-11-20
- **Decision:** After the core shell (M1), build the block breaker to completion first (M2), then the shmup (M3), then the racer (M4).
- **Why:** It has the simplest mechanics, so it proves the shared systems fastest. The racer is the highest technical risk, so it comes last, once the core is stable.
- **Status:** Accepted

### D-017 — Visual verification without a human
- **Date:** 2026-11-20
- **Decision:** `--screenshot=<dir>` waits 30 frames, saves `table.png`, `backglass.png`, `dmd.png` and `window_table.png`, then quits. Claude sessions use it, together with `scripts/test.ps1`, to check changes.
- **Status:** Accepted

### D-018 — Autoloads and their order
- **Date:** 2026-11-20
- **Decision:** The autoloads are `Config`, then `I18n`, `CabinetInput`, `Dmd` and `Screens`, in that order (`Screens` uses `Dmd`). They also load when running `--script` tests, so the tests import only the pure helpers in `core/util/`, which don't reference any autoload.
- **Status:** Accepted

### D-020 — 3D models come from Meshy as .glb
- **Date:** 2026-11-20
- **Decision:** 3D models are generated with Meshy and exported as `.glb` (binary glTF 2.0). The pipeline is in `docs/GDD.md` §8:
  - Files go in `assets/models/<game or shared>/<name>.glb`.
  - Godot imports them from the command line (`scripts/test.ps1` runs the import).
  - Code loads them as `PackedScene`.
  - Any per-game look, such as a cel or retro shader, is applied in code by overriding materials at runtime. Exported files are never edited by hand.
- **Why:** The director chose this. Godot supports glTF natively, so the no-editor workflow (D-004) keeps working.
- **Consequences:**
  - Export from Meshy at reduced polycount, because the cabinet GPU is unknown (D-015). See the §8 budgets.
  - Change import options by editing the `.glb.import` text file, never through the editor.
  - Each model gets a row in `assets/CREDITS.md` recording the Meshy plan or license it was made under, because the license terms depend on the plan.
  - Animated models (Meshy rigging) are allowed. Animations are played by name from code.
- **Status:** Accepted

### D-021 — Block breaker: flippers, multiple paddles, multi-floor stages
- **Date:** 2026-11-20
- **Decision:** Some stages have pinball flippers worked by the flipper buttons, placed anywhere in the stage. The same button moves the paddle and fires that side's flipper at the same moment. Some stages have several paddles at different heights, all moving together. Some stages are multi-floor and taller than the screen: the camera follows the ball, and a ball that drops off an upper floor falls to the floor below. These replace the earlier "flipper bumpers below the paddle" proposal.
- **Why:** The director's design.
- **Consequences:** The stage file format must support several floors, and paddles and flippers on each floor. Flippers need proper physics against the ball (rotating kinematic bodies with speed transferred to the ball). The camera system must handle tall stages. See GDD §5.1.
- **Status:** Accepted

### D-022 — Shmup: horizontal-only movement, fire and bomb controls
- **Date:** 2026-11-20
- **Decision:** The ship moves only left and right, on the flippers. On 2+1 cabinets it fires automatically. On 4+1 cabinets, holding either magna save fires manually. Holding both flippers for 3 seconds sets off a bomb, with a buildup effect and sound; letting go early cancels it. Launch has no role yet (still open). Cabinet type comes from `operator.cabinet_buttons` (`auto`/`2`/`4`). `auto` is proposed: start with auto-fire and switch to manual on the first magna save press.
- **Why:** The director's design. It keeps the game fully playable on 2+1 cabinets.
- **Status:** Partly superseded by D-546 (fire is always automatic; the bomb is on both flippers or a magna save)

### D-023 — Music comes from mixed sources; the game plays OGG only
- **Date:** 2026-11-20
- **Decision:** Music comes from AI-generated tracks, tracker modules and royalty-free packs. The game only ever plays OGG Vorbis. Tracker modules are committed as source files under `assets/audio/src/` and rendered to OGG with `openmpt123` by a script (to be written in M1 or M6).
- **Why:** The director wants a mix of all three. Rendering to OGG avoids a native GDExtension module player, which would complicate the no-editor, cross-platform builds.
- **Consequences:** Every track needs a row in CREDITS.md. Loop points are set in OGG import options (in the `.import` text file) or in code.
- **Status:** Accepted

### D-024 — Operator menu access approved
- **Date:** 2026-11-20
- **Decision:** Open the operator menu by holding Start + Exit for 3 seconds, or by holding Exit for 5 seconds on the picker.
- **Status:** Accepted

### D-025 — Shmup: Launch stays unassigned
- **Date:** 2026-11-20
- **Decision:** Sky Striker uses only the flippers (movement, and both held for the bomb) and the magna saves (manual fire on 4+1 cabinets). Launch has no gameplay role.
- **Why:** The director's call. Players won't have time to move a hand to Launch while dodging.
- **Status:** Accepted

### D-026 — The DMD is full colour, with a single colour per dot
- **Date:** 2026-11-20
- **Decision:** The DMD simulates an RGB LED panel such as ZeDMD. Every dot shows exactly one colour at a time: the colour of its source pixel, with no sub-dot blending. Games and the shell may use any colours. A shared palette (`Dmd.ORANGE/YELLOW/CYAN/RED/GREEN/WHITE/DIM`) keeps the bundle consistent. Setting `dmd.mono = true` (the operator's "DMD STYLE" option) switches to a classic single-colour plasma look, where everything is tinted `dmd.color` by brightness.
- **Why:** The director's requirement.
- **Consequences:** `dmd_dots.gdshader` samples each dot's centre pixel. The hardware sink (M5) must send RGB frames, which RGB panels such as ZeDMD support. Monochrome panels need a colour-to-shade conversion.
- **Status:** Accepted

### D-027 — Built-in 5x7 dot font for the DMD
- **Date:** 2026-11-20
- **Decision:** DMD text is drawn dot by dot with a built-in 5x7 font (`core/dmd/dot_font.gd`) at 1x or 2x size. The font is uppercase only, and accented Latin letters fold to their base letter. Ñ has its own glyph. Text too wide for the DMD scrolls as a marquee automatically.
- **Why:** It needs no font asset or licence, the dots stay crisp, and long translations stay legible.
- **Consequences:** Languages that aren't Latin-based (CJK, Cyrillic and so on) will need a pixel font asset rendered into the DMD viewport. Revisit this when such a language is requested. DMD strings in `strings.csv` should be ≤ 21 characters, or they will scroll.
- **Status:** Accepted

### D-028 — Shell flow and `--game` behaviour (refines D-003)
- **Date:** 2026-11-20
- **Decision:**
  - The shell runs one mode at a time: picker, attract, game, initials or operator.
  - On the picker, Start, Launch and Exit act on *release*, and only for taps under 0.9 s. This lets holding Start+Exit for 3 s, or Exit for 5 s, open the operator menu without side effects (D-024).
  - Exit during a game aborts it with no high-score entry.
  - When started with `--game=<id>`, Exit during the game quits the app. After game over (and initials entry, if earned), a picker locked to that game asks "PLAY AGAIN?", and Exit there quits.
  - Attract starts after `operator.attract_delay` seconds idle, but only in the unlocked picker.
- **Status:** Accepted

### D-029 — Operator menu behaviour
- **Date:** 2026-11-20
- **Decision:**
  - **Display changes** are staged, then applied with a 15-second "keep or undo" countdown. Launch keeps them, and Exit or the timeout reverts. A wrong monitor choice can't strand the cabinet.
  - **Identify monitors** shows each monitor's 1-based number and resolution.
  - **Remapping** captures the next physical press within 6 s. The new binding replaces that action's bindings of the same kind (keyboard vs joypad) and is removed from any other action. "Reset to defaults" restores D-019.
  - **Destructive actions**, such as resetting high scores, need a second press.
  - **Saving:** settings are saved on "Save and exit" or when Exit leaves the main page.
- **Status:** Accepted

### D-030 — Dev automation flags (extends D-017)
- **Date:** 2026-11-20
- **Decision:**
  - `--mode=operator|attract|initials` opens a shell mode directly.
  - `--press=a,b,c` simulates cabinet actions, one every 12 frames. `wait` skips a slot, and `hold:start+exit:3.5` holds actions for a set time.
  - `--screenshot=<dir>` now also saves every secondary window as it is displayed (`window_dmd.png` shows the dot shader).
  - Placeholder games give fake points (Launch = +1000) and end the game on Start, so the game-over → high-score flow can be tested.
- **Status:** Accepted

### D-031 — Quitting the app needs confirmation (refines D-028)
- **Date:** 2026-11-20
- **Decision:** Tapping Exit on the picker opens a "QUIT?" overlay on the TABLE and DMD. Launch or Start quits; Exit, any flipper or magna save, or 5 s without input cancels. When the app was started with `--game`, Exit during a game no longer quits straight away. It goes to the locked "PLAY AGAIN?" picker with the quit confirmation already open, so one Launch press returns to the frontend.
- **Why:** The director asked for this. It prevents quitting by accident from the cabinet.
- **Status:** Accepted

### D-032 — Asset licensing: commercial-safe only
- **Date:** 2026-11-20
- **Decision:** PinGames may be distributed commercially, so **every asset must allow commercial use and modification**. This covers music, SFX, models, textures, fonts and AI-generated output.
  - **Preferred:** CC0, then CC BY (credit given in the format below).
  - **Case by case, with the director's approval:** CC BY-SA (edited versions must use the same license), and permissive font licenses such as SIL OFL.
  - **Not allowed:** NonCommercial (-NC), NoDerivatives (-ND), "personal use only", or unclear and missing licenses.
  - **AI tools** (Meshy, music generators and others): the plan or terms in force when the asset was generated must grant commercial rights. Record the plan in CREDITS.md. Free tiers often don't grant them.
  - **Attribution format (TASL):** "Title" by Author (source URL), licensed under LICENSE (license URL), plus any changes made, e.g. "looped and trimmed". Keep proof of the license, such as a screenshot or saved page dated at download, in `assets/licenses/` (not shipped).
- **Why:** This is the director's call; commercial distribution is possible.
- **Consequences:** The game will have an in-game credits screen (attract page and operator System Info), generated from `assets/CREDITS.md` data (M6). Before any commercial release, every row in CREDITS.md is re-checked.
- **Status:** Accepted

### D-033 — Asset intake from the director's drop folder; music playback
- **Date:** 2026-11-20
- **Decision:**
  - **Intake:** the director drops raw assets into `C:\Users\Phoenixfox\Dev\PinGamesAssets` (outside the repo). Claude imports **only the files the director names**. Other files there are staged for later and are left alone. Originals are never moved or deleted.
  - **Processing tools:**
    - `scripts/tools/to_ogg.sh <in> <out> [trim]` converts audio to OGG Vorbis q6 with ffmpeg, optionally trimming silence at both ends. Don't trim tracks that are already seamless loops.
    - `scripts/tools/sprite_cutout.py` removes a plain background from AI-generated sprites by flood fill from the border, then crops and scales them.
  - **Layout in the repo:**
    - `assets/audio/music/<main|game id>/`
    - `assets/models/<game id|shared>/`
    - `assets/sprites/<game id|shared>/`
    - `assets/source/` for kept originals
    - `assets/licenses/` for license proof
  - **Music playback:** `Audio.play_music(path, fade)` loops OGG and fades out the previous track. `Audio.MUSIC_MAIN` plays on the picker, and in attract mode only when `attract_sounds` is on. Games stop the shell music on start and play their own tracks (`MUSIC` const in the module).
- **Why:** The director asked Claude to organise the assets. Only named files are imported because the director stages future assets in the same folder.
- **Status:** Accepted

### D-034 — Local ComfyUI is an asset source
- **Date:** 2026-11-20
- **Decision:** ComfyUI on the director's PC (`http://127.0.0.1:8188`, RTX 5080) can generate assets:
  - images: Qwen-Image 2.1, FLUX.2 klein 4B, FLUX.1-dev
  - 3D: Hunyuan3D 2.x image-to-3D
  - video: MiniMax H3
  - audio: Stable Audio 3 medium

  Claude may call its API to generate assets **only when the director asks**. Results go through `scripts/tools/` (background cutout, scaling, OGG conversion) into `assets/`.
- **Licensing (D-032):** a model's license applies to its output, so check it before shipping that output. Until each one is verified:
  - **Preferred:** models with permissive licenses (Apache 2.0, for example), to be confirmed per model.
  - **Avoid for shipping assets:** FLUX.1-dev (non-commercial model license).
  - **Check carefully before use:** Hunyuan3D (Tencent community license, which has territory exclusions and conditions), Stable Audio (Stability community license, with revenue thresholds) and MiniMax H3.
  - **Record:** each generated asset's CREDITS.md row names the model, the workflow and the date.
- **Status:** Accepted (per-model license verification pending)

### D-035 — Approved generation models (refines D-034)
- **Date:** 2026-11-20
- **Decision:** The director approves these models for PinGames assets:
  - **Images:** Qwen-Image 2.1 (incl. turbo)
  - **3D:** Hunyuan3D 2.0 / 2.1
  - **Video:** MiniMax H3, if we render any videos

  Other installed models (FLUX.1-dev, FLUX.2 klein, Stable Audio) are not used for shipping assets unless the director approves them later.
- **Why:** The director's call. The director accepts the model licenses for the project. Claude flagged Hunyuan3D's territory restrictions in D-034, and they should be re-checked before any commercial release in excluded regions.
- **Consequences:** Generation requests default to Qwen-Image for 2D, Hunyuan3D for models (alongside Meshy, D-020) and MiniMax H3 for video. Each asset's CREDITS.md row records the model, the workflow and the date.
- **Status:** Accepted

### D-036 — Hunyuan3D license restrictions accepted
- **Date:** 2026-11-20
- **Decision:** The director has reviewed Hunyuan3D's license restrictions (territory and conditions) and accepts them for PinGames. The re-check note in D-035 is closed.
- **Status:** Accepted

### D-037 — The block breaker is named "TILT BREAKER"
- **Date:** 2026-11-20
- **Decision:** The block breaker is called **TILT BREAKER**. The game id stays `breakout`. "Flipanoid" was rejected: an itch.io brick breaker by StrictPossum (2022) already uses that name, and "-anoid" echoes Taito's Arkanoid trademark.
- **Why:** The director's choice. Web searches on 2026-11-20 found no game called "Tilt Breaker", "TiltBreaker" or "Tilt-Breaker". The nearest titles were a jam game "TILT-out" (GameDevJS 2025) and the iOS "Tilt 'n' Tumble". "TILT" is also pinball's penalty word, which fits the pinball theme.
- **Consequences:** Do a proper trademark search before any commercial release; the web searches don't count as legal clearance.
- **Status:** Accepted

### D-038 — Model viewer and Blender for headless model processing
- **Date:** 2026-11-20
- **Decision:**
  - **Model viewer:** `--mode=viewer --model=res://...glb` shows a model on the TABLE screen, auto-framed, with its size and triangle count. Flippers rotate it, Launch toggles the spin, Start cycles views (3/4, front, top, side) and Exit leaves. With `--screenshot` it serves both director reviews and Claude's checks.
  - **Blender:** Blender 5.3 at `C:\dev\Blender\blender.exe` is available for headless (`--background --python`) model processing: decimating over-budget meshes, fixing orientation and scale, resizing textures, and pre-rendering sprites from 3D (GDD §8). Scripts go in `scripts/tools/`, and the director never needs to open Blender.
- **Why:** The director has no editor workflow (D-004), but models still need review and processing.
- **Status:** Accepted

### D-039 — Assets with no stated source are director-made
- **Date:** 2026-11-20
- **Decision:** If the director hands over an asset without naming a source, it was made by the director with one of: ComfyUI (approved models, D-035), Gemini Pro or Meshy Pro. These are paid or approved tools, so they're cleared for commercial use. Record it in CREDITS.md as "Director-made". Ask about the source only when the director names a third-party source (a website, an artist or a pack), which then needs the usual license check (D-032).
- **Why:** The director's instruction. It saves a round trip for every asset.
- **Status:** Accepted

### D-040 — Tilt Breaker architecture: pure sim + 3D view
- **Date:** 2026-11-20
- **Decision:**
  - **Split:** gameplay lives in `games/breakout/sim.gd`, a pure simulation with no nodes. It uses custom circle-vs-rect collision (`ball_physics.gd`) with substeps of at most 0.05 units, so the ball can't tunnel through anything. `game.gd` renders the sim in 3D and turns cabinet actions into sim inputs.
  - **Camera:** orthographic, leaning 20° towards the player, with 16 units fitted to the TABLE height (9 units wide).
  - **Lighting:** linear tonemapping, to keep arcade colours saturated. Flat surfaces get no or low specular, because an orthographic camera turns specular into a uniform grey sheen.
  - **Placeholders:** the paddle is the director's `paddle.glb`, scaled to the gameplay width. Bricks are coloured boxes until the art pass.
- **Why:**
  - Deterministic, frame-rate-independent physics that can be tuned and tested headless: an autopilot plays 3 minutes in the tests.
  - Godot's physics engine is unnecessary for arcade ball rules and harder to make exact.
- **Consequences:** Later features (flippers, multiple paddles, floors, power-ups) go into the sim first, with tests, and the view follows.
- **Status:** Accepted

### D-041 — Tilt Breaker art direction and fiction
- **Date:** 2026-11-20
- **Decision (director):**
  - The bricks are a sentient, self-replicating nanomachine alien race, with 16-bit-style circuit and chip textures.
  - The ball is a plasma shot with a trail, fired from the ship with Launch.
  - Rebounds off the ship show its energy shield deflecting the plasma.
  - Lives are energy charges.
  - The ship banks a little when moving, while its hitbox stays a constant rectangle. Its side rocket engines emit blue flame particles.
- **Implementation:**
  - **Bricks:** 64x32 textures generated by `scripts/tools/gen_circuit_bricks.py`, 6 colour families × 4 variants. The glow mask is a **separate greyscale PNG**, because Godot's "fix alpha border" import bleeds colour into low-alpha pixels. The textures are projected top-down by `brick_circuit.gdshader`, which pulses the glow with a per-brick `instance uniform` phase.
  - **Plasma:** a billboard shader (`plasma.gdshader`) plus a ribbon trail. **Shield:** `shield.gdshader`, with a ripple from the hit point. **Engines:** GPU particles plus omni lights, with thrust driven by paddle velocity. All the effects are in `games/breakout/fx.gd`.
  - **Visual only:** none of the effects read back into the sim (D-040).
- **Also:** the tests now compile every project script. This caught two errors that the gameplay tests didn't load, including an inner class named `Engine`, which clashes with Godot's built-in `Engine`.
- **Status:** Accepted

### D-042 — Tilt Breaker: afterburners, firing and recoil (refines D-041)
- **Date:** 2026-11-20
- **Decision (director):**
  - **Afterburners:** the side engines are off when the ship is still. While moving, only the trailing side burns (moving right = left engine), as a cone of particles.
  - **Plasma:** invisible until fired. Pressing the button shoots it from the ship, with a sound and a ship shake.
- **Implementation:**
  - **Engines:** `CPUParticles3D` in local coordinates, with a 3° spread and a 1→0 scale curve, which gives the cone shape. Length and light grow with speed. `GPUParticles3D` was tried first, but its particles didn't move in this setup, so CPU particles are used (two small emitters cost almost nothing).
  - **Firing:** Launch **and** Start fire, since the director said "start button" and Launch was specified earlier. The shot gives a recoil kick of 0.18 units towards the player plus a 0.05-unit shake, decaying over 0.3 s, and a muzzle-flash halo.
  - **Dev:** `--press` gained `down:`/`up:` steps and `--screenshot-delay=N`, to capture mid-action frames.
- **Status:** Accepted (confirm whether Start should fire in addition to Launch)

### D-043 — Tilt Breaker: planet backdrop and impacts
- **Date:** 2026-11-20
- **Decision (director):**
  - An earth-like planet's surface runs across the bottom of the screen: huge (minimal curvature), out of focus, glowing. The ship moves up to make room.
  - A lost plasma shot plays an explosion sound and lights up the planet where it would have hit.
- **Implementation:**
  - **Placement:** `Fx.Planet` is a sphere of radius 100 (vs a 9-unit field), placed by orthographic maths so its silhouette sits 1.7 units above the screen bottom, with its centre 30 units behind the playfield.
  - **Look:** `planet.gdshader` draws procedural fbm oceans, land and clouds. The rim term is raised to a high power (14), because only a thin slice near the silhouette is ever visible; a low power makes the whole slice glow. A slightly larger additive shell (`atmosphere.gdshader`) adds haze above the horizon.
  - **Focus:** `CameraAttributesPractical` far DOF (from 26 units) blurs the planet and keeps the playfield sharp.
  - **No floor:** the opaque floor was removed (space background), and the walls now end at the horizon.
  - **Sim:** `PADDLE_Y` is 5.9 and `DRAIN_Y` is 7.3 (the horizon line). The `lost` event now carries the exit x.
  - **Impact:** a ray from the exit point along the camera direction meets the sphere. The shader lights a wide area (it's seen at a grazing angle) with an expanding shockwave, plus a short additive fireball billboard and the `tb_explode` sound.
- **Status:** Accepted

### D-044 — Tilt Breaker game-over finale
- **Date:** 2026-11-20
- **Decision (director):** when the last plasma is lost, the explosion covers the whole screen, fades to black, then shows game over and the score.
- **Implementation:**
  - The last `lost` event calls `Planet.impact(..., big=true)`: a fireball that grows to 18× (about 40 units, covering the TABLE) over 1.1 s, with `tb_explode_big`.
  - At 0.9 s a black overlay fades in over 0.8 s.
  - At 1.9 s GAME OVER, "FINAL SCORE" and the score fade in on the TABLE, and the DMD and backglass switch to the same.
  - At 6 s the module emits `finished` (high-score entry or the picker). From 2.6 s, Launch/Start skips ahead.
  - Fix found on the way: billboard materials need `billboard_keep_scale`, otherwise every fireball stayed at its base size.
- **Status:** Accepted

### D-045 — Brick textures come from the director's circuit art (supersedes the procedural textures in D-041)
- **Date:** 2026-11-20
- **Decision (director):** bricks use the director's `circuit_red/green/blue.png`. Each brick is a rectangle cut from a random spot, giving a low-pixel texture per brick. There are 3 colours.
- **Implementation:**
  - **Preparation:** `scripts/tools/prepare_circuit_textures.py` keeps the 2048 px originals in `assets/source/breakout/` and writes 512 px box-downsampled copies to `assets/textures/breakout/`.
  - **Shader:** `brick_circuit.gdshader` samples with nearest filtering. Each brick gets a random texel-snapped `crop_offset` (instance uniform), and `crop_size` is the brick footprint: 64 texels across, aspect-correct. Crops are re-randomised for each new rack.
  - **Bevel:** a 1-texel bevel (light top-left in the glow colour, dark bottom-right) separates the bricks, because the art is continuous.
  - **Glow:** the glow mask is derived from the texture (bright and saturated pixels).
  - **Colours:** rows run red, red, green, green, blue, blue.
  - **Retired:** the procedural generator and its 48 textures were removed.
- **Status:** Accepted

### D-046 — Pixel-art brick explosions
- **Date:** 2026-11-20
- **Decision (director):** bricks break with pixelated explosions and particles.
- **Implementation:**
  - **Blast:** `pixel_explosion.gdshader` on a billboard quad, with UVs quantised to a 14×14 grid. It's a ragged ring that expands and hollows out, with a stepped palette (white, yellow, orange, brick colour), and dissolves through ordered dithering over 0.45 s (`age` instance uniform tweened).
  - **Particles:** 28 `CPUParticles3D` hard-edged square quads, each in one flat palette colour (constant-interpolation `color_initial_ramp`), with gravity and damping.
  - **Brightness:** kept at modest HDR so bloom doesn't blur the pixels.
- **Status:** Accepted

### D-047 — Lives shown as plasma-ball icons
- **Date:** 2026-11-20
- **Decision (director):** remaining lives (charges) are shown as plasma-ball icons at the top of the screen.
- **Implementation:** `plasma_icon.gdshader` is a canvas shader matching the in-game plasma look. The HUD has one 64 px icon per starting charge, and a spent charge becomes a faint ring. The DMD and backglass still show "CHARGES n" as text.
- **Status:** Accepted

### D-048 — Yellow circuit texture; quiet test runs
- **Date:** 2026-11-20
- **Decision:**
  - **Yellow:** `circuit_yellow.png` (director) is added as a fourth brick colour. Rows are red, red, yellow, green, blue, blue until stage layouts (M2 step 3) set colours per stage.
  - **Quiet test runs:** Claude's visual test runs use `scripts/dev_run.sh`. It does three things:
    - writes a temporary, git-ignored `override.cfg` with `display/window/size/no_focus=true` for that run only, so the windows don't take focus from the director;
    - puts the windowed layout on monitor index 1 (`PINGAMES_DEV_MONITOR`), the director's secondary screen, with `render_scale=1.0` so screenshots stay full resolution;
    - runs a headless import first, so new assets load.
- **Why:** The director asked that test runs not come to the foreground.
- **Status:** Accepted (no_focus behaviour to be confirmed by the director)

### D-049 — Tilt Breaker: starfield, no walls, edge shields
- **Date:** 2026-11-20
- **Decision (director):**
  - Add a starfield to the black background that rotates when the ship moves.
  - Remove the level barriers. A rebound at the screen edge, a little inside it, shows the shield rebound effect at the hit point.
- **Implementation:**
  - **Starfield:** `starfield.gdshader` on a ColorRect in a `CanvasLayer(layer=-1)`, used as the 3D background through `Environment.BG_CANVAS` (`background_canvas_max_layer=-1`). It has three parallax layers of square pixel stars rotating around a pivot far below the screen. The angle is advanced each frame by a smoothed `-paddle_vx * 0.006` spin plus a small drift.
  - **No camera DOF:** it blurred the canvas background into bokeh blobs. The planet's defocus is now faked in `planet.gdshader` (3 noise octaves and soft coast and cloud edges, `softness`).
  - **Boundaries:** `Sim.FIELD` is now (-4.1, -7.1, 8.2, 15.1), 0.4 inside the 9-unit screen. `wall` events carry `[side, hit]`. Each side has a flat shield strip using `shield.gdshader`, with the ripple at the hit point. The wall boxes and the `tb_wall` sound were removed.
  - **Dev:** `--tb-show-shields` keeps the edge shields lit, for visual checks.
- **Status:** Accepted

### D-050 — 16-bit era sound effects, synthesized
- **Date:** 2026-11-20
- **Decision (director):** better, 16-bit-era sound effects.
- **Implementation:** `core/util/synth.gd` was rewritten. It renders at 32 kHz (SNES rate) and supports:
  - **waves:** square, 25 % and 12.5 % pulse, triangle, saw, sine, white noise, NES-style 15-bit LFSR noise;
  - **segments:** exponential pitch glide, arpeggios, vibrato, attack plus exp/lin/hold envelopes, one-pole low-pass;
  - **sound level:** layered voices, SNES-style feedback echo, bit-crushing, soft clipping.

  Sounds are cached per spec. All UI sounds (`Audio.UI_SOUNDS`) and Tilt Breaker sounds were redesigned. The legacy array format still works.
- **Why synthesize rather than download:** no licence tracking (D-032), a consistent sound across the bundle, and easy tweaking.
- **Status:** Accepted

### D-051 — Tilt Breaker energy blast, power bar, status only on the DMD (supersedes D-047's TABLE icons)
- **Date:** 2026-11-20
- **Decision (director):**
  - Holding L+R for 1 s and then releasing fires a blast straight up. It counts as one hit on a brick, then dissolves.
  - Each blast uses energy from a power bar. A full bar holds 3 shots, and recharging starts slowly 1 s after the last shot.
  - Lives, score and remaining power are shown only on the DMD.
- **Implementation:**
  - **Sim** (`sim.gd`, tested): `power`, `blast_charge` and `blasts`, plus the events `charge_start`, `charged`, `blast`, `blast_fail` and `blast_end`. Recharge runs at 1/15 per second after a 1 s delay. Brick damage is shared through `_damage_brick()`.
  - **DMD:** `Dmd.show_status()` draws a big score, life dots (5×5 plasma pixels) and a segmented power bar; the partly charged cell blinks.
  - **Visuals:** `blast.gdshader` bolt, a nose charge glow (a small plasma ball), recoil on firing, and a pixel explosion where the blast ends.
  - **Removed:** the TABLE HUD and the backglass score and charges.
- **Status:** Accepted

### D-052 — Tilt Breaker enemy: tetrahedron
- **Date:** 2026-11-20
- **Decision (director):** a polygonal tetrahedron enemy.
  - It teleports in through a wormhole in the top 10% of the screen.
  - It is about 2 bricks in size, with brick-style circuit textures on its faces, and rotates in 3D.
  - It moves in wide horizontal waves while slowly descending, and needs a path through the bricks or it stays at the top.
  - Plasma attacks (the ball and blasts) destroy it. Touching the ship destroys the ship, and the enemy self-destructs in a pixel explosion.
  - At ship height it circles widely around the bottom.
- **Implementation:**
  - **Sim** (`sim.gd`, tested):
    - **Enemy data:** `enemies` entries with states `wormhole` (1.2 s, not collidable), `sweep` and `orbit`.
    - **Sweep:** x = sin(phase) × 3.2, reversing when bricks block. It descends at 0.45 u/s only where the circle (r = 0.62) clears all bricks.
    - **Orbit:** starts at `PADDLE_Y - 1.1`, an ellipse with radii (2.6, 0.9).
    - **Collisions:** ball vs enemy is circle-circle, and the ball reflects. Blast vs enemy is rect-circle, and the blast is consumed. Enemy vs ship is circle-rect, triggering `_destroy_ship()`: lose a charge, 2 s invulnerability, reset the serve, or the game-over finale.
    - **Spawning:** first after 10 s of play, then every 14–22 s, at most 2 at once.
    - **Rack:** `BRICK_TOP` moved to -5.55, so the top area fits the enemy.
  - **View:**
    - **Body:** `Fx.make_tetrahedron` builds 4 faces, each a random crop of a random circuit colour (nearest filtering, emissive), plus glowing line edges, with a random spin axis.
    - **Wormhole:** `wormhole.gdshader`, a billboard vortex whose `open` (an instance uniform) is tweened open and closed.
    - **Death and respawn:** bigger pixel explosions, and the ship blinks during invulnerability.
    - **Sounds:** `tb_wormhole`, `tb_enemy_die`, `tb_ship_die`.
  - **Dev:** `--tb-enemy-now` brings the first enemy in 0.3 s after firing.
- **Status:** Accepted

### D-053 — Blast charge particles; smaller single-colour tetrahedrons
- **Date:** 2026-11-20
- **Decision (director):**
  - While charging, particles are collected towards a single point in front of the ship. Once charged, the plasma ball shows there.
  - The tetrahedron is 50% smaller, uses one texture colour per enemy, and at most 2 are on screen at the same time.
- **Implementation:**
  - **Charge particles:** `Fx.make_charge_particles` creates CPU particles on a ring (radius 0.9) with negative radial acceleration, tuned to reach the centre within their 0.35 s lifetime, plus a slight swirl. They emit only while `0 < blast_charge < 1`. The plasma ball (`_charge_glow`) shows only when fully charged.
  - **Tetrahedron:** `Sim.ENEMY_R` is 0.31 (it now fits through a single-brick gap). `make_tetrahedron` takes one texture, and the edge and explosion colours match it. The wormhole is scaled down to 1.7.
  - **Cap:** `ENEMY_MAX` stays at 2, unchanged.
- **Status:** Accepted

### D-054 — Three-level charged blast; no blasts before firing; faster ball speed-up
- **Date:** 2026-11-20
- **Decision (director):**
  - Charge time is cut by 20%.
  - The charge has up to 3 levels: blue particles, then a small blue sphere; yellow particles, then a medium yellow sphere; red particles, then a full-size red sphere. Each level takes the same time and has its own sounds, and enough power must be available for each level.
  - The "level reached" sound is a hum, not a beep.
  - No blasts while the plasma isn't in play.
  - The ball speeds up slightly on every ship touch, up to a reasonable maximum.
- **Implementation:**
  - **Charging:** `BLAST_CHARGE_TIME` is 0.8 s per level. `blast_charge` is measured in levels, capped by `affordable_level()` (floor(power / ⅓)). The events are `charge_start(level)` and `charged(level)`. Charging and firing are only allowed in `State.PLAY`.
  - **Firing:** level n costs n/3 power. **Assumed (director didn't specify):** a level-n blast pierces up to n bricks or enemies (`hits_left`), with hitbox width scaling 0.75/1.0/1.3 × `BLAST_W`, and a bigger, brighter bolt.
  - **View:** particle tint per level (`CPUParticles3D.color`), with `Fx.tint_plasma` and the sphere scale 0.5/0.75/1.0 showing the reached level. Sounds: `tb_charge1-3` (rising sweeps), `tb_level1-3` (low sine/triangle hums with vibrato and echo, pitch rising by level) and `tb_blast1-3`.
  - **Ball:** `SPEEDUP_PER_PADDLE_HIT` is 0.25 (was 0.12, too subtle) and `BALL_MAX_SPEED` is 13.5 (was 15).
  - **Tests:** `Sim.freeze_ball` is a test hook so long charge holds don't drain the plasma.
- **Status:** Accepted (blast-level effect is an assumption to confirm)

### D-055 — Blast level effect confirmed (closes the assumption in D-054)
- **Date:** 2026-11-20
- **Decision (director):** a level 1 blast breaks 1 block or enemy. Level 2 carries on after 1 hit (2 in total). Level 3 carries on after the second impact (3 in total). This is what `hits_left = level` already implements.
- **Status:** Accepted

### D-056 — Shorter charge; DMD pixel animations
- **Date:** 2026-11-20
- **Decision (director):**
  - Charge time is 15% shorter.
  - Add short DMD pixel animations, for example a tetra hit by a ball and exploding.
- **Implementation:**
  - **Charge time:** `BLAST_CHARGE_TIME` is 0.68 s per level.
  - **Animation API:** `Dmd.play(anim: Callable, duration)` draws `anim(painter, t)` every frame over everything else, and a new animation replaces the current one. `Dmd.Painter` offers `dot`, `line`, `disc`, `ring`, `text` and `text_center` in logical 128×32 dots, scaled for bigger DMDs. Any game can use it.
  - **Tilt Breaker clips** (`games/breakout/dmd_anims.gd`, durations in `DURATIONS`): `tetra_hit` (only when shot down; `enemy_destroyed` now carries a shot-down flag), `incoming`, `charge_lost`, `ship_destroyed` and `rack_clear`. They replace the earlier text flashes and are skipped while the game-over finale owns the DMD.
  - **Dev:** `--tb-dmd-anim=<name>` loops one clip.
- **Status:** Accepted

### D-057 — Debug tools: P pause, F piercing line
- **Date:** 2026-11-21
- **Decision (director):** add debug tools: P pauses, and F fires a plasma ball that destroys everything in a vertical line.
- **Implementation:**
  - **Autoload:** `DebugTools` (`core/debug_tools.gd`, `PROCESS_MODE_ALWAYS`) reads raw keys only when `OS.is_debug_build()`, so exported release builds ignore them. `--debug-tools=off` disables them.
  - **P:** toggles `get_tree().paused` and shows "PAUSED" on the TABLE.
  - **F:** emits `debug_action(&"fire_line")`. Tilt Breaker calls `Sim.debug_fire_line()`, a free level-3 blast with unlimited hits, spawns its view node and plays the sound directly, because events raised between steps would be lost.
  - **Robustness:** `_animate_blasts` now creates missing blast nodes instead of indexing past them.
  - **Dev:** `--press` gained `key:<Name>` for raw keyboard taps.
- **Status:** Accepted

### D-058 — Tilt Breaker backglass art with event-driven lights
- **Date:** 2026-11-21
- **Decision (director):** use `breaker_lights_off` / `breaker_lights_on` for the backglass. The "on" image has some areas lit, and game events make those lights blink on and off.
- **Implementation:**
  - **Prep:** `scripts/tools/prepare_backglass_lights.py` keeps the originals in `assets/source/breakout/` and writes 1920×1080 off/on images plus an RGB group mask. It differences the two images, then assigns connected lit regions by their centre: R = engines (exhaust), G = shots (plasma comets), B = impacts (hits and lightning). The result was 3/6/9 regions.
  - **Display:** `backglass_lights.gdshader` cross-fades off→on per group by `levels` (vec3), with a small extra boost on lit pixels.
  - **Light logic:** `backglass_lights.gd` holds idle engine breathing, engine drive from ship speed, shots glow while charging, `pulse(groups, dur, hz)` square-wave blinks that fade, `chase()`, and `set_dark()`.
  - **Event hooks:** fire → shots; shield → shots (short); brick → impacts; enemy kill and blast → shots + impacts; lost charge or ship → all (alarm); rack clear → chase; game over → all blink, then dark.
  - **Dev:** `--tb-lights-on` holds all groups lit, for mapping checks.
- **Status:** Accepted

### D-059 — "PLASMA CANNON READY" prompt
- **Date:** 2026-11-21
- **Decision (director):** replace "LAUNCH TO FIRE" with a blinking "PLASMA CANNON READY".
- **Implementation:** the `TB_PRESS_LAUNCH` text changes. The TABLE prompt is cyan and blinks (0.5 s on, 0.3 s off) while waiting to fire.
- **Status:** Accepted

### D-060 — PinPixel: the bundle's pixel-art UI font
- **Date:** 2026-11-21
- **Decision (director):** create a pixel-art font that fits the game style.
- **Implementation:**
  - **Design:** `scripts/tools/gen_pixel_font.py` (fontTools, installed with `pip --user`) builds `assets/fonts/pinpixel.ttf` from pixel-grid glyph drawings. The style is 16-bit sci-fi arcade: 2-pixel strokes, squared letters with chamfered corners, and a 9-pixel cap height.
  - **Coverage:** A–Z, 0–9, punctuation, and Latin accents (á é í ó ú, à è ì ò ù, ä ë ï ö ü, â ê î ô û, ñ ã õ ç ¡ ¿) for translations. Lowercase maps to the same capitals. Commas and semicolons have tails below the baseline.
  - **Metrics:** UPM 1200 with 1 font pixel = 100 units, so at size N one font pixel is N/12 screen pixels.
  - **Use:** project-wide theme font (`gui/theme/custom_font`). Import has antialiasing, hinting and subpixel positioning off. `UI.label()` snaps sizes to multiples of 12 (`UI.pixel_size`), with a 2-font-pixel outline.
  - **DMD:** keeps its own 5×7 dot font (D-027).
- **Status:** Accepted

### D-061 — Tilt Breaker attract mode and intro
- **Date:** 2026-11-21
- **Decision (director):**
  - The game starts in attract mode, with high scores and pixel animations on the DMD.
  - Start shows a game-start message on the DMD and in the middle of the screen.
  - The wall forms with bricks arriving in sequence, dropping into place in 3D.
  - The ship blasts in from the bottom of the screen on a bottom afterburner.
- **Implementation:**
  - **Phases:** `game.gd` runs `attract` → `intro` → `play`, and the sim isn't stepped until `play`.
  - **Attract:** the TABLE shows the title and a blinking PRESS START. The DMD step list shows title/PRESS START, "HIGH SCORES" and the top 5, and the `tetra_hit` / `incoming` / `rack_clear` clips plus the credit status.
  - **Intro:** Start or Launch plays the start jingle, shows GET READY (DMD and TABLE) and runs a backglass chase. Bricks drop with a 22 ms stagger, a 0.4 s fall from 9 units with an ease-out bounce and a little tumble, and a clack every few landings. The ship rises from z = 10.5 over 0.8 s on a belly `ShipEngine` (pointing +Z), then settles for 0.35 s.
  - **Engines:** `Fx.ShipEngine` now takes a `Vector3` direction.
  - **Dev:** `--tb-skip-intro`.
  - **Note:** in coin mode, the credit is still spent when the game is chosen on the picker (shell), not on the in-game Start.
- **Status:** Accepted

### D-062 — Per-game styled pixel title fonts
- **Date:** 2026-11-21
- **Decision (director):** a "retro pixel" style font (the director's reference: gradient fill, highlight, 3D drop), fitted to each game's theme, with a separate font per game. PinPixel (D-060) stays as the plain UI font.
- **Implementation:**
  - **Generator:** `scripts/tools/gen_title_fonts.py` renders PinPixel's glyph shapes at 3 atlas pixels per font pixel. Each glyph gets a vertical gradient, a 1 px top highlight, a softer left highlight, darker bottom/right edges, dither shading in the lower half, a 3 px extrusion down-right (3 shades) and a 1 px dark outline. Output is an RGBA atlas plus JSON metrics (47 px cells).
  - **Styles:**
    - `nano` (Tilt Breaker): white→cyan→blue→violet with a bright band, violet extrusion.
    - `squadron` (Sky Striker): yellow→orange→red.
    - `sunset` (Turbo Run): chrome pink/white over blue/cyan with a hard horizon split.
  - **Loader:** `core/ui/styled_fonts.gd` builds a fixed-size `FontFile` (`FIXED_SIZE_SCALE_INTEGER_ONLY`, so it scales only by whole multiples). RGBA8 atlas glyphs keep their baked colours.
  - **Usage:** `UI.styled_label(text, style, scale)`. Games expose `"font"` in `get_info()`, and the picker shows each game's name in its own font, dimmed when not selected. Tilt Breaker uses it for the attract title, PRESS START, GET READY, PLASMA CANNON READY and GAME OVER / FINAL SCORE.
  - **Shapes:** for now all three styles share PinPixel's letter shapes. Per-game letterforms can follow if the director wants them.
- **Status:** Accepted

### D-063 — Game logos: picker, backglass, DMD pixel art
- **Date:** 2026-11-21
- **Decision (director):** use `tilt_breaker_logo1.png` in the game select menu, and simulate `tilt_breaker_logo_horiz.png` on the DMD as pixel art.
- **Implementation:**
  - **Prep:** `scripts/tools/prepare_logos.py` keeps the originals in `assets/source/<game>/`. It writes `logo.png` (trimmed, ≤1200 px) and `dmd_logo.png`: trimmed, fitted to 32 dots high (70×32) through a 4× sharpened intermediate, with saturation, contrast and brightness boosted and hard alpha.
  - **Game info:** games may expose `"logo"` and `"dmd_logo"` in `get_info()`.
  - **Picker:** shows the selected game's logo on the TABLE (900×690 box) and the backglass. The DMD shows the pixel logo through the new `Dmd.show_image()`.
  - **Attract:** Tilt Breaker's attract step 1 is the `logo` DMD clip (drop-in with bounce, diagonal white glint over opaque pixels, sparkles). It uses the new `Painter.image()`.
- **Status:** Accepted

### D-064 — Updated backglass art with a lit title logo (4th light group)
- **Date:** 2026-11-21
- **Decision (director):** updated `breaker_lights_off/on`. The new art includes the TILT BREAKER logo, unlit and lit.
- **Implementation:**
  - **Prep:** `prepare_backglass_lights.py` puts lit regions centred in the top-centre (y < 30 %, 25–70 % x) into a **logo** group, written as a separate greyscale `backglass_mask_logo.png` (never in alpha). The result was 3/6/9/1 regions.
  - **Shader:** takes `vec4 levels` (engines, shots, impacts, logo).
  - **Light logic:** the logo is steady on in play and blinks slowly in attract. ALL pulses make it flicker, and the rack-clear chase now cycles four steps.
- **Status:** Accepted

### D-065 — In the picker, a game's logo replaces its name (refines D-063)
- **Date:** 2026-11-21
- **Decision (director):** the logo replaces the "TILT BREAKER" text in the game select menu; it isn't an extra image above the list. Logos for the other two games will follow.
- **Implementation:** each list entry is the game's logo if `get_info()` has `"logo"`, otherwise its styled title. The selected logo is 700×540 at full brightness; others are 400×300 and dimmed. The backglass (logo) and the DMD (pixel logo) still follow the selection. The vertical layout shifts slightly while only some games have logos, and it will be stable once all three do.
- **Status:** Accepted

### D-066 — Attract DMD animations show art only
- **Date:** 2026-11-21
- **Decision (director):** attract-mode animations don't show "+XXX" points, just the art.
- **Implementation:** `_dmd_anim()` passes empty `plus_enemy` / `plus_rack` texts while `_phase == "attract"`. In-game clips still show the points.
- **Status:** Accepted

### D-067 — Fix: charge effects linger after releasing a blast
- **Date:** 2026-11-21
- **Problem (director):** after releasing, the next level's charge sound and particles sometimes kept going while the bolt was already flying. Two causes:
  - The charge sfx is fire-and-forget, and the next level's 0.68 s sweep starts the moment a level is reached.
  - Stopping CPU particles only stops new emissions; live ones finish their 0.35 s life.
- **Fix:**
  - **Sound:** `Audio.sfx()` now returns its player, and `Audio.stop_sfx(player, name)` stops it only if that player is still playing that sound. Tilt Breaker keeps the charge sound and stops it on a new `charge_start`, on `blast`, and whenever the charge drops to zero.
  - **Particles:** the charge particles are hidden immediately when charging stops, and `restart()` clears them when a new charge begins.
- **Status:** Accepted

### D-068 — Levels from text files; level-complete sequence
- **Date:** 2026-11-21
- **Decision (director):**
  - When a level is completed, all remaining enemies explode, the ship flies away toward the top and toward the screen (3D), the screen fades to black, and the next level loads with the same brick-in and ship blast-in animations.
  - Level 1 is shorter (fewer bricks), and level 2 is a different pattern (not a rectangle).
- **Implementation:**
  - **Level files:** text in `games/breakout/levels/level_NN.txt` (R/Y/G/B/., `#` comments), listed in `Sim.LEVEL_FILES`, looping. Bricks carry `colour`/`col`, and points come from the colour (R 120, Y 100, G 80, B 60). Level 1 is 4×11 (44 bricks); level 2 is a 7-row stepped pyramid.
  - **Sim:** clearing the last brick adds `RACK_BONUS`, destroys the remaining enemies (no points), clears blasts and charge, and enters `State.LEVEL_CLEAR`, which freezes the sim. `next_level()` builds the next layout and resets the serve and the enemy timer. Tested.
  - **Game (`outro` phase):** at 0.5–1.9 s the ship rises (+y) and moves up the screen (-z) with ease-in, scales to 3.2× (the camera is orthographic) and pitches, on the belly afterburner, with a roar sound. It fades to black at 1.5 s. At 2.3 s it rebuilds the bricks and runs the intro, labelled "LEVEL n" (the DMD says LEVEL n / GET READY), fading back in. The DMD clip text is now "LEVEL CLEAR!".
  - **Debug:** a new key **C** (debug builds) clears the level instantly.
  - **Export note (M5):** level `.txt` files are non-resource files and must be added to the export include filter.
- **Status:** Accepted

### D-069 — Stuck paddle: release inputs on focus loss; input monitor; ship rotated
- **Date:** 2026-11-21
- **Problem (director):** the paddle sometimes gets stuck for a few seconds, more often near the screen edge.
- **Analysis:** the sim has no stall at the walls (re-tested). The candidates are on the input side:
  - **(a)** a Windows accessibility prompt (Sticky/Filter Keys, triggered by Shift) steals focus and the key-up is never delivered, so an action stays "held" and both-flippers freezes the ship;
  - **(b)** a Shift key-up being lost when both Shifts are held (to be confirmed).

  On the director's PC both shortcuts read as off (Flags = 26), so (a) is unlikely there.
- **Fix and diagnostics:**
  - **Focus loss:** `CabinetInput` releases every action on `NOTIFICATION_APPLICATION_FOCUS_OUT` and emits `focus_changed`.
  - **Input monitor:** debug key **I** shows a live overlay of held actions (with hold time) and focus, and logs every press, release and focus change to `user://input_log.txt`, to pin down the real cause next time.
- **Ship:** the director asked for the model to be rotated 180° so the cockpit faces up the screen, like the backglass. Applied as a Y rotation on `paddle.glb`. The model has glass on both faces, so the change is subtle; the director is confirming against an upside-down (X) alternative.
- **Status:** Accepted (cause pending log evidence)

### D-070 — Warn about Windows Sticky/Filter Keys shortcuts
- **Date:** 2026-11-21
- **Decision (director):** the game should warn if the Filter Keys or Sticky Keys shortcuts are on.
- **Implementation:** `core/system_checks.gd` (Windows only, once per run) reads `HKCU\Control Panel\Accessibility\StickyKeys` and `...\Keyboard Response` with `reg query`, and flags bits 0x1 (feature on) and 0x4 (shortcut on). The picker shows red warnings plus a how-to line, and the operator's System Info has a "KEYBOARD SHORTCUTS" row. Tests cover flag parsing: 26 = off, 510/126 = Windows defaults with the shortcut on. Dev flag: `--fake-keys-warning`. README has a cabinet setup note.
- **Status:** Accepted

### D-071 — Ship model orientation (supersedes the rotation in D-069)
- **Date:** 2026-11-21
- **Decision (director, with a reference image):** the camera should see the ship's **front face**, with the cockpit window at the top and vents/thrusters at the bottom, cockpit toward the top of the screen. The earlier Y-axis 180° turn was the wrong axis.
- **Implementation:** `paddle.glb` is pitched −90° about X (`model.rotation_degrees = (-90, 0, 0)`), so the model's +Z face points at the camera and the model's +Y (cockpit side) points up the screen (−Z). The hitbox, engines, shield and charge point are unchanged.
- **Status:** Accepted

### D-072 — Tilt Breaker power-ups, multi-ball, ship pass-through
- **Date:** 2026-11-21
- **Decision (director):** every 10 bricks, a 70 % chance of a power-up capsule (coloured sphere, letter, two orbiting "atom" particles). One at a time, lasting until level end or death. T triple laser, P power laser, B bounce plasma, I ion cannon, L lightspeed, S shield (see GDD). LOW POWER shows only in the bar area; the current power-up shows next to the bar, which takes its colour. The ship must not stop a ball coming back up from below.
- **Implementation:** sim `powerup`, `powerups`, `extra_balls` (main ball loss promotes an extra), `shield_active`, `ghost_xs()`, per-power-up `affordable_level`/`blasts_enabled`, `_fire()` with triple directions / ion column / extra ball. The paddle only bounces descending balls. View: `Fx.PowerupCapsule`, `ion_beam.gdshader`, extra plasma balls, ghost ships, shield strip, angled bolts, `Dmd.show_status(..., level, badge, badge_color, bar, warn)`. Debug key U drops the next capsule; `--tb-level=N`.
- **Assumption to confirm:** Lightspeed also makes the ship 30 % faster.
- **Status:** Accepted

### D-073 — Brick types, levels 1–10, enemy difficulty tiers
- **Date:** 2026-11-21
- **Decision (director):** levels 1 to 10 of increasing difficulty; every 5 levels enemies become faster and more aggressive.
- **Implementation:** lowercase letters = 2-hit armoured bricks (1.5× points, cracked look after a hit); `X` = indestructible metal. `brick_circuit` shader gains `mode` 0–3. `enemy_tier() = (level-1)/5`: speed ×(1 + 0.4·tier), spawn interval ÷(1 + 0.5·tier), max enemies +tier, orbits steer toward the ship from tier 1.
- **Status:** Accepted

### D-074 — Auto-fire at max charge; shield-hit and serve-cannon sounds
- **Date:** 2026-11-21
- **Decision (director):** maximum-level charged shots fire automatically; the ball's rebound off the ship sounds like a laser hitting a shield; serving plays a laser-cannon sound.
- **Implementation:** reaching `max_level()` (3, or 1 for Bounce) fires at once and blocks re-charging until the flippers are released. New `tb_shield` and `tb_fire` synth patches.
- **Status:** Accepted

### D-075 — LOW POWER only on long holds; capsule volume
- **Date:** 2026-11-21
- **Decision (director):** with an empty bar, show LOW POWER and its sound only if both flippers are held for more than 0.5 s. Give the capsules volume (shading on the sphere and the text). Shift still seemed to stick, so the flipper keys moved (final choice in D-077).
- **Implementation:** `blast_fail` fires once per hold after `LOW_POWER_HOLD` = 0.5 s. Capsule: low emission, glossy specular, rim light, small coloured key light, dark drop-shadow copy of the letter. Fix: capsules keep falling while waiting to serve.
- **Status:** Accepted

### D-076 — Power-laser effects, full bar per level, DMD level-change boost
- **Date:** 2026-11-21
- **Decision (director):** the P charge plays only the level-3 sound and particles; the power bar is full at the start of each level; add a DMD animation for the level-change ship boost.
- **Implementation:** P emits only `charge_start(3)` / `charged(3)`. `next_level()` sets `power = 1.0`. New DMD clip `ship_boost` (pixel ship scaling up on belly flames, star streaks, exit flash; new `Painter.block`). The outro lift-off moves to 0.9 s so "LEVEL CLEAR!" reads first.
- **Status:** Accepted

### D-077 — Default flipper keys: arrow keys (supersedes the keyboard part of D-019)
- **Date:** 2026-11-21
- **Decision (director):** `\` didn't work, so the flippers use the Left/Right arrow keys.
- **Why:** arrows exist in the same place on every keyboard layout and avoid the Shift / accessibility-shortcut problems.
- **Consequences:** `flip_l = key:Left`, `flip_r = key:Right`; controller unchanged (L1/R1). Encoders that send Shift can be remapped in the operator menu.
- **Status:** Accepted

### D-078 — Capsules refill one bar level; triple at 20°; ion beam one column
- **Date:** 2026-11-21
- **Decision (director):** grabbing a power-up capsule restores 1 level of the power bar; the triple shot's side bolts fly at 20° instead of 45°; the ion cannon must not break 2 brick columns at once.
- **Implementation:** collecting adds 1/3 bar (capped). `TRIPLE_ANGLE = 20`. `_ion_beam` burns only the brick column whose centre is closest to the beam (enemies anywhere in the beam still die).
- **Status:** Accepted (supersedes the ±45° of D-072)

### D-079 — Reverb on bounce and explosion sounds
- **Date:** 2026-11-21
- **Decision (director):** add a bit of reverb to the bounce and explosion sound effects.
- **Implementation:** the synth gets a `reverb: [decay_s, wet]` option, a small Schroeder room (4 damped feedback combs at 29.7/37.1/41.1/43.7 ms plus 2 allpasses) that extends the sample by its tail. Applied to `tb_shield` (ball bounce, 0.6 s / 0.3), `tb_explode` (1.0 s / 0.35), `tb_enemy_die` (0.9 s), `tb_explode_big` and `tb_ship_die` (1.4 s). These are rendered once at game load, which adds about 1.3 s of load time; there's no cost during play.
- **Status:** Accepted

### D-080 — 2-screen backglass: dedicated art, framed DMD at the bottom centre
- **Date:** 2026-11-21
- **Decision (director):** add `_2screen` versions of the backglass (on/off). On 2-screen cabinets, place the DMD at the bottom of the second screen, centred, with a frame around it.
- **Implementation:**
  - **Setting:** the existing operator layout setting (Windowed / 2 screens / 3 screens, D-006) chooses the mode. `Screens.dmd_in_backglass` is true for 2 screens, or whenever DMD output = backglass. The windowed dev layout honours it too, as a preview (`--display.dmd_sink=backglass`).
  - **Placement:** the backglass art is no longer squashed above a strip; it fills the screen. The DMD keeps its dot aspect, centred in `dmd_region`, whose default changes to `0.25,0.78,0.5,0.18`. Around it there is a bezel: a gunmetal border with a bright bevel, a drop shadow, and a thin cyan glowing inner trim.
  - **Art:** Tilt Breaker loads `backglass_{off,on,mask,mask_logo}_2screen.png` in that mode. `prepare_backglass_lights.py` gains a suffix argument with grouping tuned for the higher framing: engines below 42 % height, the logo above 22 %, and a comet touching the logo split off into shots.
- **Status:** Accepted (supersedes the full-width DMD strip of D-013)

### D-081 — Tilt Breaker background music
- **Date:** 2026-11-21
- **Decision (director):** use "n-Dimensions (Main Theme - Retro Version)" (opengameart.org/content/space-dimensions-8bitretro-version, CC BY 3.0) as Tilt Breaker's background music.
- **Implementation:** converted to `assets/audio/music/breakout/n_dimensions.ogg` (Vorbis q6, untrimmed, because it already loops cleanly). The original is kept in `assets/source/breakout/`. `game.gd start()` plays it on the Music bus, looping, through attract, intro and play.
- **Attribution:** "Matthew Pablo" (from the MP3's artist tag). The OGA page returned 403 to automated fetching, so the licence and credit name need a manual check and screenshot, like the other OGA tracks.
- **Status:** Accepted

### D-082 — Tilt Breaker attract-mode music
- **Date:** 2026-11-21
- **Decision (director):** "My Very Own Dead Ship" by yd (CC0, opengameart.org/content/background-space-track) is the music for Tilt Breaker's attract mode. The director also confirmed D-081's track as CC BY 3.0 by Matthew Pablo.
- **Implementation:**
  - `_enter_attract()` plays `dead_ship_attract.ogg`, and `_begin_intro()` crossfades to the game track (n-Dimensions). `--tb-skip-intro` starts the game track directly.
  - **Format:** the director asked for a conversion to MP3, but the file was already Ogg Vorbis, the project format (D-023). It stays OGG: re-encoding to MP3 loses quality, and MP3 encoder padding puts a gap in loops. The 0.76 s of leading silence was trimmed with `to_ogg.sh trim` for a gapless loop.
- **Status:** Accepted

### D-083 — Smooth explosions (supersedes the pixel-art look of D-046)
- **Date:** 2026-11-21
- **Decision (director):** make the explosion effects less pixelated; they clashed with the rest of the art style.
- **Implementation:**
  - `pixel_explosion.gdshader` is replaced by `explosion.gdshader`. It's a billboard fireball with an fbm-noise billowing edge, an ease-out expansion and a smooth heat gradient (white → yellow → orange → brick colour). A faint shockwave ring travels ahead of it and the whole effect fades over 0.55 s. There's no UV quantising or dither any more.
  - The square pixel debris becomes soft additive round sparks (a shared radial-gradient material) that cool from white to the brick colour and shrink as they fade.
  - This applies to every explosion that goes through `_explode_brick`: bricks, armour cracks, enemies and lost shots.
- **Status:** Accepted

### D-084 — Lost shield ends the power-up; yellow recharge flash
- **Date:** 2026-11-21
- **Decision (director):**
  - When the shield is used up, return to the normal plasma cannon.
  - Every time the power bar recharges a level, the ship flashes yellow briefly. For 3-level guns that's every third of the bar; for 1-level guns, when the bar is full.
- **Implementation:**
  - **Shield:** the barrier save calls `_end_powerup()`. The bar and the charged shot come back, and the DMD badge clears.
  - **Flash:** a yellow additive `material_overlay` on all ship meshes, fading over 0.3 s, quadratic. It triggers when `floor(power × levels)` rises during play. Bounce and Ion count as 1-level guns; Lightspeed and Shield have no bar, so they never flash. Capsule refills count as recharges.
- **Status:** Accepted

### D-085 — Ship settles before the level-change lift-off
- **Date:** 2026-11-21
- **Decision (director, bug):** if the ship was moving when the level ended, the transition kept its offset position, bank and side thrusters. Reset it to neutral before it flies off.
- **Implementation:** `_begin_outro()` clears the paused sim's `paddle_vx`, so per-frame banking levels out and the side thrusters cut. During the 0.9 s before lift-off, the ship glides (smoothstep) from where it was to the centre of the field. Then it lifts off on the belly engines as before.
- **Status:** Accepted

### D-086 — 2-screen DMD 20 % bigger
- **Date:** 2026-11-21
- **Decision (director):** make the 2-screen DMD 20 % bigger.
- **Implementation:** the default `dmd_region` changes from `0.25,0.78,0.5,0.18` to `0.2,0.755,0.6,0.216`. The DMD is about 933×233 px at backglass base resolution (it was 777×194), and its frame keeps a ~15 px margin above the bottom edge.
- **Status:** Accepted (refines D-080)

### D-087 — Explosions revised: solid brick-coloured fireball, shard debris
- **Date:** 2026-11-21
- **Decision (director):** after D-083, the fireball transparency was too strong and created a weird hue; the particles were tiny dots that didn't feel like debris; debris should match the brick colour.
- **Implementation:**
  - **Fireball:** `explosion.gdshader` switches from additive to normal blending, so it reads solid over the bricks. Its palette is white-hot core → brightened brick colour → deep brick colour, with no orange stage. Noise holes open up only in the second half of its life.
  - **Debris:** 16 tumbling box shards (0.13×0.05×0.09, scale 0.5–1.5) in a lit, glowing material in the brick's colour (cached per colour). They spin up to ±720°/s and shrink to nothing over 0.8 s.
- **Status:** Accepted (supersedes the look of D-083)

### D-088 — Shell screens show each game's backglass art
- **Date:** 2026-11-21
- **Decision (director):** on the game select screen, the backglass shows the selected game's backglass, not its logo; the same applies to the high score screens.
- **Implementation:**
  - **Registry:** `get_info()` gains an optional `backglass` path (Tilt Breaker: the lit `backglass_on.png`). `Registry.backglass_art(id)` picks its `_2screen` version when `Screens.dmd_in_backglass`, and `Registry.backglass_rect()` builds a full-screen cover TextureRect.
  - **Screens:** the picker, the attract-mode high-score pages and the initials-entry screen show the art. Games without backglass art keep the old fallback (logo, then styled title on the picker; title or "NEW HIGH SCORE" text elsewhere). The initials screen still shows "NEW HIGH SCORE" on the table.
- **Status:** Accepted

### D-089 — Turbo Run prototype: 3D road, auto/manual pedals, drift, nitro
- **Date:** 2026-11-21
- **Decision (director):** start the racer prototype using the director's `red_car.glb`. Gameplay in the OutRun style: a road with turns and ups and downs, racing the clock, checkpoints, obstacles beside the road, traffic, and an emphasis on drifting in corners. Automatic accelerate/brake on 2+1 buttons, manual on 4 buttons. Holding 2 buttons for 2 seconds fires nitrous. Models should be PS2-level with 16-bit-looking textures, made with ComfyUI/Blender when needed.
- **Implementation:**
  - **Sim and track:** pure `games/racer/sim.gd` plus `track.gd`, headless-tested. Road coordinates are s/x. Curves push the car outwards by curvature × v² × 0.21, against a steering authority of 12 m/s, so the sharpest curves can't be held at full speed without drifting or braking.
  - **Drift:** while drifting, the push is 45 %, the steering is ×1.25 and the drag is small. Drifting refills nitro.
  - **Nitro:** both flippers held for 2 s, which also means no steering meanwhile.
  - **View:** `game.gd` streams 100 m road chunks (one SurfaceTool strip each, `road.gdshader` with 25 cm texels and 8 m light/dark bands) and MultiMesh props built in code from a 160×32 procedural atlas (`scenery.gd`).
  - **Cars:** `car.gdshader` samples the car texture nearest. Traffic recolours it with a per-instance hue rotation.
  - **Camera and effects:** a chase camera with FOV kick, drift roll and shake, CPU particle tyre smoke and dust, and nitro flames.
  - **Sound:** engine and squeal are generated looping WAVs; the other sounds are Synth one-shots.
  - **Music:** the CodeManu menu and race loops (D-033).
- **Car model:** the original is kept in `assets/source/racer/`. `scripts/tools/prepare_racer_car.py` (headless Blender) decimates it from 10.8k to 4k tris, scales it to 4.4 m, drops the normal and ORM maps, and writes a 256 px albedo PNG. The game samples that PNG directly, because the glb's embedded texture didn't come through Godot's import. The model's nose is +Z, so the view turns it 180°.
- **Why 3D instead of a sprite scaler (GDD §5.3 proposal):** the director supplied a 3D car and asked for PS2-level models. Real 3D gives hills, banking views and drift yaw for free. The 16-bit look comes from texel-snapped shaders and nearest filtering.
- **Dev flags:** `--rc-skip-intro` and `--rc-autopilot`. The attract mode is the autopilot driving.
- **Tuning to confirm in playtests:** start time 45 s, +34 s per checkpoint every 1.8 km, top speed 288 km/h (360 with nitro), drift entry above about 150 km/h.
- **Status:** Accepted (prototype)


### D-090 — Turbo Run car: keep the full mesh, no decimation (supersedes the car-model line of D-089)
- **Date:** 2026-11-21
- **Decision (director feedback "the car model looks broken"):** the D-089 collapse-decimate from 10.8k to 4k tris tore the red car's UV seams and smoothing, which caused black slivers, smeared paint and faceted panels. The game now uses the full 10.8k-tri mesh, which is already a PS2-level budget. The PS2/16-bit look comes only from the 256 px nearest-filtered albedo and the dropped normal/ORM maps.
- **Tool:** `prepare_racer_car.py` decimates only when given a tris target (default 0 = keep the mesh). It also takes an optional texture size.
- **Cost:** player plus 10 pooled traffic cars is about 120k tris, trivial for the cabinet GPU.
- **Lesson:** don't collapse-decimate textured AI meshes blindly. Render a before/after check (Blender workbench) before shipping a reduced model.
- **Status:** Accepted

### D-091 — Turbo Run: cel-shading render style
- **Date:** 2026-11-21
- **Decision (director approved Claude's recommendation):** cel-shade the racer.
  - **Cars:** `car.gdshader` has a custom `light()` with 3 flat diffuse bands and one hard highlight; metallic is off.
  - **Props:** the scenery material uses Godot's toon diffuse with specular disabled.
  - **Outlines:** an inverted hull (`games/racer/toon.gd`, `shaders/outline.gdshader`) on the cars and roadside props. It is pushed along normals averaged per position, so UV seams and hard edges don't crack it. The width grows with distance, so it stays about 2–3 px on screen.
  - **Left unoutlined:** road, sky and mountains, so the distance stays clean through the fog.
- **Why an inverted hull, not a screen-space edge pass:** it is cheap, works with pooled traffic and MultiMesh props, and doesn't produce noisy edges on the pixel textures.
- **Consequences:**
  - Mirrored transforms would flip the hull's culling, so props are never mirrored. Left lamps are turned 180°, and left chevrons are a separate mesh (`chevron_l`) with flipped UVs.
  - The dev flag `--rc-no-toon` shows the plain look for comparison.
- **Status:** Accepted (prototype look, pending director review)

### D-092 — Turbo Run: cars turn like 32-angle sprites, steering turns the nose on straights
- **Date:** 2026-11-21
- **Decision (director):** instead of smooth realistic turning, cars behave as if there were only 32 views of the car around 360° (simulated sprites). Steering left or right on a straight should visibly turn the car a bit, not only in corners.
- **Implementation:**
  - `game.gd` snaps each car's yaw *relative to the camera view* to steps of 11.25° (`SPRITE_ANGLES` = 32), so the car pops between views like a pre-rendered sprite set. This covers the player (steer, drift and crash spin) and traffic.
  - Full steer adds 0.3 rad of nose turn (`STEER_YAW`, about 1.5 steps). It used to be 0.08 rad, which was below one sprite step.
  - Body roll is removed, since a sprite can't lean. Pitch still follows the hills.
- **Status:** Accepted (prototype)

### D-093 — Turbo Run music: the five CodeManu "action" loops
- **Date:** 2026-11-21
- **Decision (director):** the `bgm_action*` tracks (CodeManu, CC BY 3.0, confirmed by the director) are the right music for Turbo Run. They were already in the repo as `assets/audio/music/racer/codemanu_action_1..5.ogg` (D-033), but only `action_1` played and attract mode used the menu loop.
- **Implementation:**
  - Attract plays `action_5`.
  - Each race starts on the next action track in turn, and every checkpoint (new stage) fades to the following one.
  - `codemanu_menu.ogg` stays in the repo but is no longer used by the racer.
- **Status:** Accepted

### D-094 — Turbo Run: no hillsides across the road
- **Date:** 2026-11-21
- **Problem (director):** at some point a green hill went across the track.
- **Cause:** the ground strip reaches 140 m to each side and rises away from the road. On the inside of tight curves (radius ~75 m) it folded back over the road. Long curve sections could also turn up to ~320°, so the road looped back and one stretch's hillside landed on another.
- **Fix:**
  - **Track:** a curve section turns at most 110°, and the overall heading stays within 80° of the start direction. If a curve would pass that, it turns the other way or is shortened. The road always makes forward progress and never doubles back.
  - **View:** on the inside of a curve the ground stops at 0.75 × radius, with a floor at the kerb plus 4 m.
  - **Test:** for 3 seeds over 30 km each, the heading stays within the limit and no stretch comes within 160 m of road 400 m or more earlier.
- **Status:** Accepted

### D-095 — Turbo Run music starts on action_3 (amends D-093)
- **Date:** 2026-11-21
- **Decision (director):** attract and the first race play `codemanu_action_3`. Later races and checkpoints step on from there (4, 5, 1, 2, …).
- **Status:** Accepted

### D-096 — UI rule: blinking and changing elements never move their neighbours
- **Date:** 2026-11-21
- **Problem (director):** in Turbo Run's attract screen, the flashing PRESS START made the instructions below it move up and down. That is bad UX: changes in one UI element must not make others dance.
- **Cause:** the blink toggled `visible`, and a hidden Control collapses in its VBoxContainer. Tilt Breaker's attract screen had the same bug.
- **Rule:** blink with `modulate.a`, which keeps the layout space. Elements whose text changes length inside a container get a fixed minimum size or their own anchored slot.
- **Status:** Accepted

### D-097 — Turbo Run nitro is a bar that drains while held and refills over time (supersedes D-089's charges)
- **Date:** 2026-11-21
- **Decision (director):** instead of hold 2 s, then fire a charge, nitro is a bar.
  - **Drain:** holding both flippers burns it for as long as they are held.
  - **Refill:** it recovers over time when not in use.
- **Tuning:**
  - Both flippers must be held 0.15 s before it burns, so a stray double tap doesn't fire it.
  - A full bar lasts 4 s.
  - It refills from empty in 14 s, starting 1 s after the last burn.
  - Drifting adds 6 % per second, and each checkpoint adds 30 %.
  - Emptying the bar or crashing stops the burn until both flippers are released.
- **HUD:** one 300 px bar replaces the 3 pips and the hold-progress bar. It flickers white while burning and dims when low.
- **Sounds and strings:** the hold-charge and +1 sounds and the `RC_NITRO_PLUS` string are removed.
- **Exhaust flames:** they are now children of the car body (they used to be on the road frame), so they follow its yaw, drift and sprite steps. They sit on the model's exhaust pipes (x ±0.57 m, 0.28 m up, at the rear bumper), which are lower and wider than before. The cone is thinner (0.1 m radius).
- **Status:** Accepted (tuning pending playtest)

### D-098 — Turbo Run: roll-over crashes, stepped crash animation, low camera, nitro gauge
- **Date:** 2026-11-21
- **Decisions (director):**
  - **Roll-over crash:** hitting a big roadside obstacle (palm, rock or lamp) flips the car over sideways. `sim.flipping` and `flip_dir` make it roll away from the obstacle, the crash lasts 2.0 s (`FLIP_TIME`) and speed drops to 10 m/s or less. Chevron signs and traffic still cause a spin-out.
  - **Sprite-like crash animation:** fewer animation steps, to simulate sprites. Crash animations advance on 10 fps steps (`ANIM_FPS`). A roll-over is a hop of 1.6 m with one full sideways roll shown in 8 poses (45° each), around the body's middle. Spin-outs are stepped too. Yaw stays snapped to the 32 views (D-092).
  - **Camera:** lower and closer to the road (2.3 m, was 3.6 m), with the car kept at the same height on screen. The camera pitches so the car sits 15.9° below the screen centre (`CAM_CAR_DEG`, the old framing). The horizon now sits just above the car.
  - **Nitro gauge:** the bar becomes a half-dial gauge (`games/racer/nitro_gauge.gd`): 14 lit segments, a needle and a percentage in a fixed-width slot. It starts at 100 %. The old bar's background stretched wider than its fill, so a full bar looked partly empty.
- **Status:** Accepted (prototype)

### D-099 — Turbo Run traffic: both directions, trucks
- **Date:** 2026-11-21
- **Decision (director):** add the director's `truck.glb` to the road, and have cars drive in the correct lane directions. Some traffic is caught up from behind, and some comes from the front.
- **Lanes:** right-hand traffic.
  - The two right lanes (x > 0) drive our way and are caught up from behind.
  - The two left lanes are oncoming (`v < 0`). They spawn further out (560–810 m), because they close fast.
  - Trucks and 40 % of cars keep to the outer, slow lane of their side.
- **Mix:**
  - 40 % of spawns are oncoming.
  - 25 % are trucks, with at most 3 on the road at once.
  - Trucks are 10 m × 2.66 m and drive at 20–26 m/s (18–24 m/s oncoming).
  - The traffic target is min(4 + checkpoints, 11).
- **Collisions:**
  - Checks use each vehicle's own length and width.
  - Any hit with oncoming traffic is a crash.
  - Hitting a truck (head-on, or rear-ending it at more than 22 m/s) rolls the car over, since trucks are big obstacles (D-098).
  - Bumping a truck doesn't speed it up.
  - Near misses and passes score in both directions.
  - The autopilot looks further ahead for oncoming traffic.
- **View:**
  - Pooled nodes per kind: 10 cars and 3 trucks.
  - Oncoming vehicles face the camera, also snapped to the 32 sprite views.
  - Trucks aren't hue-shifted.
- **Truck model:** the full 11k-tri mesh is kept and scaled to 10 m (2.66 m wide, 3.28 m tall), with a 512 px texture because it is big on screen. `prepare_racer_car.py` gained a length argument.
- **Status:** Accepted (prototype)

### D-100 — Silent test runs; own tyre-smoke puffs
- **Date:** 2026-11-21
- **Silent runs (director):** mute the game when testing. `scripts/dev_run.sh` passes `--audio-driver Dummy` by default, and `PINGAMES_DEV_SOUND=1` keeps sound.
- **Tyre smoke:** the `CPUParticles3D` rear-wheel emitters sometimes drew a pure-black puff fixed at the emitter, at the start of drifts. It happened with cel shading on and off, and disappeared with the smoke off. They are replaced by our own pooled billboard puffs: one MultiMesh with up to 192 puffs, spawned every 16 ms per wheel and fading over 0.6 s. This gives full control over each puff.
- **Status:** Accepted

### D-101 — Turbo Run harder: more traffic, longer stages, crashes stop the car, 90° roll-over
- **Date:** 2026-11-21
- **Decision (director):** the race is too easy.
  - **Traffic:** the target is now min(7 + 2 × checkpoints, 16), up from min(4 + n, 11). Trucks go up to 4 at once, and the view pools are 16 cars and 4 trucks.
  - **Checkpoints:** every 2.3 km, up from 1.8 km. The time bonus is unchanged, so each stage is tighter.
  - **Crash stop:** every crash ends with the car stopped dead for 1.5 s (`CRASH_STOP`) while the clock keeps running. `sim.crash_progress()` drives the animation and `sim.stalled()` covers the stop. There is no smoke or squeal while stopped.
  - **Big crash** (roll-over, D-098): the car first slews 90° across the road (first 25 % of the 2 s animation), then hops and rolls one full turn about its own length, so it tumbles towards the front of the road (to 80 %). It lies still, and in the last 0.4 s of the stop it turns back to face the road. Everything is stepped like sprite frames.
  - **Spin-out:** now two full turns, so it ends nose-forward before the stop.
  - **Smoke:** puffs come less often at low speed, so they don't pile up into one opaque cloud.
- **Status:** Accepted (tuning pending playtest)

### D-102 — Tilt Breaker: losing a life refills the power bar
- **Date:** 2026-11-21
- **Decision (director):** after losing a life (ball drained or ship destroyed), the blast power bar resets to 100 % (3 cells).
- **Status:** Accepted

### D-103 — Turbo Run: gears, nitro pick-ups, dashboard dials, checkpoint on momentum (supersedes D-097, and D-098's nitro gauge)
- **Date:** 2026-11-21
- **Decisions (director):**
  - **Checkpoint on momentum:** after TIME UP the car coasts (7 m/s² decel, still steerable, no auto-brake). If it reaches the next checkpoint before stopping, the time is added, JUST MADE IT! shows and the race goes on. The game only ends once the car stops short.
  - **Nitro is a pick-up:** the bar is replaced by canisters on the road, every 0.7–1.2 km in any lane (the first on the start straight). Driving through one gives 5 s of boost, up to 100 m/s; another canister restarts the 5 s. A crash ends the boost. Canisters are glowing cyan bottles at 1.8× scale, cel-outlined, spinning and bobbing on stepped 10 fps frames.
  - **Gears L and H:** both flippers held 0.5 s shifts. Holding on doesn't shift again; release both first. L pulls 1.25 × ACCEL but tops out at 50 m/s (180 km/h, the rev limiter). H pulls 0.3 × at 0 rpm, rising to 1.05 × at 60 % rpm, and tops out at 80 m/s. L is much faster off the line, and the best shift point is near the redline (rpm ≥ 0.88). The autopilot shifts by itself, and the race starts in L.
  - **TABLE dashboard:** the director's reference icon style for all dials (`games/racer/dial.gd`): a segmented arc from thin dashes to thick blocks, lit to the value, with a needle and a ring hub. Bottom row: a tachometer (0–8 × 1000 rpm, red from 7), a GEAR box (L yellow, H white) with a blinking SHIFT light and a nitro timer strip, and a speedometer (0–360 km/h, digital readout under the hub). Everything has fixed-size slots (D-096). `nitro_gauge.gd` is removed.
  - **DMD dashboard:** `Dmd.show_custom(callable)` is a new API for game-drawn frames, called with the Painter each frame, with flashes still drawn over it. The racer draws a segmented speed dial with a needle, digital speed and KM/H, the score, a gear box, the clock, and a 13-cell horizontal tachometer bar (green, yellow, red from 7/8) that blinks red when it's time to shift.
- **Strings:** the DMD TIME and SPEED keys and NO NITRO are removed. New keys: RC_SHIFT_HINT, RC_GEAR, RC_GEAR_L, RC_GEAR_H, RC_GEAR_FLASH, RC_SHIFT, RC_RPM and RC_JUST_MADE_IT.
- **Status:** Accepted (tuning pending playtest)

### D-104 — Turbo Run attract music: "Maximum Overdrive" by Bogart VGM
- **Date:** 2026-11-21
- **Decision (director):** Turbo Run's attract mode plays "Maximum Overdrive" by Bogart VGM (https://opengameart.org/content/maximum-overdrive, CC BY 3.0, as stated by the director; the page refuses automated reads, so the license wasn't re-checked by tool).
- **File:** `assets/audio/music/racer/bogart_maximum_overdrive.ogg`, converted from the director's MP3 (Vorbis q5, 3:30) and looped by `Audio.play_music`.
- **Races:** they still use the CodeManu action loops, starting on action_3 (D-093, D-095).
- **Status:** Accepted

### D-105 — Turbo Run: TIME UP slide, high beams, music per 4 stages, faster rolling crash
- **Date:** 2026-11-21
- **Decisions (director):**
  - **TIME UP slide:** when time runs out, the car swings 90° (6 stepped frames over 0.6 s, nose towards the inside of the bend) and slides to a stop sideways with tyre smoke and squeal. It turns back if a checkpoint reached on momentum saves it (D-103).
  - **High beams:** an oncoming car flashes its high beams (flash-flash-pause) while you drive at it in its lane: 8–170 m ahead with lateral overlap under 2.6 m. It honks once, two tones with an echo. The flares are additive pixel-puff billboards at each model's headlights (car 0.95 m, truck 1.3 m), and the sim exposes `traffic.flash`.
  - **Music:** the race song stays the same through stages 1–4, changes at stage 5, then every 4 stages (`MUSIC_STAGES`). Each race still starts on the next song (D-095).
  - **Rolling crash:** 1.5× faster (`FLIP_TIME` is now 1.33 s, was 2.0). The car keeps tumbling down the road: speed is capped at 30 m/s and drops evenly to 0 by the end of the roll (about 20 m). A head-on with oncoming traffic stops the car on the spot instead, so it doesn't tumble through the other vehicle.
- **Status:** Accepted

### D-106 — Turbo Run: stage 1 always plays action_3; rolled car slides to a stop
- **Date:** 2026-11-22
- **Music (director):** stage 1 had gone back to the song the director doesn't like, because each new race moved on one song (D-093), so by the third race it was action_1 again. Now every race starts on action_3 (`FIRST_TRACK`), and songs change only at stage 5, 9, … (D-105). This supersedes D-093's "next song each race".
- **Rolled-car slide (director: "stops like a dead stone"):** a roll-over now goes roll → slide → stop.
  - **Roll:** the car rolls at up to 30 m/s, slowing at only 6 m/s².
  - **Slide:** it lands on its side and keeps sliding, smoking, at 11 m/s² until it stops (`sim.crash_slide`).
  - **Stop:** only then does the 1.5 s `CRASH_STOP` start.
  - **Distance:** about 50 m from the hit to the stop, up from about 20 m.
- **Status:** Accepted

### D-107 — Turbo Run art direction: pixel renderer, painted sky, sprite palms/bushes/signs (supersedes D-091's ink outlines)
- **Date:** 2026-11-22
- **Target (director):** the director's pixel-art mock-up: a 16-bit sunset highway with a red sports car, traffic and trucks. The director's notes: no guardrails; add signs, super-scaler style bushes and road signs; sprite-based palms; ignore car lights; no thick outlines.
- **Pixel renderer:** the 3D world renders in its own 360 × 640 SubViewport (1/3 of the TABLE), shown full-screen with nearest upscaling and `pixel_post.gdshader` (24 levels per channel, 4 × 4 Bayer dither, +12 % saturation). The HUD stays at full resolution on top. Ink outlines are thinned to about 1 low-res pixel (`outline.gdshader` width 0.03).
- **Sky:** a Qwen-Image pixel-art sunset panorama (sun, clouds, stars, purple mountains) on a 2000 m ring that follows the camera (`sky_panorama.gdshader`). The image covers half the ring, is mirrored for the other half, and its sun faces the start direction. The procedural sky takes the image's top colour, and fog takes the mountains' colour. The procedural mountains shader and the light's sky sun are removed.
- **Sprites** (`games/racer/sprites.gd`, `assets/sprites/racer/`): unshaded, alpha-scissor, nearest, Y-billboard quads in the chunk MultiMeshes.
  - **Palms:** 2 variants, 9.5–11 m.
  - **Bushes:** 2 variants. They line both sides densely, 70 % per side every 9–16 m, as scenery only (no collision, so leaving the road is unchanged).
  - **Curve warning signs:** they replace the 3D chevrons, mirrored for left turns.
  - **Green direction signs:** on straights every 350–650 m.
  - **Overhead gantries:** spanning the road about every 1.4 km on straights, facing the road rather than billboarded.
  - Rocks and lamps stay low-poly 3D.
- **Track:** new object kinds `bush`, `sign` and `gantry`. The objects are re-sorted by s after each section is placed, because `objects_between` binary-searches them.
- **Art pipeline:** `scripts/tools/comfy_qwen.py` (Qwen-Image 2.1 through the local ComfyUI API) generates the art, and `scripts/tools/prepare_racer_sprites.py` cuts out the white background, removes grey-framed holes (the gantry truss) and does a whole-factor nearest downscale with hard alpha. Originals are kept in `assets/source/racer/gen/`. Passing the director's mock-up as a reference image made Qwen redraw the whole scene, so prompts describe the style in words instead.
- **Next:** road dressing to match the highway look (the kerbs and sand are still the race-track style), lighting tuning, speed streaks, sparks.
- **Status:** Accepted (in progress)

### D-108 — Tilt Breaker uses its 2-screen backglass everywhere; new logos
- **Date:** 2026-11-22
- **Decisions (director):**
  - **Tilt Breaker backglass:** the `_2screen` backglass art (framed with room for the DMD, D-080) is used on 3-screen cabinets too, in game and on the shell screens (`backglass` info key → `backglass_on_2screen.png`). The 3-screen textures are removed; their originals stay in `assets/source/breakout/`.
  - **Tilt Breaker logo:** the updated `tilt_breaker_logo_horiz.png` (the i is now dotted with a plasma orb) gives a new DMD logo.
  - **Turbo Run logo:** the director's `turborun_logo.png` is the picker logo and the DMD logo (79 × 32). It also appears on the attract screen and the backglass, replacing the styled text title. The backglass shows the game's sunset sky with the logo until there's real backglass art. The PROTOTYPE label is gone.
- **Pending:** the updated `breaker_lights_off_2screen.png` has the orb-dotted i, but `breaker_lights_on_2screen.png` in the asset folder is still the old lit art without it. Pairing them would make the logo change shape when it lights, so the backglass light textures wait for a matching lit version.
- **Status:** Accepted

### D-109 — Turbo Run backglass art with lights; Tilt Breaker lit logo updated
- **Date:** 2026-11-22
- **Turbo Run:** the director's `turborun-backglass_{off,on}` pair replaces the sky-and-logo placeholder (D-108). `scripts/tools/prepare_racer_backglass.py` differences the pair into two light groups: the logo (top-right box, `backglass_mask_logo.png`) and lights (R channel: headlights, truck lights, sparks, stars). It reuses Tilt Breaker's lit-backglass shader.
  - **Attract:** the logo blinks slowly and the lights stay on.
  - **Race:** both groups are on. Checkpoints, nitro and near misses flash them, and a crash makes the lights flicker out for 0.8 s.
  - **Game over:** only the logo stays lit.
  - The info key `backglass` points at the lit art for the shell screens.
- **Tilt Breaker:** the director re-saved `breaker_lights_on_2screen.png` with the orb-dotted i, matching the off art, so the 2-screen light textures are rebuilt (engines 3, shots 5, impacts 8, logo 2 regions). This resolves D-108's pending item.
- **Status:** Accepted

### D-110 — Turbo Run gear indicator is a lever in an H/L gate
- **Date:** 2026-11-22
- **Decision (director):** the TABLE gear indicator becomes a shift lever with L and H positions, instead of a letter in a box.
- **Implementation:** `games/racer/gear_lever.gd` draws a top-down shift gate with a slot, H at the top and L at the bottom. The knob is yellow in L and white in H, and the lit position's letter is bright. On a shift the knob slides between the two positions in 3 stepped frames over 0.12 s (sprite-like, D-098). The plate is a fixed 150 × 210 slot, so nothing else moves (D-096). The DMD gear box is unchanged.
- **Status:** Accepted

### D-111 — Turbo Run: Maximum Overdrive for stages 1–5
- **Date:** 2026-11-22
- **Decision (director):** stages 1–5 play "Maximum Overdrive" (Bogart VGM, D-104), carried on seamlessly from attract mode. Stage 6 switches to the CodeManu action songs, starting on action_3, and they change every 4 stages after that (stages 10, 14, …). This supersedes the stage-1 song in D-106 and the stage-5 switch in D-105.
- **Status:** Accepted

### D-112 — Turbo Run: shift effects, revving on the grid, crash downshift, new sounds
- **Date:** 2026-11-22
- **Decisions (director):**
  - **Downshift:** puffs of tyre smoke from the rear wheels for 0.5 s, plus a short tyre chirp. No chirp during a crash.
  - **Upshift:** a short exhaust flame from both pipes (0.25 s, half the nitro flame's length, base kept on the pipe) and a backfire crackle.
  - **Revving on the grid:** during the countdown, holding a flipper revs the engine. rpm rises at 2.2/s and falls at 1.4/s; the tachometer and engine sound follow, and the rev limiter bounces the pitch at the top. The car doesn't move.
  - **Crash downshift:** every crash shifts to L by itself, so the car pulls away again properly.
  - **Sounds:** the timer, drift-points and nitro beeps are replaced with richer 16/32-bit style effects. The timer is a woodblock tock. Banking drift points plays a bell cascade with an octave-down shadow, coin shimmer, echo and reverb. Nitro is a turbo whoosh with a growl, a sub-bass boom and a shimmering tail in a big reverb.
- **Status:** Accepted

### D-113 — Turbo Run: night from stage 5, with faked car and lamp lights
- **Date:** 2026-11-22
- **Decision (director):** stage 5 transitions to night. Low beams come on for every car, and the lights from cars and lamp posts are simulated with transparent flat polygons.
- **Fade:** from stage 5 the scene fades to night over 8 s and stays night. Attract mode is always day.
  - **Backdrop:** the sky keeps the clouds' shapes in deep blues, and the sun turns into a pale moon. The plain sky above it is graded the same way, in linear colour.
  - **Lighting:** ambient light, the sun (now moonlight) and fog turn moonlit blue. The pre-lit sprites are tinted towards (0.3, 0.34, 0.58).
- **Lights** (`games/racer/night.gd`): additive, unshaded flat polygons with vertex-colour gradients, sharing materials whose alpha follows the night level.
  - **Cars, player and traffic:** a 22 m low-beam strip on the road ahead, small headlight glows and red tail lights. The player's lights hide during a roll-over.
  - **Lamp posts:** a light pool on the road under the head (pitched with the road), a faint vertical cone of light from the head, and a glow at the head. They are one MultiMesh per chunk.
- **Dev flag:** `--rc-night` forces night from the start.
- **Status:** Accepted

### D-114 — Turbo Run: off-road crash recovery, TRN plate, steering delay
- **Date:** 2026-11-22
- **Decisions (director):**
  - **Off-road crash recovery:** a crash that ends off the road puts the car back on it. During the 1.5 s stop, the car slides over to the outer lane (`RECOVER_X`, ±5.6 m) and arrives as the stop ends.
  - **Number plate:** the hero car has a rear plate reading TRN (`RC_PLATE`): a pale 0.56 × 0.15 m plate with dark PinPixel letters on the rear bumper.
  - **Steering delay:** the nose only turns once steering has been held for 0.15 s (`STEER_DELAY`), then eases in. Short flipper taps still steer the car, but no longer flick the sprite angle back and forth.
- **Status:** Accepted

### D-115 — Turbo Run: DMD event animations, nitrous tank pick-up
- **Date:** 2026-11-22
- **DMD animations (director: small animations for near miss, nitro, gear shift, crash, etc.):** `games/racer/dmd_anims.gd` holds pixel animations played with `Dmd.play`. They replace the plain text flashes.
  - **Near miss:** another car whooshes past ours with sparks.
  - **Nitro:** the car lunges forward on a flickering flame through speed lines.
  - **Shift:** the knob jumps across an H/L gate in stepped frames. It isn't shown for a crash's own downshift.
  - **Crash:** an impact burst, a car tumbling through 4 poses and a shaking CRASH!.
  - **Checkpoint:** a waving chequered flag and the time bonus.
  - **Drift:** the banked points rise out of a ring of sparkles.
- **Nitro pick-up:** a Qwen-Image 16-bit nitrous tank sprite (a blue bottle with a big red N) replaces the cyan 3D canister. It is a 2.6 m camera-facing billboard bobbing on stepped frames, and it is untinted at night so it stays readable.
- **Status:** Accepted

### D-116 — Turbo Run: perfect shift, SHIFT warning, rev flames, engine and sound pass, California plate
- **Date:** 2026-11-22
- **Decisions (director):**
  - **Perfect shift:** a green band on the tachometer (TABLE dial and DMD bar) covers rpm 0.78–0.87, just below the red. Upshifting inside it gives +3 m/s, 0.8 s of extra pull (+0.6 × ACCEL) and 2,000 points, with PERFECT SHIFT! on the TABLE, a DMD animation, a sting and a backglass flash.
  - **SHIFT warning:** after 3 s at the redline in L, a big blinking SHIFT appears mid-screen in the timer's font (PinPixel 144, red).
  - **Exhaust flames:** the upshift flame is shorter (0.16 s, a third of the length) and yellow. Nitro still burns blue. Revving on the grid spits short yellow flames with a backfire while held high, and once as the revs drop.
  - **Engine:** three layers mixed by rpm and speed, 16/32-bit rather than realistic. A firing-pulse body with uneven cylinders and a sub tone; a harmonic whine that rises with the revs; filtered wind noise with speed. Revving on the grid is louder, and the rev limiter bounces.
  - **Sound effects:** the chiptune beeps are replaced with racing-style ones. Soft start-light tones; GO over a brass stab; a brass fanfare with a timpani boom for checkpoints; a falling brass phrase for time up; a Doppler pass for near misses; a mechanical clunk for gear changes; a thud and clank for bumps; boom, metal crunch and breaking glass for crashes.
  - **Number plate:** California style, drawn once into a 192 × 96 viewport texture. A cream plate, red CALIFORNIA, orange stripes and sun, bold navy TRN and an orange THE GOLDEN STATE, all as translation keys. It is oversized (0.6 × 0.3 m) so TRN reads at pixel scale.
  - **Finale:** the distance uses the score's styled font, tinted cyan.
- **Status:** Accepted

### D-117 — Turbo Run: wider perfect-shift band, exhaust blast, shorter steering delay
- **Date:** 2026-11-22
- **Decisions (director):**
  - **Perfect-shift band:** twice as wide, rpm 0.69–0.87 (was 0.78–0.87).
  - **No centre message:** PERFECT SHIFT! no longer appears in the middle of the TABLE. The DMD animation, sting, backglass flash and the tachometer band stay.
  - **Exhaust blast:** the boost is made visible with a long orange flame for its whole 0.8 s push, plus a backfire, a small camera shake and +5° of FOV.
  - **Steering delay:** halved, from 0.15 s to 0.075 s (D-114).
- **Status:** Accepted

### D-118 — Turbo Run: perfect start; debug cheat to freeze the clock
- **Date:** 2026-11-22
- **Perfect start (director):** if the revs are inside the perfect-shift band (rpm 0.69–0.87, D-117) at the moment of GO, the car launches at 12 m/s with 1.5 s of extra pull and 2,000 points. A PERFECT START! DMD animation, the sting, a backfire, the orange exhaust blast and a backglass flash go with it. Over-revving into the red, or not revving, gives a normal start.
- **Debug cheat (director):** in debug builds, F (DebugTools' game-specific `debug_action`, D-057) toggles `sim.freeze_time`, which stops the race clock. It persists across races in the session and shows DEBUG: TIME FROZEN under the timer. Exported release builds ignore DebugTools, so cabinets are unaffected.
- **Status:** Accepted

### D-119 — Turbo Run: speed-scaled steering, no small SHIFT label, crash portraits
- **Date:** 2026-11-22
- **Decisions (director):**
  - **Steering:** sideways movement scales with speed. Authority is clamp(v / 40, 0.06, 1) × STEER (it was clamp(v / 25, 0.3, 1)), so a slow car barely moves across the road and full authority comes from 144 km/h.
  - **SHIFT label:** the small blinking SHIFT above the gear lever is removed. The big SHIFT nag after 3 s at the redline (D-116) stays.
  - **Crash animation:** after a short impact burst, the DMD shows original pixel portraits. A blond passenger in a pink top yells at the driver: angry brows, a mouth snapping open and shut, a shaking head, an anger mark and shout lines. The driver, in a red jacket and black sunglasses, sits there with a sweat drop sliding down. CRASH! blinks on the left. The animation runs 2.0 s.
- **Status:** Accepted

### D-120 — Turbo Run: gear-dependent handling; car lamps light their own texture
- **Date:** 2026-11-22
- **Handling (director):** in H the car slides wider in bends (centrifugal push × 1.3). In L it grips (push × 0.85, steering authority × 1.3), so you downshift to hold the inside line.
- **Car lamps (director: the red circles were misplaced; light up the car's texture instead):** `car.gdshader` adds emission to the model's own tail-light and headlight texels. They are picked by model-space boxes (rear |x| 0.2–0.7, y 0.7–0.9; front |x| 0.45–0.82, y 0.55–0.8) and scaled by texel brightness. Instance uniforms: `lamps` (night level) and `brake`. The hero car's brake lights come on when braking, auto-braking or coasting out after TIME UP. Traffic cars get `lamps` at night. The billboard glow dots are dropped for cars; trucks, a different model, keep them.
- **Status:** Accepted

### D-121 — Turbo Run: second truck model, S skip-to-night cheat, nitro/drift/perfect sounds
- **Date:** 2026-11-22
- **Second truck (director):** `truck2.glb`, a US-style tractor with a striped trailer, mixes with the first truck. The full 35.8k-tri mesh is kept and scaled to 10 m (2.89 m wide, 3.18 m tall), so the sim's truck size still fits. The model is fixed per vehicle (odd traffic ids get truck2), with a pool of 4 per model.
- **Debug S (director):** DebugTools' new S key (debug builds only) emits `skip_stage`. Turbo Run jumps to stage 5: the checkpoint count is set, the next checkpoint is moved one stage ahead, and the clock gets at least 60 s, so night falls.
- **Sounds (director: nitro and drift still beeped):**
  - **Nitro:** an ignition "fwoomp" (noise burst falling through a low-pass, a growling roar and a sub boom).
  - **Drift points:** a short brass stab over a tyre-release swoosh.
  - **Perfect shift/start:** a rising brass stab with a turbo whoosh.
  - None of them has a tonal chiptune lead any more.
- **Status:** Accepted

### D-122 — Turbo Run: car select showroom with easy / normal / hard cars
- **Date:** 2026-11-22
- **Decision (director):** when the game starts, three cars (red, yellow, blue) rotate in a showcase and the player chooses one. Top speed and cornering make them easy, normal and hard, following the director's order. Their stats show under the cars and on the DMD.
- **Cars** (`Sim.CARS`): `top` is the H-gear top speed (L tops out at 62.5 % of it, nitro adds 20 m/s). `grip` multiplies steering authority and divides the bend push.
  - **Red EASY:** 72 m/s (259 km/h), grip 1.25.
  - **Yellow NORMAL:** 80 m/s (288 km/h), grip 1.0. This is the default and keeps the earlier tuning.
  - **Blue HARD:** 88 m/s (317 km/h), grip 0.8.
  - All three are the same model, recoloured with the car shader's hue.
- **Showroom** (`games/racer/showroom.gd`): a new select phase between attract and the race. The cars are stacked down the portrait TABLE on turntables, through an orthographic camera looking down from the front, rendered at the pixel resolution with the palette/dither pass (keep-alpha mode over the sunset sky backdrop). They spin in 32 stepped angles. The chosen car spins faster, bobs, and has a glowing yellow ring; the others are dimmed.
  - **Stats:** under each car on a dark panel: difficulty name in green/yellow/red, TOP SPEED in km/h, and CORNERING as 1–5 pips from grip.
  - **Controls:** flippers move the selection, Launch/Start confirms, and 15 s auto-confirms. A hint with the countdown sits at the bottom.
  - **DMD:** the car in its colour, its name, TOP km/h and GRIP pips, with arrows to the other choices.
- **In the race:** the hero car takes the chosen colour.
- **Dev flag:** `--rc-car=N` picks the car directly (e.g. with `--rc-skip-intro`).
- **Status:** Accepted (tuning pending playtest)

### D-123 — Turbo Run showroom: only the chosen car turns, no bounce
- **Date:** 2026-11-22
- **Decision (director):** the selected car no longer bounces, and only the selected car rotates (1.2 rad/s, stepped through 32 angles). The other two hold their pose. This amends D-122.
- **Status:** Accepted

### D-124 — Turbo Run: no more "sliding on ice": sideways speed eases in, the nose follows travel
- **Date:** 2026-11-22
- **Problem (director):** at lower speeds and on straights the car felt like it was sliding on ice.
- **Cause:** sideways movement had no inertia: full sideways speed the instant a flipper was pressed. Meanwhile the nose only turned a fixed, delayed amount, so the car often crab-walked across the road pointing straight ahead. This was worst at low speed, where the sideways speed is large next to the forward speed.
- **Fix:**
  - **Sideways speed:** the sim keeps `lat_v`, which eases towards the steering/bend target at 30 m/s² (×1.6 while drifting; set directly during crashes).
  - **Nose angle:** the view points the nose along the actual direction of travel, atan(lat_v / v), clamped to ±0.45 rad; drifts keep their own angle. The car always faces where it goes.
  - **Taps:** short taps build so little sideways speed that the nose stays within one sprite step. The steering-delay workaround (D-114, D-117) and `STEER_YAW` are removed.
- **Status:** Accepted

### D-125 — Turbo Run: car crash animation on the DMD; 3 s of immunity after a crash
- **Date:** 2026-11-22
- **Crash animation (director: remove the blond-passenger animation, show the car crashing):** the side-view car races in with speed lines, hits a rock with a burst, cartwheels through the air on a ballistic arc in 4 stepped poses shedding debris, lands on its roof and smokes, while CRASH! shakes and blinks (1.9 s). The portraits from D-119 are removed.
- **Immunity (director):** when the car starts moving again after a crash, it is immune to traffic for 3 s (`CRASH_GRACE`), so an oncoming car can't hit it straight away. Roadside objects still count. The hero car blinks while immune.
- **Status:** Accepted

### D-126 — Turbo Run: 5 s of immunity after a crash
- **Date:** 2026-11-22
- **Decision (director):** the traffic immunity after a crash lasts 5 s (was 3 s, D-125).
- **Status:** Accepted

### D-127 — Turbo Run: tunnels; smaller, higher number plate
- **Date:** 2026-11-22
- **Tunnels (director):** cars turn their lights on inside, even in day stages; car noises get reverb; the walls are on the limits of the road.
  - **Track:** gentle sections (|curvature| < 1/260) after 900 m become tunnels 220–520 m long, with a 35 % chance and at least 1.2 km between them. They stay clear of checkpoint gates (60 m either side), and no roadside objects are placed inside (`Track.tunnels`, `in_tunnel()`).
  - **Walls:** they stand on the road's edges (`TUNNEL_HALF` = 7.8 m). Inside, the car is held between them and scrapes along them (−9 m/s² and a scrape event); driving in off the road hits the portal and rolls the car.
  - **Look** (`games/racer/tunnel.gd`): pre-lit concrete walls and roof with panel seams, a yellow guide stripe and grime, following the road's curve and hills. Sodium ceiling lamps every 12 m cast orange pools of light on the road (flat additive polygons). A concrete face surrounds each portal.
  - **Inside:** the scene's light dims by 85 %. All car lights come on (hero car beam and lamp texels; traffic lamps when that car is inside), via `_lamps` = max(night, tunnel). Lamp-post pools follow the same level.
  - **Reverb:** an `AudioEffectReverb` on the SFX bus fades to 45 % wet inside, so engine, tyres and effects echo off the walls. It is removed from the bus when the game ends.
- **Number plate (director):** 15 % smaller (0.51 × 0.255 m) and raised 6 cm, so it no longer touches the bumper's bottom edge.
- **Status:** Accepted

### D-128 — Turbo Run: easier perfect start; no sideways snap at GO
- **Date:** 2026-11-22
- **Perfect start (director: a bit easier):** the start has its own wider window, rpm 0.58–0.93 (the shift window stays 0.69–0.87), and the grid revs move slower (up 1.5/s, down 1.0/s; was 2.2/1.4), so the needle is easier to hold in the band. During the countdown, the tachometer and the DMD bar show the start window.
- **Snap at GO (director: holding a flipper as the car pulls away shifted its angle harshly):** at standstill the sideways speed was large compared with the forward speed, so the nose jumped to the clamp at once. Now steering authority starts at 0 when stopped (the 0.06 floor is gone), the travel angle fades in with speed up to 15 m/s, and the nose angle eases at 1.8 rad/s.
- **Status:** Accepted

### D-129 — Turbo Run: "Dreamstate" at nightfall; music credits on the attract DMD
- **Date:** 2026-11-22
- **Music (director):** at stage 5, as the lights go down, the music crossfades (6 s) from Maximum Overdrive to "Dreamstate" by Bogart VGM (`bogart_dreamstate.ogg`, converted from the director's MP3, 3:48, looped). Maximum Overdrive now covers stages 1–4, and Dreamstate stages 5–9. The CodeManu action songs start at stage 10 (action_3 first) and change every 4 stages. This amends D-111.
- **License:** the director named the author but not the license. It is assumed CC BY 3.0 like the same author's Maximum Overdrive and flagged in CREDITS.md to confirm.
- **Attribution (director):** the attract DMD cycle now has 6 pages of 3 s: logo, hint, "MUSIC BY / BOGART VGM", high score, "BOGART VGM / FACEBOOK.COM/BOGARTVGM" (marquee), "MUSIC BY / CODEMANU". CREDITS.md links Bogart VGM to https://www.facebook.com/BogartVGM/.
- **Status:** Accepted (license to confirm)

### D-130 — Bogart VGM music is CC BY 3.0
- **Date:** 2026-11-22
- **Decision (director):** all Bogart VGM songs are CC BY 3.0. Dreamstate's license is confirmed, which resolves D-129's open item. Future Bogart VGM tracks the director supplies are cleared as CC BY 3.0 and need attribution, linked to https://www.facebook.com/BogartVGM/.
- **Status:** Accepted

### D-131 — Turbo Run: a flipper held to rev doesn't steer at GO
- **Date:** 2026-11-22
- **Problem (director):** the car still turned hard when the flippers were pressed to hit the perfect rev start.
- **Cause:** the flipper held for revving was still down at GO, so it became a full steering input just as the perfect launch put the car at speed.
- **Fix:** any flipper held at the moment of GO is ignored for steering (and shifting) until it is released. Pressing it again steers normally. A test holds a flipper straight through GO and checks the car stays in its lane.
- **Status:** Accepted

### D-132 — Turbo Run: a tunnel always comes before stage 3
- **Date:** 2026-11-22
- **Decision (director):** add a tunnel before stage 3.
- **Implementation:** if no tunnel has been generated by the middle of stage 2 (1.25 × the checkpoint spacing), the track lays a gentle straight section with a tunnel there. It ends well before the stage-3 checkpoint and respects the usual 60 m clearance from gates. Random tunnels continue after that (D-127). Tests check four seeds, including the game's seed 7.
- **Status:** Accepted

### D-133 — Turbo Run: half as many tunnel lights
- **Date:** 2026-11-22
- **Decision (director):** 50 % fewer tunnel lights. The ceiling lamps and their pools on the road are now every 24 m (was 12 m, D-127).
- **Status:** Accepted

### D-134 — Turbo Run: Doppler engine noise from passing traffic
- **Date:** 2026-11-22
- **Decision (director):** add Doppler-effect engine noises when passing nearby cars.
- **Implementation:** two looping "buzz" engine voices (a saw at 110 Hz plus harmonics and a sub, with a little noise) follow the two nearest vehicles within 45 m.
  - **Pitch:** classic Doppler on the closing speed, f × c / (c − v_closing), with an exaggerated c = 110 m/s so the drop is obvious. It rises as a car approaches, drops as you pass it, and drops hard for oncoming traffic.
  - **Base pitch:** trucks sit lower (0.55 against 0.85 for cars).
  - **Volume:** −6 dB close, falling to −36 dB at 45 m.
  - Both are on the SFX bus, so they echo in tunnels (D-127).
- **Not done:** left/right panning, which would need a 3D or per-voice bus setup.
- **Status:** Accepted

### D-135 — Turbo Run: speed cameras, radar detector, police chases and fines
- **Date:** 2026-11-22
- **Decision (director):** speed traps beside the road (after stage 3), a radar detector, and a police car with sirens and flashers that tries to T-bone the hero car when it is caught speeding. A bust (slowing down or crashing) stops the police beside the player, plays a FINE animation on the DMD and deducts points, on top of the time lost.
- **Speed cameras:** a Qwen-Image pixel sprite on a 4.2 m pole on the right verge, on straights and never in tunnels. They start after stage 3 (`TRAPS_FROM_STAGE`) and come every 1.2–2 km. They are solid (r 0.4).
- **Radar detector:** `sim.radar` (0–1) rises over the last 450 m to the next camera. The view beeps (a short double chirp) with gaps shrinking from 1.1 s to 0.09 s, and a red LED lights with each beep. The LED is in a little RADAR box above the gear lever and as a dot on the DMD dashboard.
- **Caught:** passing a camera faster than 1.5 × the car's L-gear limit (270 km/h on the normal car) spawns a police car 140 m behind, if none is active.
- **Chase:** the police car closes at up to +14 m/s (capped near your nitro speed), lines up 2.6 m beside you, then swerves in. Contact is a crash (the T-bone), respecting the post-crash immunity.
- **Bust:** crashing, or dropping below 22 m/s (79 km/h), with the police within 40 m. The player is held for 3.5 s (plus any crash time) and the police pulls up beside you (backing up if it overshot). The fine is 25,000, capped at the score. Then it drives off.
- **Escape:** after 22 s of chase, or 260 m behind, it gives up. ESCAPED! and +10,000 (a small bonus I added).
- **View:** the director's police car with a light bar of alternating red and blue additive glows. A looping two-tone siren with Doppler pitch and distance volume. The nose turns towards the player when swerving in. POLICE!, BUSTED! and ESCAPED! messages.
- **DMD FINE animation:** the police car rolls up behind ours with its bar flashing, BUSTED! appears, then a ticket slides up showing FINE −amount.
- **Note:** the police model has a crest badge and "911" lettering that echo a real car brand. It is used as supplied; the director may want those details changed.
- **Status:** Accepted (tuning pending playtest)

### D-136 — Turbo Run: hatchback in the traffic mix
- **Date:** 2026-11-22
- **Decision (director):** the director's `hatchback.glb` joins the car traffic. It is processed like the other models: full 56.5k-tri mesh, 4.0 m long, 256 px texture. Two in five traffic cars use it, fixed per vehicle, recoloured with the same per-car hue and lit at night and in tunnels. The pool is 8.
- **Status:** Accepted

### D-137 — Turbo Run: police stays with the player; launch lock; radar light bar; police screen wash; bigger speed cameras
- **Date:** 2026-11-22
- **Bug (director): sharp turn after a perfect rev.** Holding a flipper through GO was already ignored (D-131), but re-pressing one right after GO, while chasing the revs, still threw the car sideways at launch speed. Now no flipper steers for the first 1.0 s after GO (`LAUNCH_LOCK`).
- **Bug (director): the police drove past the player.** It chased a target speed and carried its momentum past. It now keeps position relative to the player (`_police_follow`: the player's speed plus a capped correction towards a target gap).
  - **Chasing:** it runs down the player's line, then holds alongside about 1 m behind and 2.8 m to one side.
  - **Ram:** after 1.2 s it swerves in to slam the player. If it misses, it lines up again, switching sides if the player is near that edge.
  - **Bust:** it brakes hard (90 m/s²), backs up if it overshot, and parks right beside the stopped player.
  - Tests check that it never gets more than 4 m ahead, and that it parks within 3 m after ramming at full speed.
- **Radar detector (director):** moved to the top of the screen under the clock, styled as a police light bar (`radar_bar.gd`): 5 blue balls, a black centre block, 5 red balls. They light from the centre outwards as the camera gets closer, and flash brighter with each beep. The RADAR box by the gear lever is gone.
- **Police lights on screen (director):** while the police is within about 125 m, red and blue glows wash in from the left and right screen edges in time with its light bar, up to 45 % within 25 m (additive, under the HUD).
- **Speed cameras visible (director):** they were drawn, but at 4.2 m by 1 m they vanished next to the 11 m palms. They are now 8 m tall, oversized like the other sprites, and 1.6 m from the kerb.
- **Status:** Accepted

### D-138 — Debug O: spawn a police car
- **Date:** 2026-11-22
- **Decision (director):** a debug cheat to spawn the police. The director first asked for P, which is already the global pause key (D-057), then chose another letter. DebugTools' O ("officer") emits `spawn_police` (debug builds only). Turbo Run starts a chase straight away, with the police 140 m behind and POLICE! shown, if a race is running and no police car is active.
- **Status:** Accepted

### D-139 — Turbo Run: police arrives, swings across and parks on a bust; full-width radar bar
- **Date:** 2026-11-22
- **Bug (director):** on a bust the police only appeared at the very end and vanished as soon as it stopped.
  - **Arriving late:** while busted it approached at the player's speed plus at most 12 m/s, so with the player stopped it took most of the 3.5 s hold to arrive.
  - **Vanishing:** the "leave" step stopped a police car that was even slightly behind the player and deleted it immediately.
- **Fix:**
  - **Arrival:** the bust approach closes at up to 30 m/s.
  - **Park:** the player is held until the police has stood parked beside them for `PARK_HOLD` (1.5 s), on top of the 3.5 s bust time.
  - **Swing:** as it stops, the view swings it 90° across in 4 stepped frames, and it straightens again as it leaves.
  - **Leave:** it drives off forwards, overtaking up the road, and is only removed beyond 350 m.
  - **Test:** it stays parked for at least 1.5 s, then drives off ahead.
- **Radar bar (director):** no background housing. It spans the full width at the very top of the TABLE: the black block in the middle, 5 balls spread evenly out to each screen edge, radius 24. The score/time/stage row moves down to y = 62 to sit below it.
- **Status:** Accepted

### D-140 — Turbo Run: new police car model (not based on a real car)
- **Date:** 2026-11-22
- **Decision (director):** `police2.glb` replaces the first police model. It mixes several cars, so it doesn't resemble any specific real car (resolving the D-135 note).
- **Processing:** full 32.9k-tri mesh, 4.7 m long, the same orientation and light-bar position. It uses a 512 px texture, because at 256 px the POLICE lettering broke up.
- **Removed:** the old model, its texture and its source are removed from the repo, so they don't ship.
- **Note:** the new texture still carries "911" door lettering. It is used as supplied.
- **Status:** Accepted

### D-141 — "911" on the police car is the emergency number
- **Date:** 2026-11-22
- **Clarification (director):** the "911" lettering on the police car is the US emergency phone number, a normal police livery detail, not a car model badge. It stays. This closes the notes in D-135 and D-140.
- **Status:** Accepted

### D-142 — Turbo Run: police aims at you, gets hit in three goes, can be outrun with nitro; no CHECKPOINT notice; showroom start angle
- **Date:** 2026-11-22
- **Decisions (director):**
  - **Aim:** while chasing, the police car's nose points at the hero car (atan of the sideways gap over the distance ahead, clamped to ±0.9 rad, still snapped to the sprite angles).
  - **Speed:** its top speed is 1.06 × the player car's own top. Normal driving can't shake it, but nitro (+20 m/s) outruns it.
  - **Hits:** a police hit no longer stops the player at once. Each hit keeps 78 % of the speed and shoves the player 9 m/s sideways, away from the police car. The police bounces the other way and drops below the player's speed, and there's a 0.8 s cooldown between hits. The third hit spins the player out, which leads to a bust. Each hit shakes the camera and flickers the backglass.
  - **Police collisions:** traffic slows the police to 55 % and shoves it aside; tunnel walls hold it in and slow it.
  - **Checkpoints:** CHECKPOINT no longer shows mid-TABLE; the gate, DMD animation and sound remain. JUST MADE IT! still shows when a checkpoint saves the race.
  - **Showroom:** all three cars start at the same rotation angle.
- **Status:** Accepted

### D-143 — Turbo Run: turning wheels, dawn at stage 10, pixel radar balls, steep hills
- **Date:** 2026-11-22
- **Decisions (director):**
  - **Wheels:** the car's wheels are part of its single mesh and can't rotate, so `car.gdshader` fakes it on the hero car (`spin` instance uniform). Around each axle (model z = ±1.2 m, 0.33 m up, radius 0.32 m, outer faces only, non-red texels), the rims get 5 spoke streaks driven by `wheel_phase` (road speed ÷ wheel radius, stepped). They blend into a smooth grey disc as speed rises (`wheel_blur`, from 6 to 26 m/s). From the chase camera this shows mostly in turns and drifts.
  - **Dawn:** night covers stages 5–9; from stage 10 the scene fades back to the dawn/sunset look (`Night.DAWN_STAGE`). The CodeManu songs also start at stage 10 (D-129).
  - **Radar balls:** a 16-bit look. They are drawn in chunky 4 px pixels with a dark outline, three shade bands and a highlight; lit balls brighten on each beep.
  - **Steep hills:** 17 % of sections (after the start) are short steep climbs or drops, at a 14–22 % average grade (about 30 % at the steepest point). Normal hills stay at ±10 %. Tunnels aren't laid on sections steeper than 6 % (tested).
- **Status:** Accepted

### D-144 — Turbo Run: hatchbacks light their own lamps
- **Date:** 2026-11-22
- **Bug (director):** hatchbacks didn't light up in the dark. The car shader's lamp boxes were measured on the red car, and the hatchback's lamps sit elsewhere.
- **Fix:** lamp boxes are now per model (`LAMP_BOXES`, applied to each model's shared material). The hatchback uses a tail box with `tail_red_only`: its body is blue, so only the red lens texels glow. Its headlight box is set from its own lights. The red car keeps the shader defaults.
- **Status:** Accepted

### D-145 — Turbo Run: an escaped police car gives up, lights off
- **Date:** 2026-11-22
- **Bug (director):** after ESCAPED! the police car passed the player with its lights still on.
- **Cause:** escaping reused the post-bust "leave" step, which speeds up and overtakes, and the view always flashed the light bar.
- **Fix:** escaping now puts the police in a new "giveup" state: it eases to half the player's speed and drops behind, and is removed 300 m back. `sim.police_lights()` is true only while chasing or busting, and it drives the light bar, the siren and the screen wash. After a bust it still drives off ahead, but dark. A test checks that it never gets ahead of the player after giving up.
- **Status:** Accepted

### D-146 — Turbo Run: drift points under the score
- **Date:** 2026-11-22
- **Decision (director):** the drift points readout moves from mid-TABLE to under the score, top left, centred in the score column at 36 px. It still fades by alpha, so its slot is fixed and nothing moves (D-096).
- **Status:** Accepted

### D-147 — Turbo Run: mph on screen with realistic numbers; light-bar sides; police lights off once fined; bust swing towards you
- **Date:** 2026-11-22
- **Speeds shown (director):** the numbers were unrealistic, and with California plates they should be mph. Only the displayed numbers change; the game's real speeds stay as they were (the director confirmed this).
  - **Scale:** `Sim.MPH` = 2.237 × (270 / 3.6) / 88 converts game m/s to displayed mph, so the fastest car's flat-out top (88 m/s) reads 168 mph / 270 km/h. The three cars read 137 / 152 / 168 mph; nitro on the fastest car reads about 206.
  - **Where:** the speedometer (0–220 mph, labels every 40), its digital readout, the DMD dashboard, the car-select stats and the finale distance (miles). The strings say MPH and MI.
- **Light bar (director: screen colours were on the opposite sides from the car's):** a render from behind shows the model's painted bar is blue on the left and red on the right. The flashing glows were the wrong way round. They now sit over the paint, and the screen wash is blue on the left and red on the right to match.
- **Police lights after a fine (director):** `police_lights()` is true only while chasing. Once you're fined, the light bar, the siren and the screen wash go off.
- **Bust swing (director: the police still turned away):** the 90° swing on a bust used the wrong side. It now turns towards the hero car, with the same sign as the chase aim.
- **Status:** Accepted

### D-148 — Windowed layout: TABLE centred, backglass and DMD on the left
- **Date:** 2026-11-22
- **Decision (director):** when the game opens in the windowed (dev) layout, the TABLE window sits centred on the monitor, and the BACKGLASS (with the DMD below it, or inside it on 2-screen settings) stacks to its left, sized to fit the space there. Cabinet layouts are unchanged.
- **Status:** Accepted

### D-149 — Turbo Run dashboard: plain gear lever, equal dials
- **Date:** 2026-11-22
- **Decision (director):** the gear lever loses its background plate and the GEAR label. Only the outlined slot, the H/L marks and the knob remain. The tachometer and speedometer are now the same size (radius 150, `DIAL_R`).
- **Status:** Accepted

### D-150 — Turbo Run: "THE COPS!"; radar balls glow like lamps
- **Date:** 2026-11-22
- **Decisions (director):**
  - **Message:** the police chase message reads THE COPS! instead of POLICE!.
  - **Radar lamps:** lit radar balls look like real lights. A dithered pixel glow halo spills around each lit ball (wider and stronger on each beep), and the ball burns from a white core through a light tint to the full colour, with a hot rim instead of the dark outline. Unlit balls stay dark glass. Still chunky 4 px pixels.
- **Status:** Accepted

### D-151 — Turbo Run: animated shifter beside the SHIFT warning
- **Date:** 2026-11-22
- **Decision (director):** the big SHIFT warning (D-116) shows an animation of the shifter next to it. A second gear-lever widget sits to the right of the word, in the same centred row, which is a fixed layout (the word blinks by alpha, D-096). While the warning is up, the lever loops: in L for 0.5 s, the knob steps up to H, holds, then snaps back.
- **Status:** Accepted

### D-152 — Turbo Run: side-swipes bump instead of crashing
- **Date:** 2026-11-22
- **Decision (director):** hitting other cars from the side shouldn't crash. Both cars slow a little and bump apart.
- **Side contact:** the cars already overlapped along the road on the previous frame, so the contact came from moving sideways. Approaching nose-to-tail or head-on is still judged as before: a crash for head-ons, rear-ending at speed or a truck rolling you; otherwise a bump.
- **Side-swipe:** the player keeps 93 % of their speed and is shoved 7 m/s away. The traffic vehicle gets a sideways `shove` offset (1.6 m for a car, 0.8 m for a truck) that eases back into its lane at 2 m/s. There's a 0.4 s cooldown per vehicle. It counts as a bump (sound), not a crash.
- **Tests:** the crash tests now approach from outside contact, as in play.
- **Status:** Accepted

### D-153 — Turbo Run: tunnel lamps light the cars passing under them
- **Date:** 2026-11-22
- **Problem (director):** the tunnel lights didn't seem to affect the car going under them. The lamps and their pools are flat painted polygons and light nothing.
- **Fix:** `car.gdshader` gets an `overhead` instance uniform that adds sodium-orange emission over the car's own colours, strongest on the roof and upper body. The view sets it per car (hero, traffic) from its distance to the nearest ceiling lamp (`Tunnel.LIGHT_EVERY` grid): 1 directly underneath, fading over 6 m, 0 outside tunnels. Cars visibly brighten as they pass under each lamp.
- **Status:** Accepted

### D-154 — Turbo Run: REV UP! with a live tacho on the DMD during the countdown
- **Date:** 2026-11-22
- **Decision (director):** the countdown's GET READY DMD message becomes REV UP! with a tacho animation. The custom frame shows REV UP! blinking and the count on the left. On the right is a pixel half-dial whose arc marks the perfect-start window in green and the over-rev zone in red. Its needle follows the player's live revs (green while in the window) and wobbles at idle. The `RC_GET_READY` string is removed.
- **Status:** Accepted

### D-155 — Turbo Run: LOST THEM!; SHIFT hint only shows the upshift
- **Date:** 2026-11-22
- **Decisions (director):**
  - **Message:** the police escape message reads LOST THEM! instead of ESCAPED!.
  - **SHIFT hint:** the shifter next to SHIFT (D-151) looked like it was asking for a downshift when the knob slid back. It now only shows L → H: at the end of each loop the knob jumps straight back to L with no travel (`GearLever.snap_low`).
- **Status:** Accepted

### D-156 — Turbo Run: speed cameras trigger over 100 mph
- **Date:** 2026-11-22
- **Decision (director):** any speed over 100 mph (as shown, D-147) at a speed camera calls the police, for every car. This replaces the "1.5 × the L-gear limit" rule from D-135. In game terms it is 52.5 m/s: just above the normal car's L-gear limit, so in H you need to slow down for cameras. Tests check 99 mph passes and 101 mph is caught.
- **Status:** Accepted

### D-157 — Turbo Run: bust only when the police is right on you
- **Date:** 2026-11-22
- **Decision (director):** BUSTED shouldn't happen until the police car is closer. The bust range (`BUST_NEAR`) is now 12 m, down from 40 m. Crashing or dropping below 22 m/s only busts you with the police on your bumper or alongside. Tests: 20 m back is no bust, 8 m is.
- **Status:** Accepted

### D-158 — Turbo Run: rising SHIFT warning; THE COPS! flashes red and blue
- **Date:** 2026-11-22
- **Decisions (director):**
  - **SHIFT:** the word rises 36 px in 4 stepped frames and loops twice a second. It moves inside its own fixed slot, sized from the label once laid out, so the shifter beside it stays put (D-096).
  - **THE COPS!:** the centre message flashes alternately red and blue, about 4 times a second, like the light bar. It is a tint over the styled title font.
- **Status:** Accepted

### D-159 — Turbo Run: NITRO notice above the speedometer
- **Date:** 2026-11-22
- **Decision (director):** the nitro pick-up notice moves from mid-TABLE to just above the speedometer and gets smaller: the styled title font at scale 1 (the centre message used scale 4). It flickers for 0.8 s on each pick-up, by alpha in a fixed spot (D-096).
- **Status:** Accepted

### D-160 — Turbo Run: SHIFT warning only the first time after the start or a crash
- **Date:** 2026-11-22
- **Decision (director):** the big SHIFT warning (with its shifter animation) shows only the first time the player sits at the redline in L after the race starts or after a crash. Once it has shown and the player shifts or the revs drop, it stays off until the next crash re-arms it.
- **Status:** Accepted

### D-161 — Turbo Run: on a bust the police blocks the road in front
- **Date:** 2026-11-22
- **Decision (director):** after a bust the police car drives round the player and stops in front, blocking the way, instead of parking alongside. It passes on one side (3.4 m out), cuts in to the player's line `BLOCK_AHEAD` (6.5 m) ahead, stops, and swings 90° across the lane in stepped frames. The swing direction is fixed at the moment of the bust (`police.swing`), so it can't flicker. The 1.5 s parked hold (D-139) now counts at that blocking spot. A test checks it ends up 6.5 m ahead in the player's lane.
- **Status:** Accepted

### D-162 — Turbo Run: the cops' distance on the DMD during a chase
- **Date:** 2026-11-22
- **Decision (director):** while the police chase (lights on), the DMD dashboard gives way to a side-view chase animation.
  - **Scene:** our car (in the chosen colour) at the right; the police car behind it at a gap that maps the real distance (0–150 m) across the DMD, with its light bar flashing red/blue and speed lines; road dashes scroll with our speed.
  - **Readouts:** the distance in feet top left, blinking red under 30 m (98 ft), and our speed in mph top right. The radar LED still shows.
- **Status:** Accepted

### D-163 — Turbo Run: traffic pulls over for the police, indicating
- **Date:** 2026-11-22
- **Decision (director):** when the police is coming, other traffic moves to the sides with its blinkers on.
- **Who:** while the police chases with its lights on, any vehicle from 40 m behind it to 350 m ahead of it yields. That covers both directions.
- **How:** each vehicle eases to its own right-hand edge, so our-way traffic goes to the right kerb and oncoming traffic to theirs (the left side as we see it). It stops weaving and slows to 60 % of its cruise speed. When the police has passed or the chase ends, it pulls back into its lane and speeds up again.
- **Blinkers:** amber pixel glows at the vehicle's own right front and rear corners, set per model (`BLINKERS`), flash at about 1.4 Hz while yielding.
- **Test:** a car and an oncoming car both reach their edges, slow down and indicate.
- **Status:** Accepted

### D-164 — VR cabinet layout (prototype, branch `vr-cabinet`)
- **Date:** 2026-11-22
- **Decision (director):** port the games to VR as a 3D pinball machine with the screens in the right places, built in Godot. PC VR first, with a placeholder cabinet; standalone Quest can follow.
- **Design:** a new screen layout, `--layout=vr` (`core/vr_cabinet.gd`). The games are untouched and keep drawing into the Screens viewports.
  - **Screens:** the cabinet shows the TABLE on a 43" playfield screen (0.95 × 0.535 m) under the glass, tilted 6.5°. The head carries the BACKGLASS on a 32" screen and the DMD as a 3D dot-matrix panel below it (`dmd_dots_3d.gdshader`).
  - **Placeholder cabinet:** built from boxes in real-world metres: body, legs, chrome lockdown bar and rails, head, flipper and magna buttons on the sides, and a launch button on the front. It can be replaced by a director-made model.
  - **TABLE resolution:** full 1080 × 1920, since it is read up close.
- **OpenXR:** Godot's built-in OpenXR. `xr/openxr/enabled` stays false so normal runs never start a VR runtime. `scripts/run_vr.ps1` passes `--xr-mode on`. `xr/shaders/enabled` is true for stereo rendering.
  - **With a runtime:** an XROrigin3D puts the player 0.42 m in front of the cabinet, centred on the headset.
  - **Controllers** (default OpenXR action map) are fed in as InputEventActions, so the games see normal cabinet actions: triggers = flippers (with a haptic tick), grips = magna saves, right A = launch, left X = start, left Y = coin, right B = exit.
  - **Without a runtime:** the layout falls back to a fixed player's-eye desktop camera, used for previews and screenshots.
- **Not yet:** headset testing (none here), a real cabinet model, the operator-menu entry for the layout, nudging, standalone Quest export, and checking text legibility at arm's length.
- **Status:** Prototype

### D-165 — VR cabinet can be moved
- **Date:** 2026-11-22
- **Decision (director):** the VR prototype works; the cabinet position needs to be adjustable.
- **Controls (in VR):** the left stick slides the cabinet across the floor relative to where the player looks (0.6 m/s). On the right stick, up/down changes the height (±0.5 m) and left/right turns it (45°/s). Clicking the left stick puts it straight in front of the player, facing them.
- **Implementation:** the cabinet meshes live under their own node; the XR origin, floor and lights stay put.
- **Saving:** the placement is saved to the config (`display.vr_cabinet` = x, height, z, yaw) 0.6 s after it stops moving and restored next time. The desktop preview ignores it.
- **Status:** Accepted (prototype)

### D-166 — VR: the director's cabinet model with the screens on its pink areas; an arcade room
- **Date:** 2026-11-22
- **Decision (director):** use the director's `pinball_cabinet.glb`, whose three screen areas are painted pink, and add a basic room.
- **Pipeline (no hand placement):**
  1. `scripts/tools/prepare_vr_cabinet.py` (headless Blender) bakes the transforms, puts the feet on the floor and the front edge at z = 0, scales the texture to 2048 and writes it as a PNG. The glb's embedded JPEG doesn't import, as with the car.
  2. `scripts/tools/measure_vr_cabinet.gd` (headless Godot) measures the screens in Godot's own space. It finds the pink triangles in the imported mesh and splits them: the playfield is tilted upward-facing pink in the lower part; the backglass and DMD are front-facing pink in the head, split into height bands, with the biggest band as the backglass and the second as the DMD. For each it takes the area-weighted plane, and then the tightest-fitting rectangle at the screen's own rotation within that plane. It writes `pinball_cabinet_screens.json` and a clean texture with the pink turned to black glass.
- **In game** (`core/vr_cabinet.gd`): the model and screens sit in a holder turned so the playfield points straight at the player and is centred. The live TABLE, BACKGLASS and DMD (dot-matrix shader) are laid on the measured rectangles. The box cabinet stays as a fallback when the model is missing.
- **Why it took several tries:** the first passes assumed each screen rectangle was square to the world axes. The model sits about 6° turned, so the boxes never fitted. Also, Blender's cached face normals were stale after transforming, and Godot winds triangles the other way. Measuring each rectangle's own rotation in Godot space settled it. The playfield came out at 0.578 × 0.997 m, exactly the TABLE's 9:16.
- **Room:** 5 × 5 × 2.9 m. Arcade carpet (generated pixel pattern), dark walls, pink and cyan neon strips near the ceiling with coloured fill lights, two ceiling light panels, and the two games' backglass art as wall posters. Glow is on. The cabinet stands in front of the back wall.
- **Future models:** a separate flat mesh per screen named `playfield`, `backglass` and `dmd`, with 0–1 UVs, and the cabinet square to the axes, would make placement exact with no measuring. Pink areas keep working.
- **Status:** Accepted (prototype)

### D-167 — VR: screens fitted to the visible openings, not cut
- **Date:** 2026-11-22
- **Problem (director):** the playfield and DMD rendered too big, and the UI was cut at the edges.
- **Cause:** the screens were laid on the pink area's average plane, but the pink surface rises about 1–2 cm at its edges. Those raised edges, now black glass, poked through the screen and hid the picture's border.
- **Fix** (`measure_vr_cabinet.gd`):
  - **Lift:** each screen is lifted just above the highest point of its pink area, capped at 25 mm, because the backglass band also contains some deeper faces.
  - **Opening:** the visible opening is measured from non-pink geometry standing up to 5 cm above the screen near each edge. Corners are ignored, so a rail along one side can't cut the ends.
  - **Aspect:** the game fits each picture into its opening at its own aspect ratio (TABLE 9:16, backglass 16:9, DMD 4:1), so nothing is cut and any difference shows as black.
- **Status:** Accepted

### D-168 — VR: the cabinet stays put, the player moves (supersedes D-165)
- **Date:** 2026-11-22
- **Decision (director):** the sticks move the player around the room, not the cabinet, which stands fixed in the middle of the room.
- **Room:** `ROOM_BACK` moves to −3.2, so the 5 × 5 m room is centred on the cabinet.
- **Controls:** the left stick walks relative to where the player looks (1.4 m/s, kept 0.3 m inside the walls). The right stick snap-turns 45° per push, about the player's head. Clicking the left stick returns the player to the front of the cabinet, facing it.
- **Config:** the saved cabinet placement (`display.vr_cabinet`) is removed.
- **Status:** Accepted (prototype)

### D-169 — VR: right stick sets the player's height
- **Date:** 2026-11-22
- **Decision (director):** the right stick changes the player's height, not their rotation. Up/down raises or lowers the play space at 0.4 m/s, from −0.8 to +0.6 m, for example to play seated. Snap turning is removed; players turn physically. Recentring (left stick click) keeps the chosen height. This amends D-168.
- **Status:** Accepted

### D-170 — Quest build (sideload APK)
- **Date:** 2026-11-22
- **Decision (director):** make a Quest APK to sideload.
- **Toolchain** (no editor; script `scripts/build_quest.ps1`):
  - **Export templates:** Godot 4.7.2 Android export templates, extracted from the official release package (only the Android files) into `%APPDATA%\Godot\export_templates\4.7.2.stable`.
  - **Android tools:** the existing Android SDK and JDK 17, already set in Godot's editor settings, and Godot's debug keystore.
  - **OpenXR plugin:** the official Godot OpenXR Vendors plugin 5.2.0 (GodotVR, MIT; needs Godot ≥ 4.6) in `addons/godotopenxrvendors`, Android and Windows binaries only, in Git LFS. Its Khronos and Meta OpenXR loaders are Apache-2.0. The Meta SDK parts are under Meta's SDK licence, which is fine for sideloading but needs a check before any store release.
  - **Build:** the plugin ships AARs, so the export uses the Gradle build. The `android/` build template is installed by the script and git-ignored.
- **Project:**
  - **OpenXR:** `xr/openxr/enabled.android=true`, so desktop runs never start OpenXR.
  - **Layout:** `Config.layout()` returns `vr` on Android, and the VR layout skips desktop window setup there.
  - **Textures:** ETC2/ASTC compression is enabled, which Android requires.
- **Export preset "Quest"** (`export_presets.cfg`): arm64 only, XR mode OpenXR, Meta plugin enabled, package `org.pingames.vr`, debug-signed, output `exports/PinGames-quest.apk`. Source assets, tests, scripts, docs and the Windows plugin binaries are excluded from the APK.
- **Install:** `adb install -r exports\PinGames-quest.apk` (developer mode on), or SideQuest.
- **Status:** Prototype

### D-171 — Exported builds load the imported translation
- **Date:** 2026-11-22
- **Bug (director):** on the Quest, texts showed as keys (RC_…), because no translations were loaded.
- **Cause:** `core/i18n.gd` parses the raw `strings.csv` at runtime, but an export only packs the imported version (`strings.en.translation`). Godot replaces imported sources with their imports even when an include filter names them.
- **Fix:** when no CSV is found, I18n loads the `.translation` files from `res://core/locale`. Desktop runs still read the CSV, including `user://locale` overrides. A test checks that the imported translation loads with the game texts.
- **Status:** Accepted

### D-172 — Quest: level files in the export; anti-aliased VR DMD; export audit
- **Date:** 2026-11-22
- **Bugs (director):**
  - **No bricks or side walls in Tilt Breaker:** its levels are plain `.txt` files read with FileAccess, and the "all resources" export skips non-resource files. The Quest preset now has `include_filter="*.txt"`. The side walls only flash as an energy shield on rebounds, so they came back with the levels.
  - **DMD grid flicker:** the VR DMD's dots are smaller than a headset pixel at that distance and aliased into a shimmering grid. `dmd_dots_3d.gdshader` now softens each dot's edge by its on-screen size (fwidth) and fades the dot pattern into its average brightness when dots get too small to resolve.
- **Audit:** every runtime file read was checked. Only the levels (`.txt`), the translations (D-171) and JSON (title fonts, cabinet screens; JSON is a resource and ships) read raw files.
- **Export test:** the exported Quest package (`--export-pack`) was run on the desktop with `--main-pack`, outside the project folder. Both games run with all content, texts and levels. Only the deliberately excluded Windows XR library is missing there.
- **Test:** the Quest preset must include `*.txt`.
- **Status:** Accepted

### D-173 — Browser version, served at web.phoenixfox.net/pingames/
- **Date:** 2026-11-22
- **Decision (director):** a web browser version of the flat-screen prototype, served under a subpath of the existing NAS web server.
- **Layout `web`** (`Screens._setup_web`): a browser has one canvas, so the TABLE fills the left at full height, the BACKGLASS and the dot-matrix DMD stack on the right (the DMD sits in an AspectRatioContainer so the dot shader stays on the panel), and the keyboard controls are listed under them (`WEB_CONTROLS`). `Config.layout()` picks it on the web feature. On the desktop, `--web-preview` shows it in a browser-sized window.
- **Renderer:** browsers use Godot's Compatibility (WebGL 2) renderer. Both games were checked on the desktop under `--rendering-method gl_compatibility` and render correctly.
- **Export preset "Web":** the non-threaded template, so no COOP/COEP headers are needed and any static server works. It includes `*.txt` (levels, D-172) and excludes sources, tests, scripts, docs, the XR addon and the VR cabinet model. Output is about 104 MB of game data plus a 40 MB engine file.
- **Hosting:** the HeroAR stack's NGINX (Portainer stack `heroar`, see that repo's docs/DEPLOYMENT.md) serves `K:\heroar\www` statically, with `.wasm` as application/wasm. The build goes in `K:\heroar\www\pingames\`, so it's at https://web.phoenixfox.net/pingames/ (LAN: http://192.168.1.150:8086/pingames/). The HeroAR client deploy copies with `robocopy /E` and never deletes, so the folder survives it. No HeroAR config change and no restart were needed. `scripts/deploy_web.ps1` builds and mirrors it.
- **Possible improvement:** NGINX doesn't gzip `.wasm` or `.pck` (its `gzip_types` leaves them out), so the first load is about 145 MB. That's fine on the LAN, but adding them to HeroAR's nginx.conf would cut it a lot. It's left untouched for now.
- **Status:** Accepted

### D-174 — Web build served pre-compressed
- **Date:** 2026-11-22
- **Decision (director):** add NGINX compression for the web build and restart the container, making whatever HeroAR changes are needed.
- **NGINX:** `location ^~ /pingames/` with `gzip_static on`, MIME types and `no-cache`, plus `application/wasm` in `gzip_types` (HeroAR DEC-0275, committed there).
- **Deploy:** `scripts/deploy_web.ps1` writes `.gz` copies of `index.wasm`, `index.pck` and `index.js` before mirroring.
- **Rollout:** the config was validated with `nginx -t` inside the running container through Portainer's API before `heroar-web` was restarted. The HeroHold site and `/healthz` were fine afterwards.
- **Result:** the engine downloads as 10 MB instead of 40 MB. The 104 MB game data hardly compresses, because its textures and music are already compressed formats.
- **Status:** Accepted

### D-175 — Browser build fixes: loading screen, sound, per-object shader values, web debug keys, URL options
- **Date:** 2026-11-22
- **Context:** the director tested the browser build (D-173) and reported four problems: it stuttered while assets loaded, the car textures were black, there was no sound, and every hero car was red while every hatchback was blue. They also asked for the debug keys in the browser.
- **Loading screen** (`shell/modes/game_mode.gd`): before a game's first start, everything in its folders (`games/<id>`, `assets/{models,sprites,textures,audio/music,audio/sfx}/<id>`) is loaded behind a progress bar on the TABLE, with LOADING on the DMD. The results stay cached for the session. The game then renders about 20 frames behind the bar, which compiles most of its shaders out of sight. Loading yields to draw only about every 100 ms, because a slow browser gets few frames. This applies to every layout, so cabinets get a short bar on the first start of each game too.
- **Per-object shader values:** in WebGL, Godot's Compatibility renderer didn't deliver `instance uniform` values; they read as their defaults. Every car got hue 0, and `bright` 0 made the cars black. Lamps, brake lights, wheel spin and the breakout bricks, explosions, ion beam and wormhole were affected too. The shaders now declare these through an `INST` macro, which is `instance` normally and empty when `CURRENT_RENDERER == RENDERER_COMPATIBILITY`. Scripts set them only through `core/util/inst_param.gd` `set_param()`: desktop and Quest keep instance parameters on one shared material, and under Compatibility each object gets its own copy of the material. Never call `set_instance_shader_parameter` directly.
- **Sound:** single-threaded web builds default to "Sample" playback, which can't play the racer's live engine sound or apply bus effects such as the tunnel reverb. Now `audio/general/default_playback_type.web = Stream` uses the normal mixer. This was checked in Chrome by measuring the page's audio output, which went from silent to music peaks of about 0.14–0.34.
- **Debug keys:** enabled on the `web` feature as well as in debug builds.
- **URL options:** on the web, the page's query string is added to the command-line options (`?game=racer&rc-skip-intro` gives `--game=racer --rc-skip-intro`), for direct links and test runs.
- **Deploy script:** it waits for the export files to stop growing and then stops Godot, which sometimes doesn't exit after a headless export.
- **Status:** Accepted

### D-176 — Touch controls in the browser build
- **Date:** 2026-11-22
- **Decision (director):** touch controls for the web version, with a button to hide and show them.
- **Buttons** (`core/touch_controls.gd`): on touch screens (or with `?touch` / `--touch`), a strip at the bottom has big LEFT and RIGHT flipper buttons at the outer edges, with EXIT, START and LAUNCH between them. They press the same CabinetInput actions as the keys, so every game works unchanged (D-007). The TABLE's left and right halves are flipper pads too. Each finger is tracked separately, so both flippers can be held at once (gear shift), and a finger sliding off a button releases it. Mouse clicks drive the strip too, but emulated mouse events from touch are ignored, so a tap never counts twice.
- **Taps:** CabinetInput polls actions once per frame, and the picker acts on release, so a quick tap could press and release unseen. A touch press now lasts at least two frames, and the strip processes before CabinetInput (`process_priority = -100`), so CabinetInput sees the delayed release in the frame it happens.
- **Hide/show:** a small HIDE / SHOW BUTTONS button sits at the end of the strip, and stays at the bottom right while the strip is hidden. The choice is saved as `display.touch_controls` (in the browser's storage on the web). A hidden strip ignores all input, including the TABLE pads.
- **Layout:** the web page now rebuilds when it switches between landscape and portrait. In landscape the layout is as in D-173, plus the strip. In portrait (phones), the DMD sits above the TABLE and the BACKGLASS is left out. `--web-portrait` previews portrait on the desktop.
- **Web quits:** the picker's quit confirm is off in the browser, because a page can't quit and would freeze.
- **HTTPS only:** Godot's web build requires a secure context, so the plain-HTTP LAN address (`http://192.168.1.150:8086/pingames/`) shows an error. Use https://web.phoenixfox.net/pingames/. This corrects D-173 and D-175, which listed the LAN address as working.
- **Dev:** `--press=click:X.Y` clicks the mouse at window pixel X,Y. `--vr-cam=x,y,z` places the VR desktop-preview camera (for screenshots).
- **Status:** Accepted

### D-177 — Touch buttons at the sides; browser build installable as an app
- **Date:** 2026-11-22
- **Decision (director):** put the touch buttons beside the game area instead of under it, split to both sides on vertical layouts. They also asked for the web version to be installable as an app (Edge didn't offer it).
- **Side columns** (supersedes D-176's bottom strip): `core/touch_controls.gd` builds two columns that the web layout places at the left and right edges, in landscape and portrait, so the screens keep their full height. Left column: EXIT above a big LEFT. Right column: START and LAUNCH above a big RIGHT. The flippers are low, under the thumbs. Column width is 17% of the window's short side (64–240 px). The HIDE / SHOW BUTTONS toggle floats in the top-right corner over a small space at the top of the right column. Everything else from D-176 stays: multi-touch, TABLE halves as flipper pads, the two-frame minimum press and the saved setting.
- **Install as an app:** the Web preset's PWA option is on. The export adds `index.manifest.json` (name PinGames, standalone, black background, icons 144/180/512), `index.service.worker.js` (offline cache of the build) and `index.offline.html`. Edge and Chrome offer "Install" only for a page with a manifest and an active service worker, both of which it now has (checked in Chrome: worker active for `/pingames/`, manifest parsed). The HeroAR NGINX block needed `.json` in its MIME list (HeroAR DEC-0276, applied with `nginx -t` + `nginx -s reload`).
- **Icon:** a placeholder ("PIN" / "GAMES" in PinPixel on a dark neon-bordered tile), from `scripts/tools/gen_app_icon.py`, to be replaced when the director has art. It is also the project icon (`config/icon`), so the Quest APK and the page's favicon use it.
- **Status:** Accepted

### D-178 — Browser: pause on focus loss; draw everything once while loading
- **Date:** 2026-11-22
- **Decision (director):** stop the game when it loses focus. Also fix the noticeable pauses that remained when something appeared for the first time.
- **Focus pause** (`shell/focus_pause.gd`, browser build only, or `--pause-on-blur`): on focus loss the tree pauses, the master bus is muted, and PAUSED shows on the TABLE and DMD. On return, "PRESS ANY BUTTON OR TAP TO CONTINUE" appears, and the next key, tap, click or pad button resumes. That press is swallowed (`CabinetInput.mute_until_release`), so it doesn't act in the game. Cabinets are excluded, because a frontend or a Windows prompt can take focus there (D-069). It doesn't stack with the debug P pause.
- **First-time stalls:** files were already loaded by the D-175 loading screen. The remaining pauses were the first *draw* of each shader, material variant and texture, which in WebGL compiles and uploads synchronously. During the loading screen's warm-up frames, hidden behind the bar, `GameMode` now draws:
  - every loaded model, spatial shader and texture in front of the game's camera, and every texture and canvas shader on the TABLE;
  - one copy of every mesh/material pair in the game's tree, hidden ones included (pooled traffic, police, night lights, flashers), up to 300;
  - whatever the game's optional `warmup_nodes()` hook returns, for effects built only when they happen. Tilt Breaker returns a brick blast with debris, a power-up capsule, an enemy with its wormhole, an extra ball, an ion beam and the ghost ship. Turbo Run returns the tunnel wall, portal and lamp.
- **Checked:** on the desktop under the Compatibility renderer with the new `--log-spikes` (`?log-spikes`), which logs frames over 80 ms. Tilt Breaker's mid-game stall at its first brick break (126 ms) is gone, and Turbo Run's autopilot ran about 50 s with no slow frame after loading. Turbo Run's remaining slow frames came only from the debug stage-skip key, which rebuilds the track at once. The browser itself couldn't be measured this session, because Chrome throttled the background window to 1–3 fps.
- **Dev:** `--press` gained `blur` / `focus` steps (fake focus loss and return).
- **Status:** Accepted

### D-179 — Browser stalls traced to shader compiles; warm-up fixed
- **Date:** 2026-11-22
- **Context:** Tilt Breaker still stuttered in the browser when a level loaded, when the ball was lost and when the first portal appeared. A Chrome performance trace (headless Edge) showed every stall was WebGL compiling and linking shader programs.
- **Three causes, three fixes** (in `shell/modes/game_mode.gd`):
  1. **The warm-up missed the 3D worlds.** Games add them to the TABLE and BACKGLASS viewports (`add_to_table`), not under the game node, so the warm-up found no camera and no effects. It now searches the game node plus everything in its `_owned` list.
  2. **Godot frees a standard material's generated shader along with the last material that uses it.** So an effect that makes a fresh material each time (the ball-loss fireball) recompiled every time. From the warm-up until the game ends, one material per feature set (switches, modes, filled texture slots) is kept, static per game, so a second play keeps them too.
  3. **Lit materials compile a variant per combination of light types touching them.** The warm-up now cycles four phases (no extra light, point light, point + spot, spot) over 24 frames.
- **Also:** particles, multimeshes, labels and sprites are warmed as running copies of the real nodes, not as plain meshes. Tilt Breaker's `warmup_nodes()` adds the ball trail (built on the fly, so empty otherwise) and the ball-loss fireball.
- **Result:** in headless Edge, a scripted Tilt Breaker run (serves, lost balls, a portal, a level clear, the outro, the next level) has no frame over 80 ms after the loading screen. Before, there were stalls at every one of those moments. Only a few single compiles remain, each under 80 ms.
- **Tools kept:** `scripts/web_spikes.sh "<query>" [seconds]` builds, serves and runs the web build in headless Edge and prints slow frames next to game events (`DebugTools.mark`). `?log-shaders` logs every WebGL shader compiled, with its `#define` lines and material uniforms (a small page script in the Web preset's head include). `?no-focus-pause` turns off the focus pause for headless runs. Slow sound starts and DMD frames are logged too.
- **Stopped here (director):** the web build isn't the main platform. Turbo Run benefits from the same general fixes but wasn't measured this way.
- **Status:** Accepted

### D-180 — Flat-screen Android APK
- **Date:** 2026-11-22
- **Decision (director):** an Android APK of the flat-screen version.
- **Quest vs flat:** until now any Android build meant the Quest: `openxr/enabled.android` and `Config.layout()` returned "vr". Both now key on a custom `quest` feature tag, which only the Quest preset carries (`openxr/enabled.quest=true`). A new "Android" preset (`[preset.2]`) has no XR (`xr_mode=0`, no Meta plugin), package `org.pingames.flat`, arm64, Gradle, debug-signed. It excludes the addons and the VR cabinet model, and includes `*.txt` (levels).
- **Flat Android behaves like the browser build:** the single-canvas `web` layout (D-173), the touch buttons at the sides on touch screens (D-177), and the focus pause when the app is switched away (D-178). The picker's quit still works there, because an app can close. The screen follows the device orientation (`display/window/handheld/orientation=6`, sensor; the Quest ignores it), and the layout switches between landscape and portrait.
- **Build:** `scripts/build_android.ps1` waits for the APK to stop growing, then stops Godot, which may not exit after a headless export. The first build gave a 187 MB APK with only Godot's own libraries, no OpenXR loader, all 10 level files, and no VR model.
- **Test:** the export test now checks every preset for `*.txt`, and that only the preset with the `quest` feature uses OpenXR mode.
- **Note:** the existing Quest APK predates the `quest` tag, so rebuild it with `scripts/build_quest.ps1` before the next sideload.
- **Status:** Accepted

### D-181 — The Android APK is served from web.phoenixfox.net
- **Date:** 2026-11-22
- **Decision (director):** serve the flat-screen APK (D-180) through web.phoenixfox.net.
- **Where:** https://web.phoenixfox.net/pingames-apk/PinGames-android.apk (`K:\heroar\www\pingames-apk\`). It has its own folder because `deploy_web.ps1` mirrors `www\pingames` with `/MIR` and would delete it.
- **NGINX:** HeroAR's config had no `.apk` type, so the file went out as `application/octet-stream`. A `location ^~ /pingames-apk/` block now serves it as `application/vnd.android.package-archive` (`no-cache`), so an Android browser offers to install it (HeroAR DEC-0277). Applied with `nginx -t` and `nginx -s reload` through Portainer, with no restart.
- **Publishing:** `scripts/build_android.ps1 -Deploy` builds and copies it there.
- **Note:** it is debug-signed, so Android asks to allow installs from the browser ("unknown sources") the first time.
- **Status:** Accepted

### D-182 — Tilt Breaker difficulty levels
- **Date:** 2026-11-22
- **Decision (director):** three difficulty levels with different base ball speeds and more or fewer lives. The numbers below are Claude's proposal, for the director to tune.
- **Values** (`Sim.DIFFICULTIES`): Easy 6.8 → 11.5 u/s, operator balls + 2. Normal 8.5 → 13.5 u/s (the original tuning), operator balls. Hard 10.0 → 15.5 u/s, operator balls − 1 (at least 1). With the default 3 balls that gives 5 / 3 / 2 lives. The speed-up per ship hit (+0.25) is the same for all; extra balls from the Bounce power-up start at the difficulty's speed.
- **Choosing (2+1 buttons, D-007):** PRESS START now opens a DIFFICULTY screen on the TABLE: three rows with the ball speed and lives. The flippers (or magna saves) move, and LAUNCH / START confirm. The DMD shows the choice and its lives. Thirty idle seconds go back to attract. The choice is saved (`breakout.difficulty`) and preselected next time, except during scripted `--press` runs, which mustn't write `user://`. `--tb-difficulty=easy|normal|hard` sets it for dev runs, including `--tb-skip-intro`.
- **DMD status:** the life dots count the game's starting lives (`sim.balls_total`), no longer the operator setting.
- **Not changed:** one high-score table for all difficulties.
- **Tests:** lives 5/3/2, speeds and caps rising with difficulty, Normal equal to the original constants, Hard never below one life, and a later pick keeping the level.
- **Status:** Accepted

### D-183 — Turbo Run cars set the clock
- **Date:** 2026-11-22
- **Decision (director):** the three cars also make the game easier or harder through the time on the clock. The numbers are Claude's proposal, for the director to tune.
- **Values** (`Sim.CARS`: `time` and `bonus`):
  - **EASY (red):** 55 s to start; checkpoints +6 s (+40 falling to +26).
  - **NORMAL (yellow):** 45 s; +34 falling to +20 (unchanged).
  - **HARD (blue):** 40 s; checkpoints −4 s (+30 falling to +16).
  - The fall of 2 s per checkpoint is unchanged. The hard car is also the fastest, so it reaches checkpoints sooner, which partly makes up for its shorter clock.
- **Where:** `Sim.start_time()` and `checkpoint_bonus()` read the chosen car. `_new_sim()` sets the clock after the car is applied, and `--rc-time` still overrides it. The car select panels gain a "START TIME 55 S" line between top speed and cornering.
- **Tests:** start clock, checkpoint time and floor all ordered easy > normal > hard, and the normal car keeps the original numbers.
- **Status:** Accepted

### D-184 — Sky Striker hidden for now
- **Date:** 2026-11-22
- **Decision (director):** hide Sky Striker until there is something to show.
- **How:** `Registry.HIDDEN` lists games that `Registry.ids()` leaves out, so they're missing from the picker, the attract loop and the operator menu. `Registry.all_ids()` and `has()` still include them, so `--game=shmup` opens it for development. Remove "shmup" from `HIDDEN` to bring it back.
- **Status:** Accepted

### D-185 — Turbo Run car select: stats cards beside the cars
- **Date:** 2026-11-22
- **Decision (director):** improve how the three cars' stats are shown. The panels under the cars overlapped the next turntable and were plain grey boxes.
- **Layout:** the turntables move left of centre (`CAR_X` −1.9 m). Each car gets a card on the right half of the TABLE (x 662, 384 px wide), centred on its own row, so nothing overlaps.
- **Card:** a dark panel with a 4 px border and a soft glow in the car's colour (green EASY, yellow NORMAL, red HARD). The name sits at the top, then TOP SPEED, CORNERING and TIME, each a bar of 5 rounded segments with its value (mph, start seconds). Speed maps 72–88 m/s to 2–5 segments, time 40–55 s to 2–5, and cornering keeps its grip mapping. The chosen card is full colour; the others are darkened (modulate), not made see-through, so the sunset doesn't wash them out.
- **Status:** Accepted

### D-186 — Shell text in styled fonts
- **Date:** 2026-11-22
- **Decision (director):** the main attract mode's text, other than the logos, looked too simple and unappealing; use the better fonts.
- **Two shell styles**, made by `gen_title_fonts.py` like the game titles (D-062):
  - `marquee`: gold chrome with a light band and a red-brown 3D drop, for titles and prompts.
  - `chrome`: silver-blue chrome split at the horizon, for headings, scores and status.
  - Use them as `UI.SHELL_TITLE_FONT` / `UI.SHELL_TEXT_FONT`. One scale step is about 47 px.
- **Picker:** PINGAMES in marquee ×3, SELECT GAME / PLAY AGAIN and the high-score line in chrome ×1, the credits status in marquee ×1, the backglass fallback title in marquee ×4, and the quit confirm in marquee / chrome. The small button hint and the Windows warnings stay in PinPixel.
- **Attract:**
  - **Title page:** PINGAMES in marquee ×3, then the games as their logos (no longer coloured text). PRESS START is in marquee ×2 and blinks (modulate.a, D-096); the credits are in chrome. The backglass shows PINGAMES in marquee ×5.
  - **High-score pages:** the game's logo, HIGH SCORES in marquee ×2, the leader in gold, and the rest in chrome. A game without backglass art shows its title in its own styled font.
- **Status:** Accepted

### D-187 — Easy car gets +10 s per checkpoint
- **Date:** 2026-11-22
- **Decision (director):** apply Claude's suggestion. The EASY car's checkpoint bonus goes from +6 s to +10 s over NORMAL (+44 s falling to +30 s). Its 55 s start and the HARD car (−4 s) are unchanged until the director has played them.
- **Why:** `scripts/tools/racer_balance.gd` (autopilot, 8 track seeds, 8 checkpoints) put the EASY car 4.2 s per section slower than NORMAL. +6 s left only about 2 s of net help per checkpoint; +10 s gives about 6 s. HARD sits about 3.7 s per checkpoint behind NORMAL.
- **Status:** Accepted (amends D-183)

### D-188 — Radar lamps look like unlit lamps when off
- **Date:** 2026-11-22
- **Decision (director):** the radar bar's lights should look like real lamps switched off, not dark circles (reference: a sealed-beam lamp with a metal bezel and a clear ribbed lens).
- **Off lamp** (`radar_bar.gd` `_off_pixel`, the same chunky 4 px pixels as D-143), from the outside in:
  - a grey metal bezel, lighter top-left and darker bottom-right;
  - a dark inner lip;
  - a pale glass lens tinted only 16 % by its colour (blue or red), with alternating vertical ribs, slightly darker towards the reflector's centre and across the middle;
  - a small white glint top-left.
- **Lit lamps:** unchanged (glow halo, hot core).
- **Status:** Accepted

### D-189 — Turbo Run 4-button layout: shifter + brake
- **Date:** 2026-11-22
- **Decision (director):** the 4-button layout is left/right + shifter + brake. The throttle stays automatic as with 2 buttons, the shifter is a button instead of L+R, and the flippers rev on the grid. Update the on-screen text to match. (Supersedes the manual gas/brake of D-089 for 4+1.)
- **Buttons:**
  - Flippers: steer, and rev during the countdown.
  - Magna R: the shifter. Each press flips L ↔ H in the race (`sim.shift_request`). Presses on the grid or after time-up are dropped. Holding both flippers no longer shifts in this mode.
  - Magna L: brake. There's no auto-brake in this mode, because the player has a brake, and brake + steer still flicks into a drift.
  - Perfect shifts work with the button as they did with L+R.
- **Detection:** as before. The first magna press switches it on when `operator.cabinet_buttons` = auto, and it's always on with 4. It now stays on for the rest of the session's races (`_seen_magna`) instead of resetting each race.
- **Text:**
  - The attract how-to line has a 4-button version (`RC_HOW_TO_4`), now wrapped at 900 px with margins.
  - The DMD attract hint reads "RIGHT MAGNA: SHIFT" (`RC_SHIFT_HINT_4`).
  - The detection flash reads "SHIFTER + BRAKE".
  - The HUD tag shows "2 BUTTONS" / "4 BUTTONS" instead of AUTO / MANUAL, since both layouts now have automatic throttle.
  - The touch controls and the web hint are unchanged: touch is 2-button, and the keyboard's Ctrl keys are the magna saves.
- **Tests:** in 4-button mode the throttle is automatic, the left magna brakes, the shifter flips the gear once, both flippers don't shift, and a shifter press on the grid is dropped.
- **Status:** Accepted

### D-190 — Turbo Run sky: no lighter circle at the top
- **Date:** 2026-11-22
- **Problem (director, with a night screenshot):** a lighter circle or arc showed at the top of the sky.
- **Cause:** the sunset panorama is painted on an open ring 2000 m across that follows the camera. Its top rim is about 3040 m from the camera, but the camera's far plane was 2600 m, so the ring's upper part was cut off. Above that cut, the plain sky colour showed (graded for night separately), as a lighter arc when the camera tilted up on hills and crests.
- **Fix:**
  - **Far plane:** the camera's far plane is now 3200 m, so the whole ring is drawn.
  - **Lid:** a lid closes the ring's top. It uses the same panorama shader with `cap` on, so it takes the image's top row at each angle and gets the same night grade (kept in step with the ring). From below, the ring top and the lid read as one colour.
- **Dev:** `--rc-look-up=<deg>` tilts the race camera up, to check the sky's top.
- **Status:** Accepted

### D-191 — Turbo Run time of day: day 1–3, sunset 4–5, night 6–9
- **Date:** 2026-11-22
- **Decision (director):** stages 1–3 are daylight, 4–5 sunset, 6–9 night. Dawn stays from stage 10 (D-143).
- **Daylight**, with no new art: the sky shader grades the sunset painting (`day` uniform, 0..1):
  - a blue sky graded by height (deep at the top, pale at the horizon);
  - white clouds: a pixel is cloud where its brightness stands out from its row's average (8 samples), which catches both the bright upper clouds and the darker lower ones, and it must be 2+ pixels wide so the stars drop out;
  - a warm white sun with a slight glow;
  - blue-grey mountains shaded by their brightness.
  The lid (D-190) gets the same grade.
- **Lighting in daylight:** whiter sun (energy 1.3), brighter bluish ambient (0.85) and light blue fog. Night grades from the sunset values, and day and night never overlap.
- **Fades:** day → sunset over `Night.FADE` (8 s) when stage 4 starts (`Night.SUNSET_STAGE`); sunset → night when stage 6 starts (`Night.NIGHT_STAGE` 6, was 5). The attract demo is in daylight.
- **Music:** Dreamstate now crossfades in at stage 6 with the night (`OPENING_STAGES` 5, `NIGHT_STAGES` 4); the CodeManu songs still start at stage 10.
- **Dev:** `--rc-sunset` forces the sunset look; `--rc-night` forces night.
- **Status:** Accepted (amends D-113, D-129)

### D-192 — Turbo Run: hero engine 10% lower, noticeable passing Doppler
- **Date:** 2026-11-22
- **Decision (director):** the hero car's sound 10% lower; the passing cars' Doppler noticeable.
- **Hero engine:** both engine layers get `ENGINE_GAIN_DB` −0.92 dB (0.9× amplitude).
- **Why the passes were lost:** their loop was a low buzz (55–220 Hz) under the hero's engine, at most −6 dB and only within 45 m, and the wind covered it at speed.
- **Fix:**
  - The traffic loop is brighter, with 440 and 660 Hz partials.
  - Passes are louder (−2 dB up close, falling 30 dB over the range) and heard from 70 m (`PASS_RANGE`).
  - The Doppler is stronger: `SOUND_SPEED` is 85 m/s (was 110), which also affects the siren. The pitch follows faster (lerp 0.5), so it drops sharply at the moment of passing.
  - While the nearest car is within 15 m, the hero's engine and the wind duck by up to 4 dB (`PASS_DUCK_DB`).
  - Oncoming cars close at about 100 m/s and get the biggest shift.
- **Not checked by ear:** Claude can't listen; the director should judge it.
- **Status:** Accepted (amends D-134)

### D-193 — Turbo Run: procedural sky with a moving sun
- **Date:** 2026-11-22
- **Decision (director):** rebuild the sky to be realistic and to move from day to night (colour palette and sun movement). The graded painting showed two suns at the horizon (it was mirrored round the ring), and at hill crests the bottom of the sky dome showed brown.
- **Replaced:** the painted panorama ring (D-107), its lid and longer far plane (D-190), and the daylight grade (D-191) are gone, along with `sky_panorama.gdshader`. The painting stays only as the car-select backdrop.
- **New sky** (`games/racer/shaders/sky.gdshader`, a Godot sky shader drawn at infinity, so it has no edges):
  - a zenith-to-horizon gradient, plus a glow towards the sun that is strongest at the horizon;
  - one sun disc with a halo;
  - a moon (pale disc with seas) and twinkling stars at night;
  - fbm clouds on a flat layer, drifting and lit between shade and lit colours by the sun;
  - two mountain ridges (fbm on a circle, so no seam), hazy far and darker near;
  - below the horizon, haze in the fog colour, so crests look over a seamless horizon.
  The hash is sine-free; `sin()` of large numbers gave blocky square cloud edges on the GPU.
- **Time of day** (`games/racer/sky.gd`, pure functions):
  - Race progress (stages played plus the fraction of this one) maps to an hour: stage 1 13:00, stage 4 16:24, stage 6 18:18, stage 10 05:36, stage 11 06:36, then +1.2 h per stage.
  - The sun's elevation is 50°·sin(π(h−6)/12) and its azimuth runs from behind (sunrise) to the right (noon) to ahead of the road's start (sunset). It's fixed in the world, so it swings as the road turns.
  - The moon rides ahead-left, up to about 30°.
  - Six palette keyframes by sun elevation (45°, 15°, 3°, −3°, −9°, −20°) set the sky colours, cloud colours, ridges, the light's colour and energy, and the ambient light. The fog is the horizon colour mixed with the far ridge.
  - The directional light follows the sun, and the moon once the sun is below −4°.
  - `night_level` (−8°..2°) drives the headlights, lamps and night sprites.
- **Dev:** `--rc-tod=<progress>` picks a time; `--rc-sunset` and `--rc-night` still work.
- **Tests:** day for stages 1–3, low sun in 4–5, set by the end of 5, night 6–9, sun up in 10, one sun setting ahead, the moon up at midnight, and a smooth palette.
- **Status:** Accepted (supersedes D-107's backdrop, D-190 and D-191's grade; D-191's stage plan stands)

### D-194 — Turbo Run: softer pixelation
- **Date:** 2026-11-22
- **Decision (director):** soften the pixelation on the cars and the road a bit.
- **Resolution:** the race world renders at 480×854 instead of 360×640, so each game pixel is 2.25 TABLE pixels instead of 3, still upscaled nearest-neighbour.
- **Post pass:** 32 colour levels instead of 24, and dither 0.45 instead of 0.6, for gentler shading bands.
- **Unchanged:** the 16-bit look, the HUD, and the car-select showroom (its own 360×640 pass).
- **Cost:** about 1.8× the pixels to render.
- **Status:** Accepted (amends D-107)

### D-195 — Turbo Run HD / RETRO graphics setting
- **Date:** 2026-11-22
- **Decision (director):** an HD / RETRO setting before choosing cars. HD renders the game at native resolution with high-res sprites and textures; RETRO is the current look.
- **Choosing:** PRESS START opens a GRAPHICS screen over the attract demo, then the car select.
  - The left flipper (or magna) picks RETRO and the right picks HD; the road behind switches live.
  - Launch / Start confirms, and the screen confirms by itself after 15 s.
  - The choice is saved as `racer.graphics` (not during `--press` runs) and preselected next time. RETRO is the default.
  - `--rc-gfx=hd|retro` sets it for dev runs.
- **RETRO:** unchanged. The world renders at 480×854 through the palette/dither pass (D-107, D-194).
- **HD** (`_apply_gfx`):
  - Render: the world viewport takes the TABLE's own size with 4× MSAA, and the pixel pass is off (view filter linear).
  - Sprites: the HD cut-outs from `sprites/racer/hd/`, made by `prepare_racer_sprites.py --hd` from the Qwen originals at up to 1024 px, Lanczos-scaled with soft alpha. `Sprites.set_hd` swaps textures on the meshes already made.
  - Cars: `car.gdshader` samples `tex_hd`, the model's original high-res texture with linear, mipmapped, anisotropic filtering (`HD_TEXTURES`; the 4 K/2 K glb textures and the police car's 2 K original copied to `police2_albedo_hd.png`). All five share the retro textures' UV layout (checked: mean difference ≈ 0).
  - Road: `road.gdshader` `hd` drops the 25 cm texels.
  - Every other nearest-filtered material in the world (scenery atlas, tunnel, lights, smoke…) turns linear-mipmapped. Pieces added later get the same through `node_added`, and RETRO restores exactly the flipped ones.
  - The car-select showroom renders at 1080×1920 without the pixel pass, with an HD backdrop (`hd/sky.png`, 2048 px).
- **Notes:** the HD sprites come from pixel-art-styled generations, so they're crisp and detailed but keep a slight pixel character; painterly art would mean new generations. HD costs far more GPU than RETRO (about 4.5× the pixels plus MSAA), which is why RETRO is the default for phones and the web.
- **Tests:** HD cut-outs exist for every sprite kind, and HD textures for all five car models.
- **Status:** Accepted

### D-196 — Turbo Run: repainted plants and signs; RETRO sprites by shader
- **Date:** 2026-11-23
- **Decision (director):** regenerate the plants and signs, then make the RETRO versions with a shader.
- **New art:** both palms, both bushes, the curve sign, the green direction sign and the gantry, regenerated with Qwen-Image 2.1 on the local ComfyUI (approved, D-035). They're in a clean hand-painted style (no pixel art), on white for the cut-out, with the same compositions as before.
  - `scripts/tools/gen_racer_props_hd.py` makes two candidates each into `assets/source/racer/gen_hd/`. The picks are copied to `<name>.png`: palm_1 #2, palm_2 #1, bush_1 #2, bush_2 #1, sign_curve #2 (a single right curve; #1 was an S-curve), sign_green #1, gantry #2.
  - `prepare_racer_sprites.py --hd` cuts them out at up to 1024 px, Lanczos-scaled with soft alpha, and on plants clears the pale grey ground halo. Nitro and the speed trap keep their earlier art.
- **One texture per sprite:** `sprites/racer/hd/<name>.png` is used by both modes. The nearest-downscaled pixel sprites are deleted, and the script's default run now only writes the car-select sky.
- **Sprite shader** (`games/racer/shaders/sprite.gdshader`, replacing the StandardMaterial):
  - unshaded, alpha-scissored at 0.5, with a Y-billboard that keeps the node's scale;
  - mirroring (left curve sign) and the night tint as uniforms.
  - **HD:** samples the art with linear, mipmapped, anisotropic filtering.
  - **RETRO:** snaps the UVs to a coarse grid at each kind's old pixel-sprite height (palms 294/224 texels, bushes 91/77, signs 134/113, gantry 151, nitro and speed trap 126). Each cell reads the average colour from the matching mip level, then is banded to 12 levels per channel with a hard alpha edge.
  - `Sprites.set_hd` and `set_night` set shader parameters.
- **Status:** Accepted (amends D-107, D-195)

### D-197 — Window placement, first nitro, shift lamp, REV! hint, ground skirts
- **Date:** 2026-11-23
- **Decisions (director):**
  - **Window placement:** in the windowed layout the BACKGLASS and DMD sit to the right of the centred TABLE (D-148 had them on the left).
  - **First nitro:** the race's first canister (300 m in) sits in the player's path, on the start line's centre, so players pick it up and learn what it does. Later canisters still take random lanes.
  - **Shift lamp:** a round red lamp in the tachometer, between the 4, the 6 and the hub, in a chrome ring. It's dark red glass when off and lights red with a glow when the revs are in the perfect band: for a perfect shift in L during the race, and in the start band on the grid.
  - **REV! hint:** during the countdown, a hand to the right of the tachometer points left at its green start band, bobbing, with REV! above it in the race's "sunset" title font. The hand (`assets/textures/racer/rev_hand.png`, `scripts/tools/gen_rev_hand.py`) follows the director's line-icon reference, mirrored, in the same gradient and outline as that font. It disappears at GO.
- **Fix (director's screenshot of stage 3):** the ground strip beside the road ended in mid-air, so on hills its far edge showed as a raised green wave with sky under it; the old painted backdrop had hidden this. Each outer edge now hangs a skirt 400 m further out and 250 m lower, a gentle slope into the haze (a steeper one read as a grey wall).
- **Tests:** the first nitro sits in front of the car. The low-gear test now clears pickups, because the first canister is in its path.
- **Status:** Accepted (amends D-148, D-115)

### D-198 — Turbo Run police: hitting it slows it, ram streaks, night lights, siren light; tail lights
- **Date:** 2026-11-23
- **Decisions (director):**
  - **Hitting the police car slows it:** running into it from behind (the police car ahead) no longer counts as a police ram. It keeps 55 % of its speed and is shoved aside; the player keeps 92 % and bounces off a little. The same applies while it gives up or drives off. Contact from the side or from behind is still the police ramming the player.
  - **Ram streaks:** the 3 rams that bust the player must come close together. The count clears when more than `HIT_STREAK` (6 s) passes since the last ram, or when the player gets `HIT_RESET_GAP` (40 m) ahead of it. The DMD flashes SHOOK THEM OFF.
  - **Police lights at night:** the police car never received the night value, so it ran dark. It now gets head and tail lamps and the headlight beam at night, like every other car.
  - **Siren light:** while the light bar flashes, a red and a blue point light (14 m range) and an additive glow pool on the road (11 m) alternate with the flashers. They're faint by day (0.7 / 18 %) and strong at night (2.6 / 70 %), lighting the road and nearby cars.
  - **Tail lights:**
    - The lamps run dim at night (0.3) and go full when braking, with a hot core, instead of one flat level.
    - At night every car, including the hero, traffic cars, hatchbacks and the police car, has a soft red glow at each rear lamp (`TAIL_AT` per model), as the trucks already did.
    - The hero's glows grow while braking (1.6×).
- **Tests:** rams far apart don't add up, getting away clears the count, and running into the police car slows it without counting as a ram.
- **Status:** Accepted (amends D-137, D-142, D-120)

### D-199 — Tail lights: soft lamp light, glows on the lamps
- **Date:** 2026-11-23
- **Problem (director, with a screenshot):** the red tint round the hero's tail lamps was hard-edged, and the new glow circles weren't on the lamps.
- **Soft lamp light:** `car.gdshader` lights the tail and head lamp areas through `soft_box`, which fades out over 6 cm (5 cm for the head lamps) instead of a hard box. The light spills softly onto the body.
- **Glows on the lamps:** the glows from D-198 were placed in the car node's space by estimate. `_place_tails` now moves them onto the body mesh, in the model's own space, at the centre of the lamp area the shader lights (`LAMP_BOXES`, else the shader's defaults), 4 cm behind the mesh's rear surface. This is done for the hero, traffic cars, hatchbacks and the police car. They follow the night-lights holder's visibility.
- **Size:** 0.6× when running and 0.95× when braking, at 60 % strength, so they read as a halo, not a solid disc.
- **Status:** Accepted (amends D-198)

### D-200 — Losing the police takes distance held over time
- **Date:** 2026-11-23
- **Decision (director):** to lose the cop car you must be more than X away from it for Y time. It must not be possible to lose a cop who's right behind you, however long you've been running.
- **Before:** it gave up after 22 s of chase (`POLICE_GIVE_UP`) wherever it was, or at once at 260 m behind (`POLICE_LOST`). Both are removed.
- **Now:** while chasing, `police.lose_t` counts up while the player is more than `ESCAPE_GAP` (120 m) ahead and drops to 0 whenever it's closer. At `ESCAPE_TIME` (4 s) it gives up as before: it falls back, lights and siren go off, and the escape bonus and LOST THEM! show. The chase's length no longer matters.
- **Tests:** a police car 30 m behind through 10 s of chase (500 s in) never gives up, and staying more than 120 m ahead loses it after 4 s, not sooner.
- **Status:** Accepted (supersedes D-145's give-up rule)

### D-201 — Flat out, every car keeps away from the police
- **Date:** 2026-11-23
- **Decision (director):** at each car's top speed the player should be able to keep away from the cop car.
- **Change:** the police car's top speed is 95 % of the chosen car's top speed (`POLICE_TOP`, was 106 %, which only nitro could beat). Flat out in H the player gains about 3.6–4.4 m/s on it, depending on the car. Slowing for bends, traffic or a crash lets it close in, and nitro still gets away fastest.
- **Escaping:** from close behind it takes roughly 30 s flat out to open the 120 m gap, then 4 s held, to lose it (D-200).
- **Tests:** each of the three cars, held at its top speed, pulls more than 40 m ahead of a chasing police car within 10 s.
- **Status:** Accepted (amends D-142)

### D-202 — Turbo Run car colours: easy blue, normal red, hard orange
- **Date:** 2026-11-23
- **Decision (director):** the easy car is blue, the normal car red and the hard car orange.
- **Change:** the hue rotations in `Sim.CARS` (the cars are the red model recoloured) are 0.62 (blue), 0.0 (red, the model's own) and 0.08 (orange). Before, they were red, yellow and blue. The DMD's car icon colours (`CAR_COLS`) follow. The car-select cards keep their difficulty colours (green, yellow, red).
- **Status:** Accepted (amends D-122)

### D-203 — Police catch-up phase: flat out at 105 %, can't be lost
- **Date:** 2026-11-23
- **Problem (director):** after D-200/D-201 it was too easy to lose the cops; they went out of range almost at once. The police appears 140 m behind (`POLICE_BEHIND`), already past the 120 m escape gap, so the 4 s escape count started straight away, and at 95 % it couldn't close in.
- **Decision (director):** a period at the start where they go flat out at 105 % of the player and can't be lost.
- **Catch-up:** a new chase starts with the police capped at `POLICE_CATCH_TOP` (105 %) of the car's top speed, closing at up to 16 m/s over the player (`CHASE_CLOSE`), and the escape count held at 0. It ends (`police.caught`) the first time the police gets within `CAUGHT_GAP` (25 m), or after `CATCH_UP_MAX` (25 s) so a long nitro run can't make it unshakeable. After that D-201 applies: 95 % top speed, and 120 m held for 4 s loses it (D-200).
- **Tests:** a fresh chase on a car flat out isn't lost in 8 s and the police gains more than 10 m. The escape test starts with a police car that has already caught up.
- **Status:** Accepted (amends D-200, D-201)

### D-204 — Turbo Run beach stage (stage 1) and stage 2 trees
- **Date:** 2026-11-23
- **Decision (director):** a beach stage: sand and sea on one side with moving waves, a flat-ish road, small buildings on the other side, palm trees. Then: the beach is stage 1, before the change to grass fields, and stage 2 gets different trees.
- **Beach weight:** `Track.beach_w(s)` is 0..1 per stage in `BEACH_STAGES` (`[1]`). Stage 1 starts at 1, and the beach blends out over the last 200 m (`BEACH_BLEND`). Other beach stages would blend in and out at both ends.
- **Ground:** `Track.ground_rise(s, x)` replaces the plain embankment in `point()`. On the beach the left side dips from the kerb to the sea (`SEA_LEVEL` −1.6 m, reached at `SHORE` 30.7 m from the centre) and the right side keeps a quarter of the embankment. The left skirt stays flat at sea level, so the sea runs to the horizon.
- **Road:** sections that touch the beach get gentle grades (±1.5 %), no steep hills and no tunnels.
- **Water** (`road.gdshader`, beach weight in UV2.x): sand, then wet sand, then a sea from shallow turquoise to deep blue over 60 m. Foam lines roll in, broken up along the shore, the waterline washes in and out (±0.9 m), there's surf at the edge and glints on the water. The right side is sand, then sandy grass.
- **Dressing:** palms on the sand by the road; a lifeguard tower near the water now and then; on the right, small buildings (blue cottage, pink villa, surf shop) at 16–26 m from the edge with palms between; lamps along the promenade. No bushes on the sand, and fewer on the right.
- **Stage 2:** palms become oaks and cypresses, mixing in over its first 300 m.
- **Art:** the 4 beach sprites and 2 trees, from Qwen-Image 2.1 in the D-196 painted style (two candidates each, picks copied to `gen_hd/<name>.png`), cut by `prepare_racer_sprites.py --hd` and drawn by `sprite.gdshader` (HD, or RETRO pixelated).
- **Dev:** `--rc-stage=N` starts the race at the beginning of stage N.
- **Status:** Accepted

### D-205 — Turbo Run: the hot hatch is the easy car, and in traffic
- **Date:** 2026-11-23
- **Decision (director):** the new `hothatch.glb` replaces the easy car's model and joins the traffic. It has two exhausts together on its left side, and its lights sit differently from the red car's.
- **Model:** run through `prepare_racer_car.py` like the others: full 39k-tri mesh, 4.1 m long, 256 px albedo for RETRO, and the original texture for HD (`HD_TEXTURES`, now six models). Nose +Z like the red car.
- **Per-model settings:** `scripts/tools/measure_racer_car.gd` reports a model's lamp texels, low rear geometry and wheel areas, and orthographic Blender renders check them.
  - `CAR_MODELS` gives the player's model per car (easy = hot hatch).
  - `EXHAUSTS` places the nitro and backfire flames per model: the hot hatch's are at x +0.42 / +0.53, 0.26 m up, which is its left.
  - `PLATES` places the TRN plate over its own plate (0.43 m up).
  - `LAMP_BOXES` and `TAIL_AT` hold its tail and head lamps, for the night glow spots and lamp shading.
- **Build:** `_build_body(model)` builds the player's body (model, night lights, tail glows, plate, flames). It runs at race start for the chosen car, and rebuilds only when the model changes. The showroom shows each car's own model.
- **Colour:** it keeps the easy car's blue (D-202) through the usual hue recolour; its texture is red like the red car's.
- **Traffic:** one in five cars is a hot hatch (`id % 5 == 4`), from a pool of 6, with the same per-car hue and night lights as the others.
- **Status:** Accepted

### D-206 — Turbo Run: double roll-over at 100+ mph; the hot hatch is red
- **Date:** 2026-11-23
- **Decision (director):** a car that hits a big obstacle at over 100 mph does 2 sideways flips. The hot hatch is red.
- **Double roll:** in `Sim._crash`, a roll-over (`FLIP_KINDS`: palm, rock, lamp, truck, wall) at a shown speed of `DOUBLE_FLIP_MPH` (100) or more sets `flip_turns = 2`.
  - The animation runs `DOUBLE_FLIP_TIME` 2.1 s instead of 1.33 s.
  - The view rolls twice, with twice as many stepped poses, and hops 60 % higher.
  - Below 100 mph it is the one roll of D-098.
- **Colour:** the easy car's hue is 0.0, so the hot hatch keeps its own red paint. This supersedes D-202's blue. The normal car is red too: the two are told apart by their model.
- **Status:** Accepted

### D-207 — Turbo Run graphics: 8-BIT mode; RETRO renamed 16-BIT
- **Date:** 2026-11-23
- **Decision (director):** rename the RETRO option to 16-BIT, and add an 8-BIT option that renders the game in the NES style: a limited colour palette on top of the pixel shader.
- **Options:** 8-BIT, 16-BIT, HD, in that order. The flippers step left and right through them, the road behind switches live, and Launch confirms. The 16-BIT id stays `retro`, so saved settings carry over; 8-BIT is `nes`. Dev: `--rc-gfx=nes|retro|hd`.
- **8-BIT:** the world renders at `NES_RES` 270×480 (16-BIT is 480×854). `pixel_post.gdshader` with `nes` on dithers each pixel (4×4 Bayer, ±0.045) and snaps it to the nearest of 54 fixed colours, using weighted RGB distance (2, 4, 3).
- **Palette:** 12 hues every 30° starting at blue, in 4 brightness rows (HSL lightness 0.30 / 0.50 / 0.72 / 0.88), plus 6 greys from black to white. We generated it ourselves in the style of the 8-bit consoles' palettes; it is not a copy of one.
- **Showroom:** in 8-BIT it uses the same palette, at 0.75 of its resolution.
- **Status:** Accepted

### D-208 — Turbo Run: animation steps per graphics mode; nitro texels
- **Date:** 2026-11-23
- **Decision (director):** 16-BIT doubles the number of frames and positions for the car's turning and other animations. HD is completely smooth. Check whether the nitro pickups are pixelated.
- **Steps:** `_anim_mult` is 1 in 8-BIT (the D-092/D-098 counts), 2 in 16-BIT, and 0 in HD (no stepping). It scales:
  - the sprite-style car angles: 32 views, or 64 in 16-BIT;
  - the crash animation frame rate: 10 fps, or 20;
  - the roll-over poses: 8 per turn, or 16;
  - the TIME UP slide: 6 steps, or 12;
  - the wheel spin and the nitro bob;
  - the showroom turntable: 32 or 64 angles.
- **HD:** all of the above are smooth.
- **Nitro:** it was pixelated in 8-BIT and 16-BIT, but at 126 texels for 2.6 m (48/m), much finer than the other sprites (25–37/m), so it looked sharp beside them. It is now 80 texels (31/m).
- **Status:** Accepted

### D-209 — Turbo Run REV! hint: smaller hand, further out, 3 pokes
- **Date:** 2026-11-23
- **Decision (director):** make the REV! hand smaller, move it a bit further outside the tacho, and only blink 3 times.
- **Size:** the hand is redrawn at 79×47 px (`gen_rev_hand.py` `PIX` 7, was 5; 111×66), still shown at 2×. That is about 70 % of the old size, with even pixels.
- **Place:** at rest the fingertip is `REV_HAND_GAP` 44 px outside the green start band (was 10–20 px).
- **Motion:** it pokes towards the band `REV_POKES` 3 times (about 2 s), then holds still until GO. Before, it bobbed for the whole countdown. The hint itself stays on screen until GO.
- **Status:** Accepted

### D-210 — Turbo Run: supercar is the hard car; the medium car is green
- **Date:** 2026-11-23
- **Decision (director):** the new `supercar.glb` is the hard car, and the medium car is green.
- **Model:** run through `prepare_racer_car.py` at 4.5 m with the full 36k-tri mesh. Its texture atlas is in thousands of tiny pieces, and at the usual 256 px it turned to mush, so it gets a 1024 px albedo for 8-BIT and 16-BIT (still nearest-sampled; the screen pass does the pixelation). HD uses the 8K original downscaled to 4096 (`supercar_albedo_hd.jpg`).
- **Per-model settings** (from orthographic renders):
  - 4 exhaust flames, two each side at x ±0.52 / ±0.64, 0.27 m up;
  - plate at 0.43 m;
  - tail lamps |x| 0.45–0.85, y 0.66–0.9; head lamps |x| 0.45–0.75, y 0.52–0.7;
  - night spot keys `supercar`.
  - `MODEL_TEXTURES` and `MODEL_LIGHTS` replace the hot-hatch special cases in `_build_body` and the showroom.
- **Colours:** car hues rotate each model's own paint. Easy is 0 (the hot hatch's red). Normal is 0.36 (the red car turned green). Hard is 0 (the supercar's own yellow; was 0.08 orange on the red car, D-202).
- **Traffic:** the supercar is not added to traffic (not asked).
- **Status:** Accepted

### D-211 — Turbo Run: the car bounces after a roll-over
- **Date:** 2026-11-23
- **Decision (director):** make the car bounce a bit after the side flips.
- **Bounce:** when the roll-over lands, the car bounces on its wheels every `LAND_PERIOD` 0.26 s, starting `LAND_HEIGHT` 0.45 m high (40 % higher after a double roll), dying away exponentially over `LAND_TIME` 1 s. It also rocks side to side by up to `LAND_ROCK` 0.12 rad.
- **Timing:** the view times it with its own timer, so it plays out whether the car is still sliding or already stopped.
- **Steps:** it follows the graphics mode's animation steps (D-208): 20 frames/s in 8-BIT, 40 in 16-BIT, smooth in HD.
- **Status:** Accepted

### D-212 — Turbo Run: plates fitted on the hot hatch and supercar; smooth radar lamps in HD
- **Date:** 2026-11-23
- **Bug (director):** the number plates on the easy and hard cars were placed wrong.
  - **Cause:** both used the red car's oversized plate (0.51 × 0.255 m), which is bigger than their real plates. On the supercar its top edge reached into the bulging bumper above (rear surface −2.25 m at 0.53 m up), so the paint stripes covered it. On the hot hatch it spilled over the bumper.
  - **Fix:** `PLATES` now holds a centre and a size per model, fitted to the model's own plate (from renders), just in front of its rear surface (measured from the mesh). Hot hatch: 0.37 × 0.185 at y 0.415, z −2.025. Supercar: 0.34 × 0.17 at y 0.43, z −2.215. The red car is unchanged.
- **Bug (director):** the radar lights looked pixelated in HD.
  - **Fix:** `radar_bar.gd` gets `smooth`, set from the HD mode. It draws the same lamp in antialiased circle layers instead of 4 px blocks:
    - **Off:** a bezel lit top-left, a dark lip, pale tinted glass darkening into the bowl, and a glint.
    - **On:** a soft glow halo, a hot rim, the colour, and a white core.
  - 8-BIT and 16-BIT keep the pixel lamps.
- **Status:** Accepted

### D-213 — Turbo Run: realistic oncoming horns
- **Date:** 2026-11-23
- **Decision (director):** make the oncoming traffic's horns more realistic. Before, they were a chiptune beep: two square waves (392 and 494 Hz), 0.18 s, with an echo.
- **Sound:** a dual-tone electric car horn synthesised at load (`_horn_wav`).
  - **Tones:** a low and a high tone, 415 and 500 Hz, a dissonant interval apart like real horn pairs.
  - **Timbre:** each is a buzzy diaphragm tone (harmonics at 1/k up to 11 kHz), boosted around a nasal resonance at 2 kHz. It is read from a 512-sample single-cycle wavetable, so building it is cheap.
  - **Each press:** starts about 4 % flat and settles in 25 ms (the diaphragm scoop), with a slight pitch jitter, an 8 ms attack, a 35 ms release and soft clipping for grit.
- **Patterns:** "beep-beeep", one long blast, or "beep-beep-beeep", picked at random per honk.
- **From the car:** it plays from the honking car.
  - **Pitch:** Doppler from the car's closing speed against `HORN_SOUND_SPEED` 300 game m/s. That is near the real speed of sound in game units (about 400), so a head-on pass is roughly +30 % pitch, dropping as it goes by. The engine buzz keeps its exaggerated 85 (D-192).
  - **Volume:** falls 6 dB per doubling of distance past 15 m.
- **Test:** the three patterns synthesise in under 1.5 s and are audible.
- **Status:** Accepted

### D-214 — Turbo Run horns: a clear BEEP BEEP, audible from afar
- **Date:** 2026-11-23
- **Bug (director):** with the D-213 horns you couldn't tell when a driver was honking at you. It should be BEEP BEEP.
- **Cause:** honks start up to 170 m away (`HIGHBEAM_RANGE`), where D-213's 6 dB-per-doubling falloff left them at about −24 dB, under the engine. The random patterns (one long blast, a triple) didn't read as a honk at you either.
- **Fix:**
  - **Pattern:** always two equal 0.3 s presses with a 0.15 s gap.
  - **Falloff:** about 2.4 dB per doubling past 15 m, so a honk is about −9 dB at 170 m and 0 dB close.
  - **Ducking:** while it sounds, the engine and wind dip by `HORN_DUCK_DB` 6 dB.
  - The tone, Doppler and synthesis are unchanged.
- **Status:** Accepted

### D-215 — Turbo Run radar: no black block; dry beeps in tunnels
- **Date:** 2026-11-23
- **Decision (director):** remove the radar's black square. The radar beeps shouldn't get the tunnel reverb, because the detector is inside the car.
- **Bar:** the black block between the blue and red balls is gone (supersedes that part of D-137/D-139). The balls keep their spacing, leaving a gap in the middle.
- **Beep:** it plays on its own player on an `SFXDry` bus, which sends straight to Master and copies the SFX bus's volume and mute at each beep. The tunnel reverb sits on the SFX bus (D-127), so it no longer touches the beep. `Audio.sfx` isn't used for it, so the shared player pool keeps its buses.
- **Status:** Accepted

### D-216 — Turbo Run areas: city, desert, forest, snowy mountain; start-stage picker
- **Date:** 2026-11-23
- **Decision (director):** after the beach and fields, new areas change every 2 stages: a city with tall buildings and junctions to drive through, a desert, a forest and a snowy mountain, each with its own scenery. (Weather is in a later slice.) The director also asked for stage selection at the game start, for testing.
- **Schedule:** `Track.stage_area(k)`: stage 1 beach, 2 fields, 3–4 city, 5–6 desert, 7–8 forest, 9–10 snow, then the four repeat from the city.
  - `areas(s)` gives weights that cross-fade into the next stage's area over its last `AREA_BLEND` 200 m.
  - The beach (D-204) now runs through this; `beach_w` is the beach's weight.
- **Ground:** `ground_rise` blends a profile per area:
  - city: flat;
  - desert: half the embankment plus low dunes;
  - forest: ×1.3;
  - snow: ×3.2, steep mountainsides.
- **Road:** sections touching the city are flat-ish (±1.5 %), the desert has long gentle grades (±5 %), and the snowy mountain climbs and drops more often (45 % of sections, grade 10–22 %). There are no tunnels in the city.
- **Ground shader:** `road.gdshader` gets the area weights per vertex (UV2 = beach, city; COLOR = desert, forest, snow).
  - City: grey kerbs, a paved sidewalk with 1.5 m slabs, darker plazas.
  - Desert: orange sand with wind ripples.
  - Forest: dark grass with needle patches.
  - Snow: white and blue, with dusted road edges.
- **City** (`city.gd`):
  - **Buildings:** one MultiMesh of unit boxes per chunk, scaled per building: 12–26 m wide, 14–24 m deep, 16–70 m tall, and 15 % are 1.6× taller. They stand in a row each side at 5 m behind the kerb. `building.gdshader` draws 6 facade styles procedurally: glass tower, sandstone, brick, concrete strip windows, white, dark glass. Each has floors of windows, a shopfront ground floor, a parapet and a flat roof. Windows are lit at random at night (`night` = `Night.level`).
  - **Junctions:** every 260–420 m on straight-ish road. The buildings leave a gap, and a cross-street strip (`junction.gdshader`) draws asphalt with a dashed centre line and zebra crossings over the main road.
  - **Traffic lights:** one each side, on a pole with an arm over the road. Their lamps cycle green 7 s, amber 1.6 s, red 5 s (visual only).
  - **Street lamps:** both sides every 30 m.
  - **No trees or bushes.**
  - **Sidewalk barrier:** `Track.side_wall` / `CITY_WALL` (2.6 m past the kerb). The sim holds the car there and it scrapes along, like a tunnel wall but with no portal crash.
- **Props per area:** the view maps the track's generic kinds by area. During a cross-fade it picks by area weight per object, so the change is gradual.
  - Trees: beach palms, field oaks/cypresses, desert saguaros, forest pines/spruces, snow spruces.
  - Bushes: desert shrubs, forest ferns, snowy boulders.
  - Rocks: snowy boulders on the snow.
  - Desert: cacti (saguaro / prickly pear), and buttes 70–130 m out.
  - Forest and snow: trees close and thick (every 9–15 m both sides).
  - Bushes: none in the city, sparse in the desert and on the snow.
- **Art:** 9 sprites from Qwen-Image 2.1 in the D-196 painted style (two candidates each, one picked), cut by `prepare_racer_sprites.py --hd`.
- **Start stage (testing):** after GRAPHICS, a START STAGE (TEST) screen. Flippers pick 1–10, the area's name shows, Launch confirms (or the timer). It isn't saved, and every game starts the picker at 1. The race starts at that stage's beginning, with its clock and checkpoint count (as `--rc-stage`).
- **Tests:** the area order, the city barrier, and that the city has buildings and junctions.
- **Status:** Accepted

### D-217 — Turbo Run weather: rain with reflecting puddles, fog, haze, snow
- **Date:** 2026-11-23
- **Decision (director):** add weather effects that trigger on different stages. Rain makes puddles with fake reflections.
- **Schedule:** `Track.stage_weather(k)`: clear on stages 1–3, then per 8-stage round of the areas: city clear / rain, desert clear / haze, forest fog / rain, snow / snow.
  - So rain is on 4 and 8, haze on 6, fog on 7 and snow on 9–10.
  - `Track.weather(s)` gives the weight: it sets in over 300 m and clears 200 m before a stage whose weather differs.
  - The view smooths it further (0.6 per s).
  - `--rc-weather=rain|snow|fog|haze` forces one for screenshots.
- **Sky and light:**
  - **Overcast** (rain, snow; fog at 80 %): sky and clouds turn grey and darker, clouds thicken (cloud cover 0.56 → 0.12), the sun disc and glow fade, and sunlight dims by up to 55 %.
  - **Haze:** sky, clouds and fog take a sandy tint.
  - **Fog depth** at full strength (begin–end m): rain 90–430, snow 45–320, fog 12–160, haze 60–380. Clear is 250–850.
- **Rain:**
  - **Particles:** 1,400 world-space CPU streaks (an X of thin quads aligned to their velocity), emitted in a box ahead of the camera, so the car drives through them.
  - **Sound:** a noise hiss whose volume follows the rain.
  - **Wet road:** `road.gdshader` `wet` darkens it by 32 % and makes it glossy (roughness 0.92 → 0.35).
  - **Puddles:** `puddles.gdshader`, as the road material's `next_pass`. A value-noise mask in road metres, out to the sidewalk, grows with the rain. Inside it, the screen is sampled mirrored about the horizon line (a far level point ahead, projected), which is the fake reflection. Raindrop rings ripple it, and it is tinted grey-blue. At night it reflects the lit windows, lamps and lights.
- **Snow:** 2,200 billboard flakes falling slowly with drift.
- **Fog / haze:** fog and sky only.
- **Tunnels:** nothing falls inside, and the hiss drops 10 dB.
- **Warm-up fix:** the web warm-up (D-195) started copied particle emitters out of the scene tree, which errored for world-space emitters. Its copies are now local-space.
- **Gameplay:** no grip change; it is visual only.
- **Tests:** the weather order, and that rain sets in gradually.
- **Status:** Accepted

### D-218 — Turbo Run forest: tall lines of trees on both sides
- **Date:** 2026-11-23
- **Decision (director):** the forest should have tall lines of trees on both sides.
- **Placement:** `Track._place_forest` replaces the forest's scattered trees (D-216) with `FOREST_ROWS` 3 rows per side, at 3.6, 8.4 and 13.5 m past the kerb (±0.7 m). They repeat every `FOREST_STEP` 6 m, with odd rows staggered by half a step and ±1.2 m jitter. 10 % of trees are skipped, so the line isn't a fence.
- **Size:** pines are drawn 1.05–1.45× (was 0.85–1.2×), +10 % per row further back, so the walls rise away from the road.
- **Collisions:** the trees keep their normal radius, so leaving the road in the forest means hitting the tree line.
- **Unchanged:** the snowy mountain keeps its scattered spruces.
- **Status:** Accepted

### D-219 — Turbo Run: random weather spells; BRAKE and SHIFT touch buttons
- **Date:** 2026-11-23
- **Decision (director):** weather should start at a random place with a random kind, then last a minimum duration. Add shifter and brake buttons for Android.
- **Weather** (supersedes D-217's fixed schedule; the looks are unchanged):
  - **Spells:** `Track.spells`, generated on demand from `weather_seed`. The first starts 500–3,500 m in. Each lasts `WEATHER_MIN` 1,400 m (about 35 s at speed) to 3,000 m, with clear gaps of 1,200–3,500 m between. They fade in and out over 300 m inside the spell.
  - **Kind:** picked at random from `AREA_WEATHER` for the area at the spell's middle:
    - beach, fields, city, forest: rain or fog;
    - desert: haze;
    - snow: snow or fog.
  - **Fit:** the weight is scaled by how much of the area at s suits the kind, so snow stops as the mountain ends.
  - **Per race:** the game sets a random `weather_seed` for every race. `--rc-wseed=N` repeats one; `--rc-weather` still forces a kind.
  - **Test:** spells are at least `WEATHER_MIN` long, suit their area, are clear before they start, and differ between seeds.
- **Touch buttons** (`core/touch_controls.gd`, web and Android):
  - The magna saves get a button each: magna_l in the left column above LEFT, magna_r in the right column above LAUNCH.
  - Their default label is MAGNA. A game renames them through the `touch_controls` group (`set_labels`): the racer shows BRAKE and SHIFT, and restores the defaults when it exits.
  - Pressing either one switches the racer into its 4-button mode on the spot (D-189).
- **Status:** Accepted

### D-220 — Touch controls: matching columns
- **Date:** 2026-11-23
- **Decision (director):** the LEFT and RIGHT buttons should be the same size, and the two magna buttons the same size and position as each other.
- **Fix:** both columns now have the same slots with the same stretch ratios:
  - left: top space (as tall as the HIDE toggle's), EXIT 1, empty 1.3, MAGNA/BRAKE 1.3, LEFT 3;
  - right: toggle space, START 1, LAUNCH 1.3, MAGNA/SHIFT 1.3, RIGHT 3.
  - LAUNCH and the right magna swapped places, so the magnas sit level directly above the flippers.
- **Status:** Accepted

### D-221 — Turbo Run: finish line at the end of stage 10
- **Date:** 2026-11-23
- **Decision (director):** the end of level 10 is the finish line.
- **Sim:**
  - **Crossing:** the 10th checkpoint (`FINISH_STAGE`) calls `_finish()` instead of a checkpoint. No time is added.
  - **Bonuses:** `FINISH_BONUS` 100,000, plus `TIME_BONUS_PER_S` 2,000 for every second left (`time_bonus`).
  - **After the line:** `finished` is set and the car coasts out (State OVER). A later gate can't restart the race, and `done` follows once it stops.
  - It also works if the line is reached on momentum after TIME UP.
- **View:**
  - **Gate:** the last gate reads FINISH! with a chequered beam, and a chequered stripe crosses the road. There are no gates after it.
  - **Event `finish`:** a fanfare, a FINISH! centre message and DMD flash, and a screen flash. The HUD stage label reads FINISH!.
  - **No slide:** the TIME UP sideways slide (D-105) is skipped when finished.
  - **Results screen:** titled FINISH! (yellow on the DMD) instead of GAME OVER, with a TIME BONUS line.
- **After the line:** the track goes on behind it (back into the city), only as run-off.
- **Test:** crossing the end of stage 10 finishes the race with both bonuses and ends it.
- **Status:** Accepted

### D-222 — Turbo Run: drift-brake after the finish line
- **Date:** 2026-11-23
- **Decision (director):** the car should slide sideways in a drift-brake after the finish line.
- **Change:** past the line, the car uses the TIME UP slide (D-105), which D-221 had skipped. It swings `FINISH_DRIFT` 0.83 of 90° (about 75°) towards the inside of the bend, in stepped frames, with tyre smoke and the skid squeal. It brakes at `FINISH_DECEL` 15 m/s² (coasting out after TIME UP is 7), so it stops in about 3 s, sideways.
- **Status:** Accepted

### D-223 — Turbo Run: gentler traffic, soft slow crashes, traffic waits behind a crash, finish banner
- **Date:** 2026-11-23
- **Decisions (director):**
  - By stage 6 the traffic is unbearable.
  - Slow crashes should only slow the car, not spin it.
  - Vehicles behind should stop and wait when you crash.
  - No cars should spawn past the finish line.
  - The finish banner is red with big yellow letters.
- **Traffic:** `traffic_target` is `min(7 + checkpoints, 11)`, which is 7, 8, 9, 10, 11 from stage 1, and 11 from stage 5 on. It was `min(7 + 2n, 16)` (D-101), already at 15 on stage 5.
- **Soft crashes:** below `SOFT_CRASH_MPH` 55 (shown), hitting traffic (rear-end or head-on) or a roadside object is a knock (`_soft_bump`). The car keeps 45 % of its speed and bounces aside, with no spin or roll-over. It still drops out of a drift, and the bump sound plays.
- **Waiting traffic:** while the car is crashed (`spin_t`), same-direction traffic up to 140 m behind and in line with it brakes (up to 16 m/s²) to stop 5 m behind. It pulls away again once the car is going.
- **Finish:** no traffic spawns past the finish line.
- **Banner:** the finish beam is a deep red, 3.4 m tall, with big yellow FINISH! letters (pixel size 0.0145, dark red outline). The chequered stripe stays on the road (supersedes D-221's chequered beam).
- **Tests:** a slow knock into a truck only slows the car; traffic behind a crash stops and waits; nothing spawns past the finish; at most 11 cars.
- **Status:** Accepted

### D-224 — Operator menu: reset all high scores, easier to find
- **Date:** 2026-11-23
- **Decision (director):** add an option in the operator's menu to reset all high scores.
- **Finding:** it already existed (RESET HIGH SCORES → ALL GAMES, press twice; `HighScores.reset("")` clears every game's tables, the hidden ones too). But it was last in the list and showed no value, unlike the per-game RESET entries.
- **Change:** ALL GAMES is now first in RESET HIGH SCORES and shows RESET (then PRESS AGAIN) like the others.
- **Access:** the operator menu opens by holding EXIT (or START + EXIT) in the attract screen or the game picker, including on the touch EXIT button.
- **Status:** Accepted

### D-225 — Turbo Run: new stage order and times; night city; screen-space rain reflections
- **Date:** 2026-11-23
- **Decisions (director):**
  - Stages: beach, beach, forest, forest, desert, city, city, fields, snowy, snowy.
  - Time of day: day, day, day, sunset, sunset, night, night, night, dawn, dawn.
  - Darken the city's buildings but add lit rooms to the skyscrapers, and traffic lights: a night-time city mood (photo reference).
  - The rain reflections must be screen-space-reflection style, showing cars driving over, street lamps and road signs.
- **Stage order:** `Track.STAGE_AREAS` lists stages 1–10 (supersedes D-216's cycle); past the finish the last area goes on.
  - The guaranteed tunnel (D-132) moves to the second half of `TUNNEL_STAGE` 3 (the forest), since stage 2 is now beach.
- **Time of day:** `sky.gd` `PROGRESS_HOURS`: day through stage 3, sun low at 4, set by 6, first light at the start of 9 (04:54), sunrise in 9, morning in 10.
  - The night music now plays for 3 stages, and the CodeManu songs start at stage 9.
- **City at night:**
  - **Facades:** darker by day, and 60 % darker at night, so only the rooms glow.
  - **Rooms:** 62 % of windows lit, in warm tungsten, cool office white or TV blue. Each is brighter towards its ceiling, and 30 % have blinds. The glass towers light whole floors in runs of four bays. Shopfronts are almost all lit.
  - **Brightness:** emission at 2.4 so the bloom picks them up; a dim scattering stays on by day.
- **Traffic lights:** the lamps are emissive (5× when on), with an additive glow halo of 1.6 m that is stronger at night.
- **Street lamps:** every lamp's night glow gains a starburst (4 thin rays out of the head).
- **Rain reflections** (`puddles.gdshader`): replace the D-217 horizon mirror with a ray march.
  - **March:** the view ray is reflected off the water, whose normal is tilted a little by the raindrop rings. It is marched in view space, 24 steps growing ×1.32 from 0.25 m, against the depth buffer: a hit is a point just behind the visible surface. Each hit is refined with 5 bisection steps, then the screen is sampled there, fading out towards the screen edges.
  - **Fallback:** a miss uses the mirrored sky.
  - **Both renderers:** depth is linearised with `CURRENT_RENDERER`, Compatibility (web) or Forward+. Which way up the screen is gets found per pixel from the fragment's own projection.
  - **Result:** cars driving over the puddles, lamps, signs and lit windows reflect in place, in HD and in the pixel modes.
  - **Puddles:** slightly larger.
- **Tests:** updated for the new area order, the tunnel in stage 3, night on 6–8 with dawn on 9–10, and the rock-flip test's search (the beach has no rocks).
- **Status:** Accepted

### D-226 — Turbo Run music: five Bogart VGM songs, one per two stages, crossfaded
- **Date:** 2026-11-23
- **Decision (director):** use all five Bogart VGM songs (CC BY 3.0), one for every two stages, crossfading between them, and stop using the others. Most of them start very quietly, so the crossfade goes 5–10 s into the next song, except at the start of the race.
- **New songs:** "Chillwave Nightdrive", "Retroracing One More Round" and "Retroracing Nightlife" (the director's MP3s), converted to OGG Vorbis q5 with ffmpeg.
- **Order** (`MUSIC_RACE`, picked by mood):
  - 1–2 Maximum Overdrive (also attract, carried on into the race);
  - 3–4 One More Round;
  - 5–6 Nightlife (sunset into the night city);
  - 7–8 Dreamstate;
  - 9–10 Chillwave Nightdrive (dawn, the finish).
  - Past the finish, the last one goes on.
- **Crossfade:** `Audio.crossfade_music(path, seconds, from)` overlaps two music players. The new song starts `from` s in and rises over `seconds` while the old one falls and stops (the old `play_music` faded out, then in). At each new pair of stages the next song comes in `MUSIC_SKIP` 7 s in, over `MUSIC_XFADE` 6 s. The race start plays its stage's song from the top: stage 1 carries on attract's song, and a later test start stage plays its own.
- **Retired:** the CodeManu "8-bit Music Pack" loops are removed from the project, along with their DMD credit; the attract DMD credits Bogart VGM. Supersedes the music parts of D-093, D-105, D-106, D-111, D-129 and D-191.
- **Status:** Accepted

### D-227 — Turbo Run music: crossfades without quiet gaps
- **Date:** 2026-11-23
- **Bug (director):** the change from song 1 to song 2 had 1–2 s of silence. Skip further into the next song, and keep crossfades away from quiet parts.
- **Cause:**
  - D-226's fixed 7 s skip landed inside "One More Round"'s quiet build-up, which only reaches full strength at about 17 s.
  - The crossfade was a linear tween in dB, so both songs sat around −20 dB at its midpoint.
- **Per-song start** (`MUSIC_SKIP`, measured with ffmpeg as RMS per 0.25 s against each song's typical level): Maximum Overdrive 0.5 s, One More Round 16.5 s, Nightlife 5.5 s, Dreamstate 31 s (it swells at 34 s), Chillwave Nightdrive 1 s.
- **Crossfade shape** (`Audio.crossfade_music`):
  - The new song starts at −30 dB and reaches full volume in 2.5 s (sine ease-out).
  - The old song holds full volume for 1.5 s, then falls to −60 dB over the rest of the 6 s (quadratic ease-in).
  - An offline render of the 1→2 change with these curves stays at −11 to −14 dB throughout.
- **Status:** Accepted

### D-228 — Turbo Run city: building windows no longer flicker
- **Date:** 2026-11-23
- **Bug (director):** the city buildings' textures flickered (speckled noise inside the windows and shopfronts).
- **Cause:** `building.gdshader` passed each building's seed and size through ordinary interpolated varyings. They arrived with tiny per-pixel differences, and the `sin()`-based hash, fed large arguments (about 40,000), turned those into random per-pixel values that changed from frame to frame.
- **Fix:** the per-building varyings (`cust`, `bsize`) are `flat`, and the hash is a sin-free one (Dave Hoskins' hash12), stable on every GPU. Windows, rooms, blinds and shopfronts are now solid and steady.
- **Status:** Accepted

### D-229 — Turbo Run: a small town at the finish, with spectators
- **Date:** 2026-11-23
- **Decision (director):** add a small town right before the finish line, with groups of people (sprites) on both sides watching the end of the race.
- **Town:** `Track.in_town(s)` covers `TOWN_BEFORE` 600 m before the finish to `TOWN_AFTER` 120 m after. `Track.FINISH_STAGE` is now the one source of the finish stage (`Sim.FINISH_STAGE` takes it).
  - **Road:** flat-ish through the town.
  - **Houses:** in place of the mountain's scattered trees, houses (`chalet`: two alpine chalets and a town house) stand 9–13 m past the kerb on both sides, more than half the time every 9 m.
  - **Lamps:** street lamps every 30 m.
  - **Left out:** no bushes, speed cameras, signs or gantries.
- **Spectators:** `crowd` groups stand 1.8–3.2 m past the kerb on both sides, every 9 m, with a second row (4–6 m out) 60 % of the time. They run from `CROWD_BEFORE` 260 m before the line to `CROWD_AFTER` 40 m after. They have no collision radius: the gap from the kerb keeps them clear, and the car scraping past doesn't hit them.
- **Art:** 6 sprites from Qwen-Image 2.1 in the D-196 painted style (two candidates each, one picked):
  - houses: a wooden chalet, a white alpine house, a pastel town house;
  - crowds: five cheering in colourful jackets, four fans with a chequered flag, a family with a child on a parent's shoulders.
- **Status:** Accepted

### D-230 — Turbo Run: REV! hand 25 % smaller; police lights stay on until the fine
- **Date:** 2026-11-23
- **Decisions (director):** make the REV! hand 25 % smaller. The police car should keep its lights on all the way until you're fined, then turn them off before it moves away.
- **Hand:** redrawn at 59×35 px (`gen_rev_hand.py` `PIX` 9.33, fractional now; was 79×47) and still shown at 2×, so exactly 75 % of D-209's size. The REV! label moves down to stay with it.
- **Police:**
  - The fine (`Sim._fine`, event `busted`) now comes once the police car has parked beside you (`PARK_HOLD`), not as the bust starts. The bust's start is the new event `bust_start`.
  - `police_lights()` is on while chasing and through the bust until the fine, then off.
  - The car sits dark for `LIGHTS_OFF_WAIT` 1 s, and the player is held until it starts to leave.
- **Test:** the lights stay on until the fine and go off before the car leaves.
- **Status:** Accepted

### D-231 — Turbo Run: half the slide when stopping at TIME UP or the finish
- **Date:** 2026-11-23
- **Decision (director):** when stopping at time out or the finish line, the drift distance should be half.
- **Change:** stopping distance is v²/2a, so the deceleration doubles: `COAST_OVER` 7 → 14 m/s² (TIME UP), `FINISH_DECEL` 15 → 30 m/s² (finish drift-brake).
- **Effect:** at 40 m/s the TIME UP slide is about 57 m (was about 114 m), and the finish slide about 27 m. Reaching a checkpoint on momentum after TIME UP (D-103) is correspondingly rarer.
- **Status:** Accepted

### D-232 — Dot-matrix lettering for the on-screen UI
- **Date:** 2026-11-23
- **Decision (director):** replace all the text in the simple retro font (PinPixel) with DMD-style lettering made of dots: single lines of dots, and a heavier density of dots for bigger text (reference: a red DMD with BOGEY MAN / SMASH WINDOWS). Asked: this applies to the on-screen UI text, not the DMD itself.
- **`core/ui/dot_text.gd`:** builds bitmap `FontFile`s at run time from the DMD's 5×7 dot font (`core/dmd/dot_font.gd`), cached per size. No font asset and no licence.
  - **Size:** the cap height is 72 % of the font size, and a glyph bit is `floor(cap / 7)` pixels. That is rounded down so text is never wider than PinPixel was, and layouts still fit.
  - **Small text:** one round dot per bit, so strokes are single lines of dots.
  - **From size 60:** 2×2 smaller dots per bit (heavier density).
  - **Outline:** each dot has a dark rim baked in. The label's font colour tints the dots and leaves the rim dark, so text reads over bright scenes (it replaces the outline).
  - **Characters:** lower case shows as capitals, accented letters fold to their base letter, and anything missing falls back to PinPixel.
  - **Low resolution:** `font(size, px)` also makes fonts for low-resolution canvases (`px` target pixels per base pixel), used by D-233.
- **`UI.label`:** uses it, so the shell, Tilt Breaker and Turbo Run UI text all change. Styled title fonts (D-062, D-186) and 3D `Label3D` world text (gate banners, Tilt Breaker's capsule letters) are unchanged.
- **Status:** Accepted

### D-233 — Turbo Run: the UI follows the graphics mode (low-resolution UI in 8-BIT/16-BIT)
- **Date:** 2026-11-23
- **Decision (director):** all UI should be affected by the HD/retro setting, with lower-resolution UI elements that are clean and legible. Asked: in 8-BIT and 16-BIT the HUD and menus are drawn at the game's low resolution, with fonts made for it.
- **UI layer:** all of Turbo Run's UI (HUD, gauges, banners, attract, GRAPHICS, START STAGE, the showroom, results, centre messages) now draws into `_ui_vp`. It is a transparent SubViewport laid out in TABLE base coordinates (1080×1920 via `size_2d_override`), shown over the 3D view. The police screen wash stays on the TABLE (additive) under it.
- **Resolution** (`_set_ui_res`, on every graphics change):
  - HD: full resolution, linear filtering.
  - 16-BIT: 480×854; 8-BIT: 270×480. Both use nearest upscaling and snapping to the pixel grid, so gauges, icons and text are real low-resolution pixel art, like the 3D view.
- **Fonts:** every dot-font label (`dot_size`, D-232) is rebuilt for the layer's resolution (`DotText.font(size, px)`), including labels created later.
  - At 1–2 target pixels per bit: crisp square pixels with a 1 px dark outline.
  - With more room: hard-edged dots.
  - Where even one pixel per bit would make the 5×7 oversized (cap under 6.3 target pixels: most 8-BIT labels), a new 3×5 pixel font (`DotText.MICRO`) is used, so the gauge numbers fit.
- **Status:** Accepted

### D-234 — Turbo Run: the race ends inside the village
- **Date:** 2026-11-23
- **Bug (director):** the race should finish inside the village, with buildings and people on both sides. The car drift-braked past it into an empty area.
- **Fix:** the finish town (D-229) now goes on `TOWN_AFTER` 700 m past the line (was 120), and the spectators line the run-out for `CROWD_AFTER` 160 m (was 40). So the car stops, and the view ahead stays, among houses and people.
- **Also:** the results screen removes the FINISH! centre banner when its own FINISH! title appears (both were showing).
- **Status:** Accepted

### D-235 — Turbo Run: attract mode is music only
- **Date:** 2026-11-23
- **Decision (director):** only music during the racing game's attract mode; no game sound effects.
- **Change:** while the attract demo drives (attract, and the GRAPHICS and START STAGE menus over it), the engine, wind, skid, traffic, siren and horn loops are held at −80 dB. They fade in from there when the race starts. Menu feedback sounds (choosing, confirming) still play.
- **Status:** Accepted

### D-236 — Turbo Run car select: no engine sound; magna buttons repaint the car
- **Date:** 2026-11-23
- **Decisions (director):** don't play the engine sound on the car select screen. The magna buttons on the select screen swap car colours.
- **Sound:** the car select screen joins attract, GRAPHICS and START STAGE in muting the demo's loops (D-235).
- **Paint:**
  - On car select, magna_l / magna_r step the highlighted car back and forth through `PAINTS`: 8 hue tints on top of the car's own paint (`CARS` hue), where 0 means as it comes.
  - The showroom car repaints at once (`Showroom.set_hue`), and the race uses the chosen paint (`_car_hue`).
  - Choices are kept for the session (static), not saved.
  - The hint reads FLIPPERS: CHOOSE  MAGNA: COLOUR  LAUNCH: GO.
  - As anywhere, pressing a magna turns on the 4-button controls (D-189).
- **Status:** Accepted

### D-237 — Desktop crash at 2× render scale: Mirillis Action, not D-236
- **Date:** 2026-11-23
- **Report (director):** Turbo Run crashed on desktop on the loading screen or at car select, and it seemed to start with D-236 (car colours).
- **Findings:**
  - A native segfault with no script error (the logs stop after "started game 'racer'").
  - Reproduced only at render scale 2× (the director's "auto" on a large monitor), which dev runs force to 1×.
  - D-236 was reverted for testing (`ab5ce6b`), then re-added (`ae16447`).
- **Cause:** the director identified Mirillis Action (screen capture, injects into Vulkan apps) running at the time. After re-adding D-236, repeated 2× runs to car select completed.
- **Note:** dev test runs use the Dummy audio driver and render scale 1.0. Run a check with `PINGAMES_DEV_SOUND=1` and `--display.render_scale=2.0` when a desktop-only problem is reported.
- **Status:** Accepted

### D-238 — Animated loading screens (TABLE and DMD)
- **Date:** 2026-11-23
- **Decision (director):** make the loading screens more attractive: a game-related animation on the DMD and a small animation on the TABLE, like PS2-era games.
- **TABLE** (`shell/loading_anim.gd`, a Control drawn with 2D shapes, so no assets are needed before loading): the game's logo at the top, a small looping scene, then LOADING.
  - **Turbo Run:** a retro side-view car in the game's accent colour drives a scrolling dusk road (dashes, kerbs, speed lines), bobbing, with spinning wheels and exhaust puffs. Progress is a track line with a mini car running to a chequered flag.
  - **Tilt Breaker:** in a framed arena, a plasma ball with a trail bounces off a paddle that follows it. The row of bricks empties as loading goes on, and a progress bar sits below.
  - **Other games:** a bouncing pinball and a bar.
- **DMD:** `LoadingAnim.dmd_anim(id)`, played with `Dmd.play` and stopped (new `Dmd.stop_anim`) when the game starts.
  - **Turbo Run:** a dot car drives across a dotted road under a blinking LOADING.
  - **Tilt Breaker:** a dot ball bounces between a row of coloured bricks, which disappear in turn, and a paddle.
- **Smoothness:** the loader now yields a frame every ~50 ms (was 100 ms), so the animations move smoothly. The old cyan bar is hidden.
- **Dev:** `--loading-hold=N` keeps the loading screen up N s, for screenshots.
- **Status:** Accepted

### D-239 — Turbo Run: cars sway apart after a side impact
- **Date:** 2026-11-23
- **Decision (director):** when bumping other cars (the police car and others) from the side, the cars should sway away from each other after the impact, turning a little.
- **Change:** a side contact now also gives both cars a yaw kick of `SWAY` 0.3 rad (about 17°), easing back at `SWAY_BACK` 0.8 rad/s (about 0.4 s). Each car's nose turns towards the side it was pushed: away from the other car, with oncoming cars accounted for.
  - **Side-swipes with traffic** (D-152): the player (`Sim.sway`) and the other car (`t.sway`).
  - **The police ramming you:** you turn the full amount, the police car 70 %.
  - **You hitting the police:** the police car turns the full amount, you 70 %.
- **View:** each car's drawn heading adds its sway (before the sprite-angle stepping, D-092/D-208).
- **Test:** a side-swipe turns both cars away from each other.
- **Status:** Accepted

### D-240 — Turbo Run loading: the driver walks to the red car (DMD graphics)
- **Date:** 2026-11-23
- **Decision (director):** the game's loading screen should show a guy walking towards the red car from the backglass, in DMD graphics.
- **Scene** (`LoadingAnim.racer_scene`): dot sprites on a 128×32 grid, looping every 6.5 s.
  1. The driver (a 5×9 sprite with two walk frames and a bob: dark hair, white jacket, blue jeans) walks in from the left to the red sports car.
  2. The door swings open, and he's in.
  3. The headlights and tail lights come on, with a beam.
  4. The car pulls away to the right, faster and faster, puffing exhaust.
- **DMD:** the scene with LOADING at the top left (replaces D-238's racer DMD animation).
- **TABLE:** the same scene as a big dot-matrix panel (128×32 dots at 7 px, unlit dots shown), between the logo and the track-to-flag progress bar (replaces D-238's road scene, which is kept in the code as `_draw_racer_road`).
- **Status:** Accepted

### D-241 — Turbo Run loading: the director's yellow car
- **Date:** 2026-11-23
- **Decision (director):** the guy walks to this car (the director's yellow supercar picture), DMD LED-styled.
- **Sprite:** `scripts/tools/gen_loading_car.py` turns the picture into a 46×14 dot sprite (`loading_car_dmd.png`). It masks the white background and the grey ground shadow, area-averages to 46 dots and brightens a little for LEDs.
- **Scene:** `racer_scene` draws the sprite dot by dot (replacing D-240's boxy red car). The lights come on at the nose and tail with a beam, the door opens about 20 dots in, and the puffs come from the back.
- **Status:** Accepted

### D-242 — Turbo Run loading: the driver to scale with the car
- **Date:** 2026-11-23
- **Decision (director):** the car was huge next to the person. Supercars are lower than a person, so make the car smaller or the person taller.
- **Change:** the driver is redrawn at 9×19 dots (was 5×9). A person is about 1.8 m and a supercar about 1.25 m, and the car is 14 dots tall. He has two walk frames (legs apart with arms swinging, then passing), his feet are on the kerb line, and he walks to the door.
- **Status:** Accepted

### D-243 — Turbo Run DMD animations draw the player's own car
- **Date:** 2026-11-23
- **Decision (director):** the cars in the DMD animations (police chases, crashes, etc.) should look like the player cars (the director's yellow supercar and red sports car pictures).
- **Sprites:** `gen_loading_car.py` now takes `src out width [--flip]`. The yellow supercar becomes a 22×7 dot sprite (`dmd_car_supercar.png`); 16 dots was too few to read.
- **Animations:** `DmdAnims.player_sprite`, set by the game at race start for the chosen car (`DMD_SPRITES`, by model), is drawn by `_player()`. It stands on the same ground row and is centred where the 13×5 dot car was. It's used in near miss, nitro, the crash approach, upright and upside-down crash poses, and the police fine; the police car stops a little further on, clear of it. The police car and other traffic keep their dot patterns.
- **Pending:** the red sports car picture (for Normal and Easy) didn't reach disk. Until the director saves it, those cars keep the 13×5 dot car. Adding it is one `DMD_SPRITES` line plus the converter (with `--flip`, since it faces left).
- **Status:** Accepted

### D-244 — Turbo Run DMD: the red sports car sprite, in each car's paint
- **Date:** 2026-11-23
- **Decision (director):** the red sports car picture for the DMD animations (completing D-243).
- **Sprite:** converted with `gen_loading_car.py ... 22 --flip` (it faces left) to `dmd_car_sports.png`, 22×7. It's used for Normal (the sports car) and Easy (the hot hatch, which has no side picture yet).
- **Paint:** the chosen car's sprite takes its in-game paint (`_painted`). Saturated dots get the same hue turn as the 3D car (`_car_hue`: the car's hue plus the paint picked on car select), while windows and tyres stay. So Normal shows green, Hard yellow, Easy red, or whatever was picked.
- **Status:** Accepted

### D-245 — Turbo Run DMD: the police distance indicator and BUSTED use car sprites
- **Date:** 2026-11-23
- **Decision (director):** the police distance indicator still used cars that don't look like the in-game cars, and the busted animation's police car didn't match the style of the rest.
- **Police sprite:** the police car's 3D model is rendered side-on in Blender with a transparent background (`scripts/tools/render_car_side.py`, orthographic, sun plus white world). It's converted to 22×7 by `gen_loading_car.py`, which now:
  - uses a picture's own transparency when it has one, so the car's white panels aren't taken for background;
  - takes `--contrast`, which snaps grey dots to a black-and-white livery (white, or a charcoal that stays visible on the black DMD).
- **Drawing:** `DmdAnims._police()` draws it like the player's sprite, with a 2-dot red and blue light bar flashing on its roof.
- **Chase indicator** (D-162): the player's own painted sprite (D-243/244) on the right, the police sprite behind at a gap that follows the real distance (up to 150 m), and speed lines behind it.
- **BUSTED:** the police car that rolls in is the sprite (it was a 13×5 dot pattern).
- **Status:** Accepted

### D-246 — Turbo Run: police wheels turn; DMD police sprite has wheels
- **Date:** 2026-11-23
- **Bugs (director):** the cop car's wheels don't turn (very noticeable), and the DMD cop car sprite has no wheels.
- **3D wheels:** the D-143 spin effect (spoke streaks blurring into a disc) needs each model's axle height, axle distance and wheel radius. Those were shader defaults sized for the red car, and the police car never had `spin` on.
  - **Measurements** (`measure_racer_car.gd`), now in `LAMP_BOXES`:
    - police: 0.38 m up, axles at 1.35 and 1.45 m (the shader takes one, 1.40), radius 0.36;
    - supercar: 0.36 / 1.29 / 0.35;
    - hot hatch: 0.37 / 1.30 / 0.35. D-205 had removed the hot hatch's values as unused, but they are these uniforms, so the player's hot hatch and supercar wheels now spin on their real axles too.
  - **Police spin:** the police car's own wheel phase follows its speed, stepped like the player's (D-208), with the same blur.
- **DMD sprite:** the converter's ground-shadow filter had removed the grey tyres from the transparent render, so it is skipped for pictures with their own transparency. A new `--wheels` option draws each run of tyre dots in light grey with a bright hub dot above its centre.
- **Dev:** `--rc-police` calls a police car right after GO (`Sim.call_police`).
- **Status:** Accepted

### D-247 — EXIT during a game's loading screen no longer leaves the TABLE stuck
- **Date:** 2026-11-23
- **Bug (director):** pressing EXIT while a game's loading screen was up left the TABLE on the loading screen, while the DMD showed the game start and the main menu come back.
- **Cause:** `GameMode._exit_tree` overrode the base mode's without calling it, so what the mode had put on the TABLE (the loading overlay) was never freed. EXIT during the warm-up just after loading (D-178) aborted the game mid-warm-up, before its own `queue_free` of the overlay.
- **Fix:**
  - `GameMode._exit_tree` calls `super`, so the overlay goes.
  - The DMD loading animation stops if the mode is left mid-load.
  - EXIT during the loading itself now goes back to the menu straight away (it used to be ignored until the game had started).
- **Status:** Accepted

### D-248 — Turbo Run: the police car's wheels visibly turn at speed
- **Date:** 2026-11-23
- **Bug (director):** the cop car's wheels look static while it drives next to you to ram you.
- **Cause:** at speed the D-143 effect blurs the spokes into a flat grey disc (`wheel_blur` 1 above ~26 m/s). From behind, on the player's car, that reads as speed; side-on, next to you, it reads as still.
- **Fix:** for the police car, the spoke pattern's turning is capped at `POLICE_WHEEL_MAX` 30 rad/s of phase (about one visible turn a second with 5 spokes, like film of a fast wheel), and the blur goes to 45 % at most. The spokes keep visibly spinning.
- **Status:** Accepted

### D-249 — Turbo Run: the wheels really turn
- **Date:** 2026-11-23
- **Bug (director):** the turning wheels looked like a faint texture over or under the wheel, not like wheels moving.
- **Cause:** D-143's effect painted spoke streaks (blurring to a grey disc) over the wheel texture in the fragment shader, so the model's own rims never moved.
- **Fix:** `car.gdshader`'s vertex stage rotates the wheels themselves. Every vertex inside a wheel's cylinder (|x| above `wheel_x` 0.66, within `wheel_r` of its axle, using the per-model axle data from D-246) turns about the axle by `wheel_phase`, normals too. The model's rims and tyres spin, texture and all. The painted streaks are removed.
- **Rate:** the turning is capped at `WHEEL_MAX` 25 rad/s, about 4 turns a second and under half a spoke per frame at 60 fps. Faster would strobe, so the wheels are always seen turning forwards. This applies to the player's car and the police car (replacing D-248's cap).
- **Dev:** `--rc-wheeltest` spins the wheels on the car-select turntables, to check them side-on.
- **Status:** Accepted

### D-250 — Turbo Run: turning rim pictures at each car's measured wheel centres (all cars and trucks)
- **Date:** 2026-11-23
- **Bug (director):** the turning wheels did weird things, as if not centred. Use a wheel texture from the side pictures of the cars; the fix is needed for all cars, and trucks.
- **Cause:** D-249 rotated mesh vertices about one shared axle setting per model. The real wheels sit at different places front and rear (the police car's are 1.29 and 1.38 m from the centre), and the cylinder caught non-wheel geometry, so wheels wobbled off-centre.
- **Fix:**
  - **Measured centres:** each model is rendered side-on (`render_car_side.py`), and every wheel's rim centre and radius is measured per axle from the bright rim. The cars were checked against overlays, and the trucks found as separate rim blobs, with the false hits (a fuel tank and two body panels) dropped. They're stored in `WHEELS` as up to 6 wheels per model.
  - **Rim pictures** (`gen_rims.py`):
    - from the director's pictures: the yellow car's 9-spoke (supercar, hot hatch), the red car's 5-spoke (sports car, traffic hatchback) and the director's wheel picture (police car);
    - for each truck, its own rim cropped from its render.
  - **Shader:** `car.gdshader` draws the rim picture over each wheel's rim circle on the outward-facing sides, turned by `wheel_phase`. The model's own tyre, wheel arch and body stay untouched. The D-249 vertex rotation is removed, along with the old axle uniforms.
  - **Who turns:** the player's car, the police car (D-246/248 rate) and now every traffic car and truck, each at its own speed (capped by `WHEEL_MAX`).
- **Status:** Accepted

### D-251 — Single-screen version (Android and PC), slice 1: layout
- **Date:** 2026-11-23
- **Decision (director):** a version for Android and PC on one screen (the TABLE, with the DMD at the top of the game area), gamepad support with analog controls, and an Android touch overlay.
- **Director's answers:**
  - Same codebase, as a new layout mode.
  - No backglass.
  - **Portrait:** the DMD side to side (no black bars), the game filling the rest, touch controls at the bottom.
  - **Landscape:** the game fills the monitor, the DMD centred at the top at about 50 % of a 16:9 screen, and the TABLE UI (timer, radar...) at the sides. On 32:9 screens the game fills the monitor but the UI stays within 16:9.
  - **Racer analog:** stick steers, R2 gas, L2 brake.
  - **Touch:** translucent buttons over the game.
- **Slices:**
  1. the layout (this entry);
  2. the game area taking the screen's shape (Turbo Run landscape-native, HUD at the sides);
  3. analog gamepad;
  4. the touch overlay finished.
- **Slice 1:**
  - **Layout:** `Screens` layout `single`. Android uses it; PC chooses SINGLE SCREEN in the operator menu (LAYOUT), or `--single-preview` (with `--single-portrait` for a tall window).
  - **Portrait:** the DMD across the full width (128:32), the TABLE in the rest.
  - **Landscape:** the DMD centred at the top at half of a 16:9 width, the TABLE in the rest.
  - **Fit:** the TABLE keeps its 9:16 shape for now, so it's fitted until slice 2.
  - **Touch:** the touch buttons are a translucent bar along the bottom of the screen over the game (`TouchControls.overlay`). They're hidden while a gamepad is connected, and the layout rebuilds when one is plugged in or out.
  - **Web:** the browser build keeps its `web` layout (D-173).
- **Status:** Accepted (slice 1 of 4)

### D-252 — Single-screen version, slice 3: analog gamepad
- **Date:** 2026-11-23
- **Decision (director):** gamepad analog controls. Racer: the stick steers, the triggers are gas and brake.
- **Input:** `CabinetInput.steer_axis()` reads the left stick's X from any connected pad (deadzone 0.18, rescaled). `trigger(left/right)` reads L2 and R2 (0..1).
- **Turbo Run:**
  - **Steering:** the stick steers proportionally (`Sim.steer_axis`; the flippers still work when the stick is centred).
  - **Brake:** L2 brakes.
  - **Accelerator:** once R2 is used in a race, it's a proportional accelerator (`gas_axis`; released, the car coasts). Until then the throttle stays automatic as before.
  - **Controls mode:** using a trigger switches to the 4-button controls (own brake and shifter, D-189), like a magna press.
- **Tilt Breaker:** the paddle follows the stick's tilt proportionally (`Sim.paddle_axis`).
- **Unchanged:** all buttons (L1/R1 flippers, Cross, Circle, Square) stay as mapped (D-019).
- **Test:** half stick steers less than full stick.
- **Status:** Accepted (slice 3 of 4)

### D-253 — Turbo Run: shadows for the cars and scenery
- **Date:** 2026-11-23
- **Decision (director):** add shadows for the cars and the scenery.
- **Sun shadows:** the sun (and the moon at night, which is the same light) casts shadows: `shadow_enabled`, 2 PSSM splits over `SHADOW_DISTANCE` 140 m, soft blur, bias tuned against acne on the road.
  - **Casters:** the 3D models, meaning the player's car, police, traffic, trucks, the city's buildings (`city.gd` now casts), lamps, rocks, gantries and gates.
  - **Receivers:** the road and ground; the car shader takes shadow through its own `light()` (ATTENUATION).
  - **Strength:** `shadow_opacity` follows the light: full by day (`SHADOW_STRENGTH` 0.75), a quarter by moonlight, none in tunnels, and weaker in rain, snow and fog.
- **Blob shadows:** flat sprite props (trees, palms, bushes, houses, spectators, signs) don't cast real shadows, since billboards would throw shadows that spin with the camera. Each gets a soft dark disc flat on the ground under it instead (`_add_blobs`), sized from its height (0.8–7 m across), one MultiMesh per kind per chunk. Its darkness follows the same light. Distant buttes get none.
- **Status:** Accepted

### D-254 — Single-screen version, slice 2: Turbo Run fills the screen
- **Date:** 2026-11-23
- **Decision (director):** the game area fills the screen.
  - **Portrait:** the DMD across the top, the game in the rest, no black bars.
  - **Landscape:** the game fills the monitor, the DMD centred at the top, the HUD (timer, radar...) at the sides.
  - **32:9:** the game fills the monitor but the UI stays within 16:9.
- **Flexible TABLE** (`Screens.set_flexible`):
  - In the single layout, a game that asks (Turbo Run) gets a TABLE in the exact shape of its area. Portrait: base 1080 wide, below the DMD. Landscape: base 1080 high, the whole window, with the DMD over its top centre. It renders at the area's own pixels (at most 2× base).
  - `table_shape_changed` tells the game. The TABLE's view redraws at the new shape (it only redrew on its own resize).
  - Only the module that asked releases it (a copy made just for `get_info` used to turn it off).
  - The shell and Tilt Breaker keep the 9:16 TABLE.
- **Turbo Run:**
  - **3D view:** renders at the TABLE's shape. HD is native; 16-BIT and 8-BIT keep 480 and 270 pixels on the short side. In landscape the camera keeps its vertical field of view, so wider screens show more to the sides.
  - **UI layer** (`_ui_base`), shown centred with its aspect kept:
    - portrait: the whole TABLE;
    - landscape: a 1920×1080 area, so at most 16:9 and centred on 21:9 and 32:9;
    - car select in landscape: a 1080×1920 panel, since its art is portrait.
  - **Landscape HUD** (`_hud_layout`):
    - the clock moves under the score, left-aligned on the left;
    - stage and buttons stay right-aligned on the right;
    - the tacho goes bottom left, gear and speedo bottom right;
    - the radar lights spread out to the sides, leaving the DMD's spot (the centre 1,040 px) clear.
- **Status:** Accepted (slice 2 of 4)

### D-255 — Single screen: every screen uses the screen's shape; smaller DMD in landscape
- **Date:** 2026-11-23
- **Bug (director):** the game still rendered with vertical intent: the menu and car select were vertical strips. Also, the DMD was too big and should be 50 % of its size.
- **Default:** in the single layout the TABLE takes its area's shape by default (D-254). Tilt Breaker, whose playfield is portrait, asks for 9:16 (`Screens.want_portrait_table`) and gives it back on exit. Turbo Run applies its layout at start, since the shape may already be landscape when it begins.
- **Shell:**
  - **Picker and attract title page:** they lay themselves out for any shape (`portrait_only = false`). In landscape the game logos sit side by side, spacing is tighter, the title is smaller and the content starts below the DMD (`Screens.dmd_cover()`). The picker rebuilds itself if the shape changes.
  - **Other modes** (operator menu, initials, the loading screen): built for 1080×1920, so `Mode.add_table` puts their nodes in a 1080×1920 frame, scaled to fit and centred.
- **Car select (landscape):** the showroom renders landscape. The three turntables sit side by side, each stats card under its car, and the title below the DMD. It's in the 16:9 UI area.
- **DMD (landscape):** a quarter of a 16:9 width, half its D-251 size. Portrait keeps it across the full width, as specified.
- **Status:** Accepted

### D-256 — Single screen: gamepad mapping
- **Date:** 2026-11-23
- **Decision (director):** for the one-screen PC landscape version, connect the gamepad properly:
  - D-pad and left stick move in menus and car select, X (Cross) accepts, Circle goes back;
  - in the race the left stick steers, R2 accelerates, L1 brakes. The request also put gear shifts on R2, which clashes with the accelerator; taken as **R1 shifts**.
- **Mapping:** with the layout `single`, `CabinetInput.SINGLE_PAD` replaces the pad bindings (keyboard keys stay):

  | Action | Pad input |
  |---|---|
  | flip_l / flip_r (menu moves; steering as buttons) | D-pad left/right (13/14) and left stick X (axis 0 −/+, past 0.5) |
  | launch (accept) | Cross (0) |
  | exit (back, quit confirm) | Circle (1) |
  | start | Start/Options (6) |
  | magna_l (brake; colour on car select) | L1 (9) |
  | magna_r (gear shift; colour on car select) | R1 (10) |
  | (nothing) | R2: no longer magna_r; it's the analog accelerator (D-252) |

- **Race:** the stick's analog steering (D-252) overrides the flipper actions it also drives. Using L1, R1 or R2 switches to the 4-button controls (own brake and shifter, D-189).
- **Cabinet layouts:** unchanged (D-019).
- **Status:** Accepted

### D-257 — Single screen gamepad: Start quits
- **Date:** 2026-11-23
- **Bug (director):** there was no way to quit the game; it should be Start.
- **Change:** in `SINGLE_PAD` the Start/Options button (6) is now on EXIT, alongside Circle.
  - In a game it quits to the menu.
  - On the menu it asks to quit the app (Cross confirms).
  - Held, it opens the operator menu, as EXIT does.
- **START action:** no pad button now. Cross plays from the menu, so nothing needs it.
- **Status:** Accepted

### D-258 — R2 revs the engine on the grid
- **Date:** 2026-11-23
- **Bug (director):** R2 didn't rev the car at the start (the D-pad did). With all the buttons available, the accelerator should rev.
- **Fix:** in the countdown, the accelerator (`gas_axis`, R2 once pressed, D-252) revs the engine in proportion: the revs rise to the trigger's position and fall when it's let off. So the needle can be held in the perfect-start window with the trigger (D-118). The flippers or D-pad still rev fully, as before.
- **Test:** 60 % R2 holds the needle near 0.6 on the grid.
- **Status:** Accepted

### D-259 — The loading screen stays 2 s after loading
- **Date:** 2026-11-23
- **Bug (director):** after a game loaded, two cars appeared in the air for a second. Delay showing the game by 2 seconds before changing from the loading screen.
- **Cause:** the shader warm-up (D-178) draws copies of the game's objects (cars included) behind the loading screen. The screen and the copies were freed in the same frame, so their last frame could show.
- **Fix:** the copies are freed first, then the loading screen stays `REVEAL_DELAY` 2 s more (with its animation, D-238) before the game shows. Game input waits until it's gone; EXIT still leaves.
- **Status:** Superseded by D-278 (the 2 s; the copies still go first)

### D-260 — Single screen gamepad: Circle is BACK; Start asks before quitting
- **Date:** 2026-11-23
- **Decision (director):** Circle should not be exit, just cancel in menus. To exit the game, press Start to show a confirmation (OK / Cancel), selected with X. Supersedes D-257's Circle-as-exit.
- **New action BACK** (`CabinetInput.ACTIONS`): Circle on the single-screen pad, Escape on the keyboard. It cancels and steps back, never quits:
  - in the operator menu, it steps back like EXIT;
  - on the menu, it cancels the quit-the-app question;
  - in the in-game quit dialog, it cancels.
- **EXIT on the pad:** Start only (`SINGLE_PAD`).
  - **In a game on a single screen:** it pauses the game and shows QUIT GAME? with OK and CANCEL. CANCEL is selected first, so a stray press is safe. The flippers (D-pad, stick) choose, LAUNCH (Cross) picks, and BACK or EXIT again cancels. It covers the whole screen.
  - **Cabinet layouts:** EXIT still leaves straight away.
  - **On the menu:** Start keeps the quit-the-app question (Cross confirms).
- **Status:** Accepted

### D-261 — The loading screen covers the whole screen in landscape
- **Date:** 2026-11-23
- **Bug (director, screenshot):** three seconds after the loading jingle, in landscape on a single screen, the loading screen was a portrait strip in the middle. The warm-up copies of the cars (huge, close to the camera) and the game's attract text showed at the sides.
- **Cause:** the loading overlay went into the mode's 1080×1920 frame (D-255), which in landscape covers only the centre.
- **Fix:** a black backdrop over the whole TABLE, whatever its shape, sits under the loading content, which stays centred. It lasts through the warm-up and the reveal delay (D-259) and is freed with the overlay.
- **Status:** Accepted

### D-262 — Tilt Breaker on 16:9: the DMD on top, the game under it, full width
- **Date:** 2026-11-23
- **Decision (director):** adapt Tilt Breaker for 16:9 screens: the DMD on top, and the game area rendered under it.
- **Screens:** `want_dmd_above(on)` keeps the flexible TABLE (D-255), but in landscape it takes the area under the DMD (full width) instead of the whole window with the DMD over it. `dmd_cover()` is 0 then. Tilt Breaker asks for this, instead of D-255's 9:16 TABLE, and gives it back on exit.
- **Tilt Breaker:** its orthographic camera keeps the playfield's height (16 units), so on a wide area the playfield stays centred at the same size, and the starfield, planet and space fill the sides. The edge shields are invisible, so nothing marks the extra width. Gameplay (the field, 8.2 × 15.1) is unchanged. Its text is centre-anchored, so it fits as it is.
- **Status:** Accepted

### D-263 — Tilt Breaker: the edge shields glow faintly at rest
- **Date:** 2026-11-23
- **Decision (director):** render the side (blue) shields at 5 % even when no ball is hitting them, to make clear what the play area is on 16:9 (D-262).
- **Change:** `shield.gdshader` gains `idle`, a resting glow with the same band, edge and hex texture as a hit. The field's left, right and top edge shields use `EDGE_IDLE` 0.05; hits still flash them fully, then they fade back to the glow. The ship's own shield keeps `idle` 0, so it's unchanged. The glow shows in every layout.
- **Supersedes:** D-049's fully invisible barriers.
- **Status:** Accepted

### D-264 — Tilt Breaker: Cross charges the shot on a gamepad
- **Date:** 2026-11-23
- **Decision (director):** map X (Cross) on the gamepad to the charge shot.
- **Change:** on a single screen, LAUNCH (the pad's Cross, or Space) held during play is the charge shot, exactly like holding both flippers (`Sim.charge_held`).
  - It charges level by level, fires on release and auto-fires at maximum (D-074/D-075).
  - Only a press made while the ball is in play counts, so the press that serves the ball doesn't start charging.
  - The charging particles show for it too.
- **Unchanged:** cabinet layouts keep both flippers as the only way to charge.
- **Test:** the charge button charges the shot.
- **Status:** Accepted

### D-265 — Tilt Breaker landscape: DMD in a left box, backglass in a right box
- **Date:** 2026-11-23
- **Decision (director, marked-up screenshot):** place the DMD in the box on the left, which lets the play area be zoomed bigger, and put the backglass in the box on the right. Supersedes D-262's DMD-on-top for Tilt Breaker.
- **Screens:** `want_side_panels(on)`. In single-screen landscape the TABLE covers the whole window, so Tilt Breaker's camera, which keeps the playfield's height, draws it as tall as the window.
  - **DMD:** at 3.7 % / 27 % of the window, 26 % of its width (4:1).
  - **BACKGLASS:** the game's backglass art and effects, shown at 74 % / 31 %, 24.5 % of the width (16:9).
  - **Turbo Run:** keeps the DMD over its top centre (D-254/255).
  - **Portrait:** unchanged.
- **Status:** Accepted

### D-266 — Tilt Breaker side panels: centred, aligned, framed
- **Date:** 2026-11-23
- **Decision (director):** centre the backglass in the right side and make it 10 % bigger, align its middle with the DMD's middle, and frame the backglass and DMD with the brick texture.
- **Layout** (`Screens._place_single`, side panels):
  - **Spaces:** each panel is centred in the space beside the playfield, which is taken as 9:16 of the window's height, centred.
  - **Sizes:** the DMD is 26 % of the width (at most 86 % of its space). The backglass is 27 % (10 % bigger than D-265's 24.5 %), at 16:9.
  - **Height:** both are centred on the same line, 40 % down the window.
- **Frames:** `want_side_panels(on, frame_tex)` puts a tiled frame (1.8 % of the window height thick) behind each panel. Tilt Breaker passes its bricks' blue circuit texture (`circuit_blue.png`), drawn with hard pixels.
- **Status:** Accepted

### D-267 — Tilt Breaker: side panels clear of the play area; the logo on the start screen
- **Date:** 2026-11-23
- **Bug (director):** the panel frames overlapped the game area.
  - **Cause:** D-266 estimated the play area as 9:16 of the window's height.
  - **Fix:** Tilt Breaker reports its real play area (`Screens.set_play_half_width`): its field's half width plus `PLAY_MARGIN` 0.9 units, over the TABLE's width in its 16-unit-high orthographic view. Each panel, frame included, fits between that edge (plus a 2.5 % gap) and the window edge, shrinking if the space is narrow.
- **Decision (director):** replace the TILT BREAKER text above PRESS START at the start of the game with the game's logo. The attract screen shows `logo.png` (760×520 box, aspect kept) instead of the title in its styled font.
- **Status:** Accepted

### D-268 — PC tester build (Windows zip on a GitHub release)
- **Date:** 2026-11-23
- **Decision (director):** build a PC version in a zip to distribute to testers, upload it to GitHub, then commit, push and merge to main.
- **Build:** the Windows export templates aren't installed (downloading them needs approval), so the build is the game exported as a `.pck` (new export preset "Windows", no template needed) next to the official Godot 4.7.2 runtime, renamed `PinGames.exe`. Godot runs a same-named `.pck` beside it. Also included: `PinGames_console.exe` (the same with a log window), `README.txt` (controls), and `override.cfg`.
- **override.cfg:**
  - `pingames/default_layout = "single"`: the build starts on one screen. `Config` reads that setting, or the export feature `single`, as the layout's default.
  - `application/config/custom_user_dir_name = "PinGamesTester"`: settings and scores go to `%APPDATA%\PinGamesTester`, apart from a development install.
- **Distribution:** `PinGames-tester-2026-11-23.zip` on a GitHub release of the (private) repo, so testers need repo access.
- **Note:** the runtime is the editor binary, so the title bar says (DEBUG). A proper release build would need the export templates.
- **Status:** Accepted

### D-269 — Tilt Breaker: the edge shields' resting glow at 10 %
- **Date:** 2026-11-23
- **Decision (director):** make the barriers 10 % visible instead of 5 % (D-263), and include it in the tester build (D-268).
- **Change:** `EDGE_IDLE` 0.05 → 0.10.
- **Status:** Accepted

### D-270 — Proper Windows release build; the web uses the single-screen layouts; touch overlay check
- **Date:** 2026-11-23
- **Decision (director):** download the export templates as needed. The web version should also use the new layouts. The Android touch overlay seemed not to be added. Leave the Android and Quest APKs out of the workflow for now; build those only on request.
- **Templates:** the official Godot 4.7.2 Windows x86_64 templates (debug and release, from the engine's GitHub release, `version.txt` checked) are installed in `%APPDATA%\Godot\export_templates\4.7.2.stable`.
- **Windows build:** the "Windows" preset exports a release build: `PinGames.exe`, the `.pck` and `PinGames.console.exe`, product name PinGames. The tester zip (D-268) is rebuilt from it, with no "(DEBUG)" title, 233 MB.
- **Web:** the browser build uses the `single` layout (D-251–D-267) instead of D-173's `web` page: the game takes the page's shape, with the DMD on top or in Tilt Breaker's side panel, and the translucent touch overlay on touch screens. The page owns the canvas, so there's no window sizing there.
- **Touch overlay:** it was built in D-251 (translucent buttons along the bottom, over the game: EXIT/BRAKE/LEFT and START/LAUNCH/SHIFT/RIGHT, a HIDE toggle). It's hidden while a gamepad is connected, which is why it never showed in test runs here. `--touch` now forces it on even with a pad connected.
- **APKs:** Android and Quest builds are ad hoc, only when asked.
- **Status:** Accepted

### D-271 — Oncoming traffic avoids a crashed or stopped car
- **Date:** 2026-11-23
- **Bug (director):** after a crash, with the hero stopped, oncoming cars drove through it. They should stop or avoid it.
- **Cause:** collisions are off while the car is crashed or immune (D-125), and oncoming traffic held its lane.
- **Fix:** while the hero is crashed (`spin_t`) or below 4 m/s, an oncoming car up to `DODGE_AHEAD` 170 m ahead whose lane overlaps it swerves round. It moves across (`t.dodge`, at `DODGE_RATE` 4.5 m/s) to the side it's already on, keeping `DODGE_CLEAR` 0.7 m clearance and using the kerb if needed (else the other side), and slows to 60 %. If neither side has room, it brakes to a stop `WAIT_GAP` 5 m short. Once the hero is moving again, it eases back into its lane. Same-direction traffic already waits behind (D-223).
- **Test:** an oncoming car never overlaps a car crashed in its lane.
- **Status:** Accepted

### D-272 — The web app applies new versions by itself
- **Report (director):** Edge on Android still showed the 3-screen web layout with the buttons at the sides, after D-270 was deployed.
- **Cause:** the PWA's service worker (D-176) serves the cached build. A new version installs in the background but only takes over once every tab and the installed app are fully closed. The server had the new build (`no-cache`, new `CACHE_VERSION`).
- **Fix:** on the web, the shell listens for `JavaScriptBridge.pwa_update_available` (and checks `pwa_needs_update()` at start). When a new version is waiting, it calls `pwa_update()`, which activates it and reloads: at once on the menus, or when the player returns to the menu if a game is running.
- **Note:** this code only arrives with the update itself, so getting off the old cached version takes one manual step: fully close the app or tab and reopen it, or clear the site's data.
- **Status:** Accepted

### D-273 — Touch overlay: round buttons, all one size, more visible
- **Date:** 2026-11-23
- **Decision (director):** make the Android buttons round and slightly more visible, all the same size on screen.
- **Shape:** in the overlay (`TouchControls.overlay`, single layout), every button is a circle of one size: four to a column in the bottom bar (42 % of the height in portrait, 60 % in landscape), at most 17 % of the short side, sitting at the bar's bottom. The empty slot on the left keeps the two columns level.
- **Visibility:** idle fill 32 % (was 18 %), border 70 % (was 45 %) and 4 px wide; pressed 55 %.
- **Labels:** sized in the dot font so the longest (6 letters) fits across the circle, and scaled down further on tiny screens.
- **Unchanged:** the side-column style for other layouts.
- **Status:** Accepted

### D-274 — Tilt Breaker: the resting edge glow really at 10 %
- **Date:** 2026-11-23
- **Bug (director):** the walls were more invisible than before; they should have been more visible after going from 5 % to 10 % (D-269).
- **Cause:** with additive blending the shader's light was colour × a × alpha (= a), so the resting glow came out squared: 10 % showed as 1 % (and 5 % as 0.25 %).
- **Fix:** the shader writes its light straight, with alpha 1. A hit keeps exactly its old look (2.5 × a × a), and the resting glow is `idle` (10 %) of the shield colour.
- **Status:** Accepted

### D-275 — Tilt Breaker: the ship enters each level centred; no drop of the power-up you have
- **Date:** 2026-11-23
- **Decisions (director):** the paddle always flies into the horizontal centre of the level, and the power-up you currently have can't spawn again.
- **Ship:** the level-clear outro glided the ship to the centre only in the view, while the sim kept its old position, so the next level's ship rose in where the last one had been. `Sim.next_level` now puts the paddle in the field's centre, standing still.
- **Power-ups:** drops pick from every kind except the active one (`random_powerup_kind`). With none active, all six can drop.
- **Test:** covers both.
- **Status:** Accepted

### D-276 — Bezel on the side-panel frames
- **Date:** 2026-11-23
- **Decision (director):** add a bezel effect to the DMD and backglass frames (D-266).
- **Shader:** `core/ui/bezel_frame.gdshader` draws each frame: the frame texture tiled (a tile is 3× the frame's thickness) and darkened slightly, with a raised bezel.
  - **Outer edge:** a third of the band lit along the top and left, shaded along the bottom and right.
  - **Inner lip:** the reverse, as if the screen sits recessed.
  - **Seam:** dark where the frame meets the screen.
- **Thickness:** the frame is 2.6 % of the window height (was 1.8 %), so the bevel reads.
- **Status:** Accepted

### D-277 — After game over, back to the game's PRESS START
- **Date:** 2026-11-23
- **Decision (director):** on game over, don't go back to the game selection; go back to PRESS START in the game.
- **Change:** `Shell.return_to_game(id)`: after GAME OVER, or after the high-score initials, the shell restarts that game's mode, which opens on its own attract / PRESS START screen. Its assets are already loaded, so there's no loading screen.
- **Credits:** a game's START plays straight away, so the next game's credit is taken here. With no credit left (not free play), it goes to the picker, which shows INSERT COIN.
- **Unchanged:** EXIT during a game still leaves to the picker.
- **Status:** Accepted

### D-278 — Optimisation pass: loading, stutter, Android, transitions
- **Date:** 2026-11-23
- **Decision (director):** optimise the game without sacrificing graphics quality: loading times, stutter from loading while in-game, Android performance, and smooth transitions between menus and game. During the work: the look is retro, so the model textures don't need their fidelity; cars and scenery are flat or cel-shaded (sprites excepted).
- **Measured first** (desktop, windowed dev run, HD): opening Turbo Run took about 11.7 s (4.9 s loading files, 2.6 s building the game, 2.2 s warm-up, 2 s hold) and Tilt Breaker 4.4 s. Every return to PRESS START (D-277) rebuilt the game with no loading screen, a freeze of about 2.5 s in Turbo Run.
- **Causes and fixes:**
  - **Dot-matrix UI fonts** (`core/ui/dot_text.gd`, D-232): each text size was drawn dot by dot, pixel by pixel, in script the first time it was used: up to 0.7 s per size (2.7 s at 2× render scale). This was most of the HUD's build time and a hitch in every menu the first time. Each dot is now drawn once and stamped (`Image.blend_rect`): 50–100× faster. The atlases match the old ones to within 2/255 per channel.
  - **HD car textures:** all textures were imported lossless, including the 8192 px hot hatch albedo and four 4096 px ones (about 500–650 MB of video memory by their sizes, 0.9 s to load for the hot hatch alone). The seven `HD_TEXTURES` are now limited to 2048 px and GPU-compressed at high quality (BPTC on desktop, ASTC on mobile), with mipmaps. Side-by-side HD screenshots of the cars show no visible difference. The 8K texture's import went from 55 MB to 5.6 MB. Pixel-art (16-BIT/8-BIT) textures and all sprites stay lossless, since block compression would show on them.
  - **Loading on worker threads** (`GameMode._preload`): every file is requested with `ResourceLoader.load_threaded_request` at once and polled each frame. The browser build has no threads and keeps the old loop.
  - **Synthesized sounds:** a game's `SOUNDS` table (0.7 s of script synthesis in Turbo Run's start) is made on worker threads during the loading screen (`Synth.begin_many` / `finish_many`). Turbo Run's looping sounds (engine, wind, skid, siren, rain) and its cars' outline meshes are kept for the session, so a restart doesn't rebuild them.
  - **Loading animation:** Turbo Run's dot panel redrew 4,096 circles a frame (about 50 ms), which slowed everything running behind it, the warm-up included. It's now one tiled dot picture plus tinted dots.
  - **Reveal** (supersedes the 2 s of D-259): the warm-up copies are hidden and freed, the loading screen stays 8 frames (at least 0.25 s), then fades out over 0.35 s. Captured frames show no copies from the first frame after they're hidden. If floating cars ever show again, raise `REVEAL_FRAMES`.
- **Transitions:** every change of shell mode (menu, game, initials, operator) fades up from black over 0.3 s on the TABLE and BACKGLASS (`Shell._fade_in`). The new screen is live under the cover, so input and timing don't change.
- **Android / single screen:** the BACKGLASS viewport isn't rendered while the single layout doesn't show it (only Tilt Breaker's landscape side panels do). The texture and font changes above matter most there: far less memory, and no multi-second script stalls.
- **Web preset:** `vram_texture_compression/for_mobile=true`, so phones get the ASTC/ETC2 versions of the compressed car textures instead of decompressing BPTC at load.
- **Result** (same desktop runs): Turbo Run opens in about 2.4 s and Tilt Breaker in 1.8 s. A restart after game over takes 84 ms (Turbo Run) and 7 ms (Tilt Breaker). A 70 s race holds 60 fps with no frame over 80 ms; uncapped it runs at 350–500 fps.
- **Not measured:** no Android device was attached, so the Android gains are inferred from the desktop numbers and memory sizes. Run with `--log-perf` there to check.
- **Tools:** `--log-perf` (`?log-perf`) prints the frame rate, worst frame, draw calls, primitives and video memory every 2 s. `scripts/tools/measure_load.gd <game>` times each file a loading screen loads. The shell log now gives the load, start, warm-up and shown times.
- **Test:** sounds made in a batch are the ones `Synth.make` returns.
- **Status:** Accepted

### D-279 — Touch overlay: game-quality buttons
- **Date:** 2026-11-23
- **Decision (director):** make the web touchscreen buttons proper Google Play store game UI level, not simple unappealing circles.
- **Look** (`core/ui/touch_button.gd` + `touch_button.gdshader`, the overlay of the single layout: web and Android): each button is a shaded glass disc in its colour with a bevelled rim (bright at the top, deep below), a gloss highlight, a soft drop shadow and a glow. It's drawn by a shader, so it stays smooth at any size.
- **Icons**, in white over the glass, with the label small underneath: double arrowheads for LEFT / RIGHT, an arrow off a base line for LAUNCH, a play triangle for START, a cross for EXIT, a spark for the magna saves. A game can swap icons with the labels (`set_labels(labels, icons)`): Turbo Run shows the brake-lamp sign for BRAKE and a gear lever for SHIFT.
- **Feel:** a held button sinks (7 % smaller), fills with its colour and its glow flares, easing in over 0.05 s and out over 0.16 s. A touch gives a 12 ms vibration where the device supports it.
- **Placement:** the buttons keep D-273's one size and D-220's slots, but stand off the screen's edges (3.5 % of the short side) with wider gaps, so nothing sits against a rounded corner and the shadows have room.
- **Unchanged:** the side-column style of the old `web` page layout, and the HIDE toggle.
- **Checked:** landscape (Turbo Run) and portrait (Tilt Breaker) previews, the latter under the Compatibility renderer the browser uses. Not checked on a real phone.
- **Status:** Accepted

### D-280 — Turbo Run car select keeps its shape on any screen
- **Date:** 2026-11-23
- **Bug (director, phone screenshot):** in the Android browser, in portrait, the car select was stretched sideways: flattened turntables and cars, and the third stats card cut off.
- **Cause:** the showroom is laid out for exactly 1080×1920 (or 1920×1080 in landscape), but in the single layout the portrait TABLE is whatever is left under the DMD (about 1080×1264 on that phone). The 3D view was stretched to fill it, and the cards kept their 1920-high positions.
- **Fix** (`games/racer/showroom.gd`): the 3D view, title and cards sit in a holder of the layout's own size, scaled to fit the screen and centred; the sky backdrop still fills the whole area behind it.
- **Dev:** `--single-size=WxH` opens the single-screen preview at any size (it is still limited to the monitor's usable area).
- **Known, not changed:** in a nearly square landscape area the UI layer's 16:9 box leaves black bands above and below the car select.
- **Checked:** portrait 450×676 and landscape 1280×720 previews. Not checked on the phone.
- **Status:** Accepted

### D-281 — Touch overlay: quieter, no START / LAUNCH buttons, EXIT at the top
- **Date:** 2026-11-23
- **Decision (director):** make the touch buttons more transparent and less intrusive. The LAUNCH and START buttons are redundant on a touchscreen. The EXIT button can go at the top of the screen.
- **Tap the game:** in the overlay (single layout: web and Android), a touch anywhere on the game that isn't a button is LAUNCH, held for as long as the finger stays (Tilt Breaker's charge shot, D-264). Every screen that takes START also takes LAUNCH (picker, attract screens, menus, initials, the quit dialog), so START needs no button. This replaces the overlay's use of the TABLE halves as flipper pads (D-176); LEFT and RIGHT are the flippers.
- **Buttons left:** MAGNA (BRAKE / SHIFT in Turbo Run) above LEFT and RIGHT at the bottom corners.
- **EXIT:** a small button (62 % of the others' size, the cross only) in the top left corner, opposite the HIDE toggle.
- **Quieter at rest** (amends D-279): the glass is 22 % opaque (was 55 %), the rim 50 %, the shadow and glow much lighter, icons and labels at about 60 %. A held button still fills with colour and lights up fully.
- **Unchanged:** the side-column style of the old `web` page layout keeps all its buttons and the flipper pads.
- **Checked:** landscape (Turbo Run) and portrait (the menu and Tilt Breaker) previews; a tap on the menu starts the game. Not checked on a real phone.
- **Status:** Superseded by D-282 (the layout and tap-to-launch; the quieter look and the EXIT button stay)

### D-282 — Touch overlay: the bottom half of the screen is the flippers
- **Date:** 2026-11-23
- **Decision (director):** make the bottom half of the screen the LEFT and RIGHT flippers, and only add buttons for EXIT and LAUNCH in the top half, glass-like and unintrusive. At the start of the game, show a message and an overlay pointing out which areas are the LEFT and RIGHT flippers. Supersedes D-281's layout (magna buttons above flipper buttons, tap anywhere for LAUNCH).
- **Flippers** (`core/ui/touch_zones.gd`, the overlay of the single layout: web and Android): a touch in the bottom half of the screen holds LEFT on its left half and RIGHT on its right half. Each finger is tracked, so both can be held, and a finger sliding across changes side. Nothing is drawn there in play except a faint blue light rising from the bottom of a held side.
- **Buttons:** only two, in the quiet glass style (D-279, D-281): EXIT, the small cross in the top left corner, and LAUNCH at the right edge just above the middle of the screen, within a thumb's reach. LAUNCH does everything START does. A touch elsewhere in the top half does nothing.
- **Magna saves:** no touch control. Turbo Run stays in its automatic 2-button mode on touch (no BRAKE or SHIFT), and Tilt Breaker has no dash there (D-007: two flippers and LAUNCH are enough).
- **Hint:** when the overlay first appears (the menu) and each time a game starts (`GameMode` calls `show_hint` through the `touch_controls` group), the two areas show for 4 s as dark glass panels with a blue edge, an arrow and LEFT / RIGHT, with "TOUCH THE LOWER HALF OF THE SCREEN FOR THE FLIPPERS" above them. Touching an area fades them out sooner.
- **HIDE** still hides the buttons and turns the touch areas off.
- **Unchanged:** the side-column style of the old `web` page layout.
- **Checked:** landscape (Turbo Run) and portrait (menu) previews with mouse clicks. Not checked on a real phone.
- **Status:** Accepted

### D-283 — Turbo Run on phones: sound cuts, frame rate, touch help
- **Date:** 2026-11-23
- **Reports (director, phone browser):** Turbo Run still stutters a bit and the sound cuts. The attract screen's help still names the magna saves, which the touch overlay no longer has (D-282).
- **Measured:** the browser build in desktop Edge holds a steady frame rate in a race (one 141 ms frame in 40 s), so nothing in the race stalls by itself; the phone simply has less to spare. No phone was attached, so the fixes below are aimed at the known costs, not measured on the device.
- **Why the sound cuts:** the browser build has no threads, so sound is mixed on the game's own thread (D-175). Any frame longer than the sound buffer (about 46 ms) leaves a gap.
- **Sound fixes:**
  - `audio/driver/output_latency.web = 100` (was the default 50): the buffer is about twice as long (93 ms), so a slow frame no longer empties it. Sounds start about 50 ms later in the browser.
  - The tunnel reverb (D-127) ran for the whole race at zero level. It is now switched on only in tunnels.
  - Turbo Run's loops (engine, whine, wind, skid, siren, passing cars) are paused while too quiet to hear (under -58 dB), so the mixer skips them. In the menus that is all of them.
- **Frame rate** (browser and Android only; cabinets and the PC build are untouched): in HD, if a race averages under about 48 fps for 4 s, the world's quality goes down one step, and stays there for the session: 4× anti-aliasing → 2× → none at 85 % resolution → 70 % → 58 %. The HUD and touch controls stay at full resolution. 16-BIT and 8-BIT already render small and don't change. `--rc-auto-quality` turns this on in a dev run and `--rc-full-quality` turns it off anywhere.
- **Touch help:** with the touch overlay on, Turbo Run is always in its 2-button mode (the operator's 4-button setting is ignored there), and uses shorter texts: the attract help (`RC_HOW_TO_TOUCH`) and the car select hint without the magna colour change (`RC_SELECT_HINT_TOUCH`). Gears are still shifted by holding both sides.
- **Not done:** a threaded browser build would mix sound off the game's thread, the complete cure for cuts. It needs cross-origin isolation on the server and can't be tested here on a phone; proposed to the director.
- **Checked:** the quality steps by capping a dev run at 30 fps (all four steps taken; the lowest still looks right); the touch attract screen. Not checked on a phone.
- **Status:** Accepted

### D-284 — Local 2-player: plan, and slice 1 (input)
- **Date:** 2026-11-23
- **Decision (director), on branch `two-player`:** 2-player options.
  - **Where:** landscape screens only, with a keyboard or gamepads; local multiplayer only.
  - **Tilt Breaker:** two paddles, offset slightly vertically so they don't collide. Shared 3 lives, separate power-ups and energy bars, shared score. A wider play area and levels made for two.
  - **Turbo Run:** side-by-side split-screen racing. Each player chooses a car. The first to reach the end of stage 10 wins, with no time limit.
- **Director's answers:**
  - **Controls:** a gamepad per player; one pad alone is P2 with the keyboard as P1; keyboard only splits between the two.
  - **Choosing 2P:** a 1 PLAYER / 2 PLAYERS choice in each game after PRESS START, shown only when 2P is possible.
  - **Turbo Run 2P keeps:** traffic, police chases, weather and time of day, and each half shows the other car (they can bump).
  - **Tilt Breaker 2P:** one shared ball; a drain costs a shared life.
- **Slices:** 1. input (this entry); 2. Tilt Breaker 2P; 3. Turbo Run 2P.
- **Slice 1** (`CabinetInput`):
  - **Actions:** player 2 has `p2_flip_l`, `p2_flip_r`, `p2_launch`, `p2_magna_l`, `p2_magna_r`.
  - **`set_two_player(on)`** rebinds:
    - two pads: pad 1 drives only P1's per-player actions and pad 2 only P2's (the `SINGLE_PAD` mapping, D-256);
    - one pad: P2, with the keyboard as P1;
    - none: the keyboard splits, P1 on arrows / Space / Ctrl and P2 on A / D / W / Q / E.
  - **Shared:** EXIT, START and BACK stay on every device.
  - **Pads coming and going:** a pad connecting or disconnecting rebinds.
  - **Analog:** `steer_axis(player)` and `trigger(right, player)` read that player's pad.
  - **Signals:** player 2's presses and releases come through `action_pressed` / `action_released` like the others.
  - **Availability:** `two_player_possible()` is true on a landscape single screen, except touch-only devices (web or Android) without two pads.
- **Test:** player 2's actions and keys.
- **Status:** Accepted (slice 1 of 3)

### D-285 — Tilt Breaker 2P, part 1: the simulation
- **Date:** 2026-11-23
- **Decision (director):** D-284's Tilt Breaker 2P: two paddles slightly offset vertically so they don't collide, shared 3 lives, separate power-ups and energy bars, shared score, a wider field and levels for two. The director chose one shared ball; a drain costs a shared life.
- **Field:** `Sim.setup_two`. `FIELD_2P` is 14.16 wide (1.73× the 1P field), with 19 columns at the 1P brick width.
- **Levels:** `level2p_01..10.txt` are generated from the 1P levels: their 11 columns in the middle, with 4 edge columns mirrored out to each side, so patterns carry across. The director may edit them.
- **Ships:** they start in the middle of each half. Player 2's ship flies `P2_LIFT` 0.6 higher, so the ships pass each other.
- **Per-ship state** (`PLAYER_FIELDS`: position, speed, height, dash, power-up, shield, energy, charge, invulnerability, stick) is swapped in with `_use(i)`, so the 1P code runs unchanged for whichever ship is live. `player_get(i, field)` reads either ship. `step_two(dt, p1, p2)` takes each player's [left, right, launch, dash].
- **Shared:** the ball (and Bounce extras), lives, score, bricks and enemies.
- **The ball:** it bounces off either ship (P1 checked first) and their Lightspeed ghosts, and either ship's shield saves it.
- **Power-ups:** a capsule goes to the ship that catches it (`powerup_collect` names the ship). A drop is never a kind either ship already has (D-275).
- **Enemies:** a collision destroys that ship, which costs a shared life.
- **A drain:** a shared life lost; both ships' power-ups end and their energy refills, and the serve passes to the other player (`server`).
- **Next level:** both ships return to their halves with full energy.
- **1P:** unchanged. All the existing tests pass.
- **Tests:** a wider field and levels, the offset ships, each player moving only their own ship, per-ship power-ups, and a drain costing a shared life and passing the serve.
- **Status:** Accepted (part 1; the view and the 1P/2P choice follow)

### D-286 — Tilt Breaker 2P, part 2: the view and the 1P/2P choice
- **Date:** 2026-11-23
- **Decision:** completes D-285 on screen.
- **The choice:** when `CabinetInput.two_player_possible()` (single landscape screen, keyboard or pads, D-284), PRESS START opens 1 PLAYER / 2 PLAYERS (flippers choose, Launch confirms), then the difficulty as before. Otherwise the choice is skipped.
- **Going 2P:** choosing 2 PLAYERS turns on player 2's controls and starts the 2P simulation on the wide field. It rebuilds the bricks, the edge shields and the shield barrier for the wide field, and builds a second ship (warm key light).
- **The view's ship state:** like the simulation's, one ship's nodes and view state (`VIEW_FIELDS`) are live at a time, swapped by `_view_use(i)`, which also swaps the simulation. `_animate_ship` (position, banking, engines, blinking, shield flash, recoil, charge glow, Lightspeed ghosts, recharge flash) runs once per ship. Each event is shown on its own ship (`Sim.event_ship`, the ship named in `paddle`/`powerup_collect`, the server for `serve`).
- **Intro and outro:** both ships fly in together; at a level's end each settles in the middle of its half and lifts off.
- **The HUD:** each player's energy bar shows at the bottom corners of the TABLE (P1 blue, P2 orange), coloured by their power-up and labelled with its letter. The DMD shows the shared score and lives; at the start it reads "2 PLAYERS".
- **P2 controls:** `p2_flip_l` / `p2_flip_r` move, `p2_launch` fires and charges, and `p2_magna_*` dash. P2's stick steers (`steer_axis(1)`).
- **Leaving the game:** turns 2P input off again.
- **Dev:** `--tb-2p` starts straight in 2P. `--screenshot-delay` counts frames, not seconds.
- **1P:** unchanged.
- **Status:** Accepted

### D-287 — Tilt Breaker 2P: two power bars on the DMD
- **Date:** 2026-11-23
- **Decision (director):** in 2-player Tilt Breaker the DMD shows both players' power bars.
- **Layout:** `Dmd.show_status_two` keeps the shared score (top) and lives (bottom left). P1's compact 3-cell bar comes after the lives, P2's is at the right edge, and the level (`L1`) sits between them.
- **Badges:** each bar's badge slot shows that player's power-up letter in its colour, or the player's number (dim) when they have none.
- **Per player:** the bar hides for Lightspeed or Shield (as in 1P), and each player's LOW warning blinks in their own bar (`_low_power_t` is per ship).
- **Drawing:** `_draw_bar` takes an optional cell width and right edge; 1P is unchanged.
- **Status:** Accepted

### D-288 — Turbo Run 2P, part 1: the simulation
- **Date:** 2026-11-23
- **Decision (director, D-284):** split-screen racing. Each player chooses a car; the first to the end of stage 10 wins, with no time limit. Traffic, police chases, weather and time of day stay, and the other player's car is visible and can be bumped.
- **One shared simulation, as in Tilt Breaker (D-285):**
  - Each player's car state (`PLAYER_FIELDS`: position, speed, gear, drift, nitro and canisters, police, crash, checkpoints, score, …) is swapped in with `_use(i)`, so the 1-player code runs unchanged for whichever car is live.
  - `setup_two(seed, cars)` puts both cars side by side on the grid. `step_two(dt, inputs)` steps each player and tags each event with its player (`event_player`).
  - `start_at_stage(n)` moves both cars to stage n's start.
- **Shared:** the track, the traffic and the random stream.
- **Per player:** police chases and nitro canisters.
- **Traffic:**
  - It moves once per step (`_move_traffic`), reacting to both players: it yields to either player's police, waits behind either one's crash, and dodges either one when they're stopped.
  - Each player's pass handles that player's contacts, passes, near misses and high beams (their own `last_ds` / `flashed`).
  - Cars are removed only when out of range of both players. Spawns count the cars near the current player, and never appear in sight of the other player (−80…400 m around them).
- **Player-to-player contact (`_rival_contact`):** side by side, both bounce apart and turn away (as with traffic, D-239). Nose to tail, the car behind slows to the front car's speed and the front one gets a nudge.
- **No clock:** each player's clock is frozen.
- **The finish:**
  - The first player across the line is the `winner` (event `winner`).
  - The race is over (`race_over`) when both have stopped, or `WIN_WAIT` 8 s after the winner crossed.
  - Crossing the line again does nothing.
- **1P:** unchanged. All the existing tests pass, plus new tests for the grid, separate steering, no clock, the side-swipe, the winner and the race's end.
- **Status:** Accepted (part 1; the split-screen view follows)

### D-289 — Turbo Run 2P, part 2: split screen
- **Date:** 2026-11-23
- **Decision:** the screen side of D-288.
- **The choice:** when `CabinetInput.two_player_possible()`, PRESS START opens 1 PLAYER / 2 PLAYERS, then graphics, start stage and car select as before. In 2P, car select runs twice ("PLAYER n: CHOOSE YOUR CAR"; P2 may use their own controls). The two cars are never painted identically: the same car and colour gets the next paint.
- **Two views, one race:**
  - The module (player 1's view) splits the TABLE into two halves with a black line. It moves its own nodes into the left half and adds a second copy of the game script as a child (player 2's view, `_role = 1`) in the right half.
  - Each view is the full 1P view: its own 3D world (the game already renders into its own viewport), camera, chunks, weather, sky, sun, fog, HUD and engine sounds. It draws the shared simulation from its own player's car (`sim._use(_role)` each frame).
  - `add_to_table`, `_table_base` and `_table_px` give each view its half. Each half has a portrait-like shape, so it uses the portrait HUD layout.
- **Stepping:** player 1's view steps the race with both players' controls (`_read_input` per view: flippers, stick, triggers, brake), then each view shows its own player's events plus the shared ones. P2's magna buttons go to P2's view (manual brake/shift).
- **The other car:** drawn in each view with its model and colour, drift yaw, side-impact sway, crash spin or slew, turning wheels and night lights.
- **Owned by player 1's view only:** the DMD (other DMD calls go to a quiet stand-in), music (it follows player 1's stage), the backglass, the tunnel reverb, and the shared lamp/sprite night levels and city lights (shared materials, so they follow player 1's time of day).
- **HUD:** POSITION (1ST/2ND) replaces TIME.
- **DMD:** "P1 speed / stage" on the left and "P2 speed / stage" on the right, plus a strip with stage ticks and both cars' places in the race (P1 yellow, P2 cyan).
- **The finish:**
  - The finisher's half shows "WINNER!" or "2ND". The other half shows "PLAYER n WINS", and so does the DMD.
  - The finale shows each half's place, player and distance, without scores.
  - Then back to PRESS START with no high-score entry (`finished([])`). Leaving the game turns 2P input off.
- **Dev:** `--rc-2p` (`--rc-car2=N`) starts straight in 2P. `--rc-autopilot` drives both cars.
- **1P:** unchanged.
- **Status:** Accepted

### D-290 — Turbo Run 2P: a tag over the other player's car when it's ahead
- **Date:** 2026-11-23
- **Decision (director):** each half shows the other player's tag (`P1` / `P2` in red, outlined) over a red down-pointing triangle above their car. It shows only while that car is ahead (3–600 m) and in line of sight.
- **How:**
  - The tag is a billboarded Label3D and Sprite3D (the triangle is drawn at runtime). Both are fixed-size on screen and pixel-crisp, with the triangle's tip 2.3 m above the road over the car.
  - They're drawn with the depth test, so hills, tunnels, buildings and traffic in the way hide the tag: that gives the line of sight without ray casts.
- **Status:** Accepted

### D-291 — Turbo Run 2P: a DMD per player, no radar lights, half-size gauges
- **Date:** 2026-11-23
- **Decision (director):** in a 2-player race:
  - **A DMD for each player.** The single screen's shared DMD box is hidden (`Screens.show_single_dmd(false)`; shown again on leaving). Each half shows its own DMD at its top centre, 480 base px wide (half a half: the single screen's DMD is a quarter of 16:9).
  - Player 1's DMD is the `Dmd` autoload. Player 2's view makes its own instance of `core/dmd/dmd.gd`. Each shows the full 1P content for its player: REV UP, the dash, police chase, radar, and the crash/nitro/shift animations with that player's car sprite.
  - Custom DMD frames draw from their view's player (`_dmd_custom` makes that car live first). D-289's quiet stand-in and shared two-player frame are gone.
  - "PLAYER n WINS" shows on both DMDs.
  - **No radar lights** along the top (the DMD's radar and beeps are enough). The radar bar is hidden with `modulate.a` in 2P; 1P is unchanged.
  - **The bottom gauges at half size** (`_hud_compact`). `Dial.set_radius` halves the tachometer and speedometer, and their number labels keep their text size, with every other number shown so the smaller arc isn't crowded. The shift lamp scales down, and the gear lever is drawn at half size. The RPM/MPH captions and the digital speed keep their size.
- **Status:** Accepted

### D-292 — Turbo Run: player 2's own default colour; dust and sparks on vehicle collisions
- **Date:** 2026-11-23
- **Decision (director):**
  - **Player 2's default colour differs from player 1's.**
    - P2 has their own paints per car (`_car_paint_p2`, starting at the second paint), so their car comes in another colour by default.
    - The car select and their magna repaint use P2's paints.
    - D-289's rule still applies on top: the same car and paint as P1 gets the next paint.
  - **Dust and sparks on every vehicle collision:** a player and traffic (bumps, side-swipes, crashes into a car or truck), the two players, and a player and the police (rams either way). Crashes into roadside objects don't count.
    - Each view shows every collision near it, whichever player it was. The burst sits at the contact point (halfway between the two vehicles; ahead of the car for a crash) and stays in the world, so at speed the cars leave it behind.
    - **Sparks:** small round dots, white-yellow to orange to red, flying up and falling under gravity.
    - **Dust:** soft puffs in the road-dust colour that drift up and grow.
    - Crashes give a bigger burst.
- **Particles:** `CPUParticles3D` (GPU particles don't move in our TABLE viewports). Fired with `restart()` after placing them, with no shadows. Setting `emitting = true` left an inactive particle drawn as a black square at the emitter and could hide the sparks entirely.
- **Dev:** `--rc-burst` fires a burst in front of the car every half second.
- **Status:** Accepted

### D-293 — Turbo Run 2P: the speedo in the corner, smaller gears, a bar tachometer
- **Date:** 2026-11-23
- **Decision (director):** in a 2-player race, each half's bottom HUD is:
  - **The speedo** in that player's bottom right corner (the bottom row right-aligned).
  - **The gear lever** beside it at 0.4 size (D-291 had 0.5), with a gap so its H/L letters stay clear of the speedo.
  - **The tachometer as a horizontal bar** under the speedo's MPH caption, replacing the round tacho (hidden in 2P): 20 segments, yellow, green in the perfect-shift band (the perfect-start band on the grid), and red from the redline (7/8). Unlit segments are dimmed in the same colours.
- 1P is unchanged.
- **Status:** Accepted

### D-294 — Turbo Run 2P: the shifter at its small size, level with the speedo
- **Date:** 2026-11-23
- **Decision (director):** the 2P shifter was too big and ran off the bottom of the screen. It should line up with the speedo + tacho.
- **Cause:** a container resets its children's scale on every layout, so D-291/D-293's scaled lever went back to full size (150×210) after the first re-layout.
- **Fix:**
  - The lever now sits in a plain holder Control (the container sizes the holder, not the lever) at `GEAR_COMPACT` 0.4.
  - The gear column is as tall as the speedo + MPH + tach bar block and centres the lever on it (`SIZE_SHRINK_END`, `ALIGNMENT_CENTER`).
- **Status:** Accepted

### D-295 — Turbo Run 2P: the shifter beside the speedo, 50% bigger
- **Date:** 2026-11-23
- **Decision (director):** the 2P shifter goes right next to the speedo, 50% bigger (`GEAR_COMPACT` 0.4 → 0.6).
- **The gap came from widths left over from the full-size HUD:**
  - the row's 36 px separation (now 6);
  - the gear column's 90 px minimum (now none);
  - the nitro strip under the lever, 160 px wide (now the lever's width, with its fill scaled to the strip's width);
  - the tach bar, 40 px wider than the speedo (now the speedo's width), which pushed the speedo right.
- The lever sits hard against the speedo (`SIZE_SHRINK_END`).
- **Status:** Accepted

### D-296 — Turbo Run 2P: the gauge block 25% bigger
- **Date:** 2026-11-23
- **Decision (director):** the 2P bottom-right gauge block is 25% bigger: the speedo (`COMPACT` 0.5 → 0.625 of the full dial), the shifter (`GEAR_COMPACT` 0.6 → 0.75) and the tach bar (18 → 22 px high, the speedo's width).
- The text (dial numbers, MPH, digital speed) was already full size and stays as it is (PinPixel sizes snap to multiples of 12, D-060).
- **Status:** Accepted

### D-297 — Turbo Run 2P: the REV! hand points at the bar tachometer
- **Date:** 2026-11-24
- **Decision (director):** in 2P the countdown's REV! hand (D-197, D-209) pointed at thin air: the round tacho it aims at is hidden there (D-293).
- **Fix:** with the bar tachometer, the hand turns 90° counter-clockwise to point down. Its fingertip sits just above the bar's green start band and pokes down at it, with REV! to its left. 1P is unchanged.
- **Status:** Accepted

### D-298 — Turbo Run: a police car parked behind each speed camera
- **Date:** 2026-11-24
- **Decision (director):** each speed camera has a police car parked behind it, side on with its nose to the road. It's scenery only: chases still start as before when a camera catches you speeding (D-135, D-156).
- **How:** built with the camera's road chunk. It's the police model (lights off), 4.5 m further out than the camera and 4 m before it along the road.
- **Dev:** `--rc-at-trap[=N]` starts N m (default 45) before the next speed camera.
- **Status:** Accepted

### D-299 — Turbo Run: no steering while sliding to a stop
- **Date:** 2026-11-24
- **Decision (director):** when time runs out (and past the finish line), the car's slide to a stop ignores the player's steering, flippers and stick. Before, it could be steered and looked like it was sliding sideways on ice.
- A checkpoint reached on momentum still saves the race (D-103).
- **Status:** Accepted

### D-300 — Turbo Run: the checkpoint time bonus decays more slowly
- **Date:** 2026-11-24
- **Problem (director):** a run with no crashes until city 2 (stage 7), then one crash plus a bust, missed the next checkpoint with the normal car.
- **Measured:** the sim's autopilot, with traffic contact off (a clean drive), takes about 30 s per stage in the normal car. With the checkpoint bonus at 34 − 2 s per checkpoint and a floor of 20 s (D-101, D-183), the bonuses fell below a stage's time from stage 5. The clean drive ran out of time in stage 6 or 7 with zero crashes, so any mistake there was fatal.
- **Change:** `BONUS_DECAY` 2 → 1 s per checkpoint, `BONUS_FLOOR` 20 → 28 s. The normal car's bonuses are now 33, 32, 31, 30, 29, then 28.
- **Result:** the clean drive finishes with 3–5 s to spare (three seeds), with a 9–19 s buffer through the middle stages. A player using nitro and perfect shifts gains more. One crash plus a bust (~15 s) mid-race is survivable; several aren't.
- **The other cars:** their per-car extras (D-183: easy +10, hard −4) apply to the floor as before.
- **Status:** Accepted

### D-301 — Turbo Run: the radio (music select) after car select
- **Date:** 2026-11-24
- **Decision (director):** after the car select (both players' in 2P), a music select screen: a mock-up radio in 16-bit art style, with a dial, the song titles scrolling on an LCD and a 90s-style graphic equaliser. The chosen song plays for the whole run.
- **The radio** (`games/racer/radio.gd`) is drawn flat in code in the UI layer, so 8-BIT/16-BIT get real pixels:
  - a bevelled dark body with a speaker grille each side (their cone caps thump with the bass);
  - a dark LCD with scan lines, a glass glint, FM / ST, the frequency, the title scrolling in cyan dot-matrix text ("SONG  -  BOGART VGM"), and a 12-band, 10-segment equaliser (green / yellow / red, falling peaks);
  - a cream backlit tuning dial (88–108 MHz) with the five stations marked and a red needle that slides to the chosen one;
  - five preset buttons (the chosen one pressed in, its lamp lit);
  - VOL and TUNE knobs (TUNE turns with the needle) and a "TURBO FM STEREO" badge.
- **The equaliser:** follows the music through a spectrum analyser added to the Music bus while the radio shows (12 log-spaced bands, 60 Hz–12 kHz). Where bus effects don't run (web playback), it bounces on its own to a ~120 bpm pulse.
- **Controls:** flippers (or magna saves; either player in 2P) tune down/up, Launch confirms. As in the other menus, it goes on by itself after `SELECT_TIME`. Each station plays its song as soon as it's tuned (crossfaded in from where it gets going, D-227), and the DMD shows the title and frequency. The attract demo keeps driving behind the dimmed screen.
- **Stations:** 88.9 Maximum Overdrive, 92.3 One More Round, 96.5 Nightlife, 101.1 Dreamstate, 105.7 Chillwave Nightdrive, all Bogart VGM. The choice is kept for the session.
- **The run's music:** the race carries the chosen song on and it loops for the whole run. This replaces D-226's one song per two stages with crossfades at the checkpoints.
- **Dev:** `--rc-radio` opens the radio straight away.
- **Status:** Accepted

### D-302 — No sound effects on attract or selection screens
- **Date:** 2026-11-24
- **Decision (director):** attract and the selection screens are music only, with no sound effects.
- **How:** every sound effect in Turbo Run and Tilt Breaker goes through the game's `_sfx()`, which drops it while `_phase` is in `QUIET_PHASES`:
  - Turbo Run: attract, players, gfx, stage, select, radio;
  - Tilt Breaker: attract, players, select.
- Turbo Run's engine, wind, skid, siren, horn and passer loops were already silenced on its menus (D-235, D-236). They now use the same list, which adds the 1/2-player and radio screens.
- The race countdown, Tilt Breaker's intro and everything after keep their sounds. (Sky Striker has no sound effects yet.)
- **Status:** Accepted

### D-303 — Turbo Run: contact sparks like metal scraping metal
- **Date:** 2026-11-24
- **Decision (director):** smaller sparks, from where the vehicles actually touch, flying towards the back of the car like metal scratching metal (supersedes D-292's sparks).
- **The contact point** is on the hit car's body, facing the other vehicle: its flank when the other is beside it (more than 40% of a car's width across), otherwise its front or rear bumper (along the road, clamped to the car's length). It's 0.45 m up.
- **The sparks:**
  - small (0.1 m) specks in a short 0.35 s stream (not a burst) from that point;
  - the emitter rides on the car that was hit: this view's own car, or the other player's car in 2P;
  - each spark leaves forward along the road at 55–85% of the car's speed, so it streaks back along the body and off behind, dropping under gravity;
  - a flat fan with 14° of spread;
  - crashes into cars and trucks give more sparks.
- **The dust puff** stays where it happened (D-292).
- `--rc-burst` now makes a contact on the car's right flank at its speed.
- **Status:** Accepted

### D-304 — Menus keep their own sounds; only the gameplay behind them is silent
- **Date:** 2026-11-24
- **Decision (director):** corrects D-302. The attract and selection screens still play their menu sounds when choosing options. Only the background gameplay sound is silent: car and gameplay effects.
- **How:** in `QUIET_PHASES`, `_sfx()` lets through only `MENU_SFX` (start, select, move, error, rc_shift, the tuning/shift click Turbo Run's menus use) and drops everything else.
- The attract demo car's radar beeps (their own player) stay quiet too. The engine, wind, skid, siren, horn and passer loops stay silent as before (D-235).
- **Status:** Accepted

### D-305 — Turbo Run: timed menus tick through their last 5 seconds
- **Date:** 2026-11-24
- **Decision (director):** the menus that choose by themselves after `SELECT_TIME` (graphics, start stage, car select, radio) play a tick once a second for the last 5 seconds (`rc_tick`, the race clock's tick, now also a menu sound).
- A move restarts the menu's timer, and the ticking with it.
- Tilt Breaker's menus have no time limit, so they don't tick.
- **Status:** Accepted

### D-306 — Fix: Tilt Breaker's side panels stayed on after quitting early
- **Date:** 2026-11-24
- **Bug (director):** quitting Tilt Breaker early (back/exit soon after choosing it) left its DMD and BACKGLASS side boxes (D-265) on the single screen, over the menus and the next game (Turbo Run).
- **Cause:** `Screens.want_side_panels()` only set its flags. The single screen was laid out again only when something else asked (e.g. the game reporting its play width each frame). A game quit before that happened turned the panels off without the screen being re-placed.
- **Fix:** `want_side_panels()` lays the single screen out again at once, as `want_dmd_above()` already did.
- **Checked:** reproduced (quit 20 steps after starting the game; the boxes stayed on the menu), then fixed in the single layout; the windowed layout is unaffected.
- **Status:** Accepted

### D-307 — Turbo Run: the race's song starts from the top
- **Date:** 2026-11-24
- **Decision (director):** at the start of the race, the chosen song (D-301) starts from its beginning, with no crossfade (one song per race now).
- **How:** `Audio.play_music(path, fade, restart)` takes a `restart` flag. Asking for the song already playing then starts it again from 0 instead of carrying it on. The race calls it with fade 0 and restart, so the radio's preview (which joins each song past its quiet opening, D-227) is cut and the song starts at its first note.
- The radio still crossfades between stations while tuning.
- **Status:** Accepted

### D-308 — Turbo Run's own theme; Chillwave Nightdrive to the game selection menu
- **Date:** 2026-11-24
- **Decision (director):** the director's own "Turbo Run" theme (`Turbo_Run-Original.mp3`, CC BY 3.0, the director's work) is Turbo Run's main tune. The other songs move down one place, and the 5th (Chillwave Nightdrive) leaves the racing game to become the game selection menu's song.
- **Turbo Run:** it plays in attract (`MUSIC_ATTRACT`) and is radio station 1 (88.9, the default). The LCD credits it as "TURBO RUN - ORIGINAL SOUNDTRACK".
- **The other stations:** 2 Maximum Overdrive, 3 One More Round, 4 Nightlife, 5 Dreamstate (all Bogart VGM). Its crossfade join point is 3 s (measured: full strength from ~3 s).
- **The game selection menu (picker):** plays Chillwave Nightdrive (`Audio.MUSIC_PICKER`). The shell's attract keeps `MUSIC_MAIN`.
- **Files:** converted to `assets/audio/music/racer/turbo_run_original.ogg` (Vorbis q5). Recorded in `assets/CREDITS.md`.
- **Status:** Accepted

### D-309 — Turbo Run: wheelspin smoke pulling away, black skid marks when drifting
- **Date:** 2026-11-24
- **Decision (director):** accelerating from a full stop puts smoke out of the tyres, and drifting leaves black skid marks on the asphalt from the tyres' contact with the road.
- **Wheelspin smoke:**
  - From a standstill (under 1 m/s: the start grid, after a crash, a bust), the rear tyres smoke while the car pulls away (throttle on), until it reaches `LAUNCH_SMOKE_V` 9 m/s.
  - Not off-road, which already throws dust.
  - It uses the drift smoke's puffs (D-100), thinner and smaller (alpha 0.22, size 0.5–0.9), so it doesn't hide the car.
- **Skid marks:**
  - While drifting, and in the drift-brake slide at time up or past the finish, the two rear tyres lay dark strips (near-black, alpha 0.6, 0.26 m wide).
  - The strips start at where the tyres really are: 1.35 m behind the centre, 0.78 m to each side, turned with the drift angle.
  - They're built from flat segments about 0.6 m long in a world-space ring of 900 (a MultiMesh), drawn over the road and its puddles. They stay on the road as the car leaves them; the oldest are reused, and a new race clears them.
- **Dev:** `--rc-skid` lays the marks all the time.
- **Status:** Accepted

### D-310 — Turbo Run: smaller, brighter sparks; skid marks on crashes
- **Date:** 2026-11-24
- **Decision (director):**
  - **Contact sparks** (D-303) are smaller (0.06 m, was 0.1) and bright yellow (white-yellow, yellow, then a fading amber).
  - **Crashes** mark the road too: a spin-out lays the rear tyres' skid marks (D-309) while the car still slides, so it leaves the curling tyre trail of the spin.
  - A roll-over doesn't mark the road (its wheels are in the air), and neither does a car stopped after a crash.
- **Dev:** `--rc-crash-at=N` makes the car spin out N s into the race.
- **Status:** Accepted

### D-311 — Turbo Run: the director's finish and time-over jingles
- **Date:** 2026-11-24
- **Decision (director):** the director's `racing_goal` plays after crossing the finish line, and `time_over` plays when time runs out. Both are the director's own work.
- **How:**
  - Both are converted to OGG (`assets/audio/music/racer/racing_goal.ogg`, 5.0 s; `time_over.ogg`, 6.7 s).
  - They play once on the music channel in place of the race's song (`Audio.play_music(..., loop = false)`, a new option), quickly faded in from it.
  - They replace the old synth fanfare and time-up sound for these moments.
- **In 2P:** the goal jingle plays when the winner crosses (player 1's view owns the music).
- **Saved checkpoint:** a checkpoint reached on momentum after time up (the race goes on, D-103) brings the race's song back.
- Recorded in `assets/CREDITS.md`.
- **Status:** Accepted

### D-312 — Turbo Run: default paints yellow, orange, red; black and grey added
- **Date:** 2026-11-24
- **Decision (director):** the default car colours are yellow (Easy), orange (Normal) and red (Hard). Black and grey join the colour options.
- **Defaults:** set by the cars' base hue turns (`Sim.CARS[i].hue`): the red hot hatch turned to yellow (0.13), the red sports car to orange (0.06). The supercar's own paint is a pale yellow, which a hue turn alone makes pink. It uses a "deepened" paint: a hue of `10 + turn` in the car shader means turn, then deepen the paintwork's colour (10.89 = red). `_turn_hue()` keeps that through repaints. `CAR_COLS` (DMD) follows.
- **Black and grey:** two new entries at the end of `PAINTS` (`PAINT_BLACK` 2.0, `PAINT_GREY` 3.0). The car shader reads a hue of 1.5 or more as a neutral paint: only the paintwork (saturated texels) becomes black or grey, keeping its light and shade, while glass, tyres, chrome, stripes and lamps stay as they are. Under the showroom's strong light black reads as a dark charcoal.
- **The DMD pictures** (`_painted`) follow: deepened paints are turned and saturated; black shows as dark grey (still visible on the black DMD), grey as light grey.
- **Fix found on the way:** a shader local named `mn` clashed with an existing varying and the car shader failed to compile (all cars pale). The tests don't compile spatial shaders, so only a screen run showed it.
- **Status:** Accepted

### D-313 — Turbo Run: the car select DMD shows each car's own picture
- **Date:** 2026-11-24
- **Decision (director):** the cars on the car select DMD didn't look like their in-game counterparts (a generic dot car).
- **How:**
  - The DMD now draws the highlighted car's own side picture (the race's DMD sprites, D-243/245) in its current paint, cached per car and paint, and repainted live as the colour changes.
  - The hot hatch got its own picture (`dmd_car_hatch.png`, 22×9): rendered side-on from its model with `render_car_side.py`, converted with `gen_loading_car.py --wheels --flip`. It was using the sports car's picture, in the race animations too.
- **Status:** Accepted

### D-314 — Single screen: the DMD framed as the car's rear-view mirror
- **Date:** 2026-11-24
- **Decision (director):** on a single screen, a thin frame round the DMD that makes it look like the car's mirror; the mount stalk minimal.
- **How:**
  - `Screens.MirrorFrame`: a thin dark rounded housing (2.5% of the DMD's width, lit top edge, soft shadow) and a light line round the glass.
  - A minimal stalk up to the top edge of the screen.
  - The DMD hangs that much lower so the housing shows all round.
- **When:** on a landscape single screen, whenever its shared DMD shows at the top centre (every game). Not with Tilt Breaker's side panels (their own frames, D-266), not in portrait (the DMD spans the width), and not in a 2P race (each half has its own DMD, D-291).
- **Status:** Accepted

### D-315 — Turbo Run: "Start Your Engines" for attract and the menus
- **Date:** 2026-11-24
- **Decision (director):** the director's new track "Start Your Engines" (`start_your_engines.mp3`, 2:12) is Turbo Run's attract and menu music.
- It is `MUSIC_ATTRACT` (was the Turbo Run theme, D-308). The 1/2-player, graphics, start-stage and car select screens carry it on. The radio still plays the station being tuned (D-301), and the Turbo Run theme stays radio station 1.
- Converted to `assets/audio/music/racer/start_your_engines.ogg` (Vorbis q5). Recorded in `assets/CREDITS.md`.
- **Status:** Accepted

### D-316 — Turbo Run: the slide after a roll-over leaves tyre marks
- **Date:** 2026-11-24
- **Decision (director):** when the car rolls over in a crash, its wheels leave skid marks while it slides after the flip.
- **How:** during the roll-over's slide (`crash_slide`: landed on its wheels, turned across the road) the skid marks (D-309) come from all four tyres, front and rear, turned with the car. Only the rear tyres would put them all to one side of a car sliding sideways.
- The roll itself (wheels in the air) still leaves none.
- **Dev:** `--rc-crash-flip` makes `--rc-crash-at` a roll-over.
- **Status:** Accepted

### D-317 — Turbo Run: rear-ending a truck no longer rolls the car through it
- **Date:** 2026-11-24
- **Bug (director):** crashing into the back of a truck, the car's roll carried it forward through the truck. The roll slides on at up to 30 m/s, faster than the truck.
- **Fix (director's design):** a high-speed rear-end into a truck (same direction):
  - shoves the truck on: it gains `TRUCK_SHOVE` 8 m/s, then eases back to its own speed;
  - moves the rolling car off to the truck's nearer side (towards the road's middle if it's square behind), at `VEER_RATE` 14 m/s, to just clear of the truck's flank;
  - rolls the car away from the truck;
  - holds the car behind the truck's tail, at no more than the truck's speed, until it's clear sideways.
- **State:** `veer_x` / `veer_id` (per player in 2P). Any other crash clears them.
- **Test:** a car at 60 m/s into a truck's back rolls, is never inside the truck, and the truck speeds up. Both checks fail on the old code.
- **Dev:** `--rc-crash-at=N --rc-crash-truck` puts a truck just ahead in the car's lane at N s.
- **Status:** Accepted

### D-318 — Tilt Breaker: the director's own gameplay music
- **Date:** 2026-11-24
- **Decision (director):** the director's "Tilt Breaker" track (`tilt_breaker-original.mp3`, 2:25) plays during Tilt Breaker's gameplay.
- It is the game's `MUSIC` (was n-Dimensions, which stays in the repo and credits, unused). Attract keeps "My Very Own Dead Ship" (D-082).
- Converted to `assets/audio/music/breakout/tilt_breaker_original.ogg` (Vorbis q5). Recorded in `assets/CREDITS.md`.
- **Status:** Accepted

### D-319 — Fix: Tilt Breaker lost its side panels after a game over
- **Date:** 2026-11-24
- **Bug (director):** Tilt Breaker showed the DMD at the top in the mirror frame (D-314), and no backglass.
- **Cause:** after a game over, the game goes straight back to its own PRESS START (D-277). Its new copy starts, asking for the side panels, before the old copy is freed. The old copy's exit then turned them off. D-306 made that take effect at once; before, the stale layout happened to stay.
- **Fix:** `Screens.want_side_panels(on, frame, owner)` remembers who asked, and a request to turn them off from anyone else is ignored. Tilt Breaker passes itself.
- **Checked:** reproduced with a new `--tb-over-at=N` dev flag (game over at N s); the same run with the fix keeps the panels.
- **Status:** Accepted

### D-320 — Tilt Breaker: "Earth's End" after the last life
- **Date:** 2026-11-24
- **Decision (director):** the director's "Earth's End" (`earths_end.mp3`, 15 s) plays after losing all lives in Tilt Breaker.
- It plays once (`loop` false, D-311), starting as the game-over finale begins, in place of the gameplay music.
- Converted to `assets/audio/music/breakout/earths_end.ogg`. Recorded in `assets/CREDITS.md`.
- **Status:** Accepted

### D-321 — Tilt Breaker: an extra charge at 20,000 and 50,000
- **Date:** 2026-11-24
- **Decision (director):** Tilt Breaker awards an extra life (a plasma **charge**, in the game's terms) at 20,000 and at 50,000 points, once each per game. The callout reads **EXTRA CHARGE!**, never "life" (director).
- **Sim:** `EXTRA_LIFE_AT` in `sim.gd`; `_check_extra_life()` runs at the start of each step (1P and 2P; in 2P the score and lives are shared, D-285). `balls_total` grows with it, so the DMD shows the new charge dot. Event `extra_life`.
- **View:** a bright two-octave arpeggio (`tb_extra_life`, synth), "EXTRA CHARGE!" flashed on the DMD in cyan, and a backglass light chase.
- **Attract:** the DMD cycle gets an "EXTRA CHARGE AT / 20,000  50,000" page after the title / PRESS START page (director).
- **Test:** no charge at 19,990; one at 20,000 only once; both by 80,000 and no more after.
- **Dev:** `--tb-score=N` starts play at N points.
- **Status:** Accepted

### D-322 — Tilt Breaker: "DANGER / PROXIMITY ALERT"
- **Date:** 2026-11-24
- **Decision (director):** while an enemy is in the bottom 20% of the screen, a see-through red "DANGER / PROXIMITY ALERT" blinks in the middle of the play area, until the enemy moves away or is destroyed.
- **Sim:** `enemy_in_danger(margin)`: any enemy out of its wormhole below `field.end.y - 20% of the field height`. The view turns it off only once the enemy is 0.45 m back above the line, so an orbit's top dipping just above it doesn't flicker the alert.
- **Look:** PinPixel dot lettering in red at 62% alpha: "DANGER" between two drawn warning triangles (the font has no ⚠ glyph), "PROXIMITY ALERT" under it. Blinks with `modulate.a` (0.6 s cycle). Sized to the TABLE height, so it fits the single screen's narrower play area, and centred 10% above the middle, clear of PLASMA CANNON READY on the single screen.
- Only during play (not the finale or menus).
- **Dev:** `--tb-enemy-low` puts an enemy at the bottom (and keeps the ship from colliding with it).
- **Status:** Accepted

### D-323 — Tilt Breaker: the cube enemy, and unstuck circling
- **Date:** 2026-11-24
- **Decision (director):** a cube-shaped enemy in the tetrahedron's texture style, slightly more aggressive towards the player; and enemies that haven't got any lower for 10 s start circling, from a 12 o'clock heading, to go round the bricks.
- **Cube:** `Fx.make_cube` mirrors `make_tetrahedron` (one circuit texture per enemy, a random crop per face, glowing edges, same circumradius and hitbox). 35% of spawns (`CUBE_CHANCE`, my call). Its sweep's centre drifts towards the nearest ship at 0.9 m/s, it descends 1.3x faster, and at the bottom its orbit follows the ship at 1.1 m/s (on top of the tier steering, D-073). Same points (500).
- **Unstuck:** in the sweep, `stuck_t` counts time without getting 0.05 m lower than the enemy's lowest so far. At 10 s (`STUCK_TIME`) it starts circling: heading straight up, turning continuously (radius 1 m at 2.2 m/s) towards the side with the nearer clear way down. When the next move is blocked it turns back towards up, so it hugs the bricks and passes over them. As soon as it's lower than ever before, it resumes its sweep from there. After 8 s without success it tries the other way round, then goes back to the sweep (and tries again 10 s later).
- First try grew a wider circle when blocked; a wider circle has the same heading at that point, so it hit the same brick every frame. A turning heading (wall-follow) replaced it.
- **Tests:** a cube stays nearer the ship and gets lower than a tetra; an enemy in a brick cup starts circling at 10 s and gets out below it without ever touching a brick.
- **Dev:** `--tb-cube` with `--tb-enemy-low` makes the low enemy a cube.
- **Status:** Accepted

### D-324 — Tilt Breaker: cubes from level 3
- **Date:** 2026-11-24
- **Decision (director):** cube enemies (D-323) don't spawn until level 3. From level 3 on, 35% of spawns are cubes, as before. `CUBE_FROM_LEVEL` in `sim.gd`.
- **Test:** 400 spawns on levels 1–2 give no cube; level 3 gives some.
- **Status:** Accepted

### D-325 — Fix: a power-up capsule froze on screen after a level ended
- **Date:** 2026-11-24
- **Bug (director):** finishing a level (often with the F debug key) while a capsule was just dropping left it frozen on screen, through the level change and after.
- **Cause:** at a level's end the sim clears its capsules without a `powerup_lost` event (D-068), so the view never freed their nodes. The F key's ion beam makes it likely: it breaks a column in one step, so an early brick can drop a capsule and a later one clear the rack in the same step; the capsule's node is made from the spawn event after the sim has already cleared it.
- **Fix:** the view frees every capsule node whose capsule is no longer in the sim, each frame (also during the level outro and the finale), however it was dropped.
- **Checked:** a new `--tb-pu-clear-at=N` dev flag drops a capsule and clears the level at N s. Without the fix, four capsules hung frozen over level 2; with it, none (both layouts).
- **Status:** Accepted

### D-326 — Tilt Breaker: 1UP and Nuclear power-ups
- **Date:** 2026-11-24
- **Decision (director):** two more power-ups, rarer than the rest: **1UP** (the capsule reads "1UP"; an extra life) and **Nuclear** (an atom symbol; wipes every block on screen).
- Both are **instant**: used on the catch, never held, so the ship keeps its current power-up and the DMD badge doesn't change. Each still adds a bar level, like every capsule (D-078).
- **Chance:** each has 0.35 of a normal kind's weight (`RARE_WEIGHT`, my call): about 7% of drops each, against about 17% for each of the other six.
- **1UP:** one more charge, through the same `extra_life` event as D-321 (jingle, "EXTRA CHARGE!", a new DMD dot). Pink capsule.
- **Nuclear:** every destructible brick is destroyed with its points, so the level clears (rack bonus, outro). Metal bricks stay (indestructible, D-073). No capsules drop from the bricks it destroys. The view flashes the TABLE white (fading over 0.9 s), plays one big blast instead of a brick sound per brick, and the brick explosions are 1.5x. DMD "NUCLEAR!". Orange capsule.
- **Atom icon:** `assets/textures/breakout/pu_atom.png`, 64×64, drawn by `scripts/tools/gen_pu_atom.py` (the font has no ⚛). `Fx.PowerupCapsule` takes an optional icon in place of the letter; longer text ("1UP") is scaled down to fit.
- **Test:** over 6000 draws both appear and each is under 60% of a normal kind; a caught 1UP adds a charge and leaves no held power-up; a caught Nuclear clears the level and adds score.
- **Dev:** `--tb-drop=U,N` (any kinds) drops capsules at the start of play; the F-key debug drop cycles through the new kinds too.
- **Status:** Accepted

### D-327 — Tilt Breaker: two power-up slots, Wave Beam, Homing Missile, Sidekicks, pickup popup
- **Date:** 2026-11-24
- **Decision (director):** power-ups split into two categories in two slots, three new ones, and the power-up's name pops up where it's caught.
- **Pickup popup:** the name (`TB_PU_*`) appears at the catch point in its colour, grows (0.35x to 1x over 1.1 s, rising a little) and fades out.
- **Blaster upgrades** (the atom-sphere capsules): T, P, B, I, W (Wave Beam), H (Homing Missile). They charge to level 1 only, in one `BLAST_CHARGE_TIME` (as the plain cannon's level 1), and fire as soon as it's reached (D-074). Each shot uses `UPGRADE_COST` of the 3-cell bar: T and P one cell; B, I, W and H the full bar. P is now a level-3 bolt (3 hits, wide) for one cell. Supersedes the per-kind rules of D-072, D-076 and D-078 (P's 3x-fast charge to level 3, I's level-3-only).
- **Paddle upgrades** (spinning two-tone pill capsules, no electrons): S, L, K (Sidekicks). They use no energy and no longer stop the blaster. A shield that breaks empties only the paddle slot.
- **Slots:** `powerup` (blaster) and the new `padup` (paddle; a 2P per-ship field). A new capsule replaces only its own slot's. Both end at a level's end or a lost charge. A drop is never one held in either slot (by either player in 2P). The DMD shows the paddle badge left of the blaster badge (1P; the 2P TABLE bars list both).
- **Wave Beam (W, aqua):** snakes upwards (10 m/s, ±1.1 m swing), hitting each brick on its way once (one damage each) and destroying enemies; nothing stops it.
- **Homing Missile (H, lime):** heads for the nearest enemy or destructible brick (retargets if it's gone), turning at 7 rad/s. It explodes on reaching it or touching any brick or enemy; everything in a 3×3-brick area takes 3 hits (destroys any non-metal brick). I read "the equivalent of 3 square bricks" as a 3×3 block of bricks.
- **Sidekicks (K, steel blue):** two small copies of the ship (0.36 scale) fly up from below and dock at the ship's sides. The ball and capsules are caught 0.55 m wider each side (`catch_rect`); the bounce angle uses the wider half-width; enemy hits still use the ship alone.
- **Letters** W, H and K are my picks (K: S is the Shield). Wave shots and missiles move once per step for both ships (their own lists).
- **Tests:** two slots coexist; T's 3 bolts at level 1 use one cell; W uses the full bar and damages several bricks once; H's one blast takes out at least 5 bricks; K widens the catch. Old P, I, S and 2P tests updated to the new rules.
- **Dev:** `--tb-give=H,K` starts play holding those; `--tb-autofire` serves and keeps charging.
- **Status:** Accepted

### D-328 — Tilt Breaker: a DMD clip for each power-up
- **Date:** 2026-11-24
- **Decision (director):** a DMD animation for each power-up.
- Catching a capsule plays its clip (1.6 s; 1UP and Nuclear 1.8 s) in place of the plain text flash (D-072). The left 40 dots show a little scene; the name drops into the right panel in the power-up's colour, flashing white as it lands, with a line sweeping out under it.
- **Scenes:** T, three bolts fanning out twice; P, a red charge-up and a thick bolt; B, a second ball bouncing with a trail; I, a crackling column burning a brick stack; W, a snaking shot; H, a missile curving onto a tetra that bursts; L, the ship darting with two afterimages and speed lines; S, a green barrier bouncing a ball; K, two mini ships flying up and docking; U, a big "1UP" with sparkles, then "EXTRA CHARGE!" (its separate text flash is skipped); N, a white flash, a shock ring and a mushroom cloud (the level-clear clip is skipped for a nuke).
- Code in `dmd_anims.gd` (`pu_*`), played through `_dmd_pu_anim(kind)`. `--tb-dmd-anim=pu_W` loops one for checks.
- **Status:** Accepted

### D-329 — Tilt Breaker: more drops, blaster and paddle drops alternate, taller catch hitbox
- **Date:** 2026-11-24
- **Decision (director):** power-ups drop a bit more often; never two blaster or two paddle upgrades in a row (after a blaster drop comes a paddle drop, caught or not); the capsule's hitbox reaches further above it so it can still be caught just under the ship.
- **More often:** every 8th destroyed brick (was 10th) with the same 70% chance, about 25% more drops.
- **Alternation:** `_last_drop_group` remembers the last drop's group; the next upgrade comes from the other group (random within it, never one held). The first group of a game is random. 1UP and Nuclear are outside the turn-taking: 8% of drops are one of them (4% each, `INSTANT_CHANCE`, replacing D-326's weights) and they don't change whose turn it is. If every upgrade of the due group is held (2P), the drop comes from the other group.
- **Hitbox:** catching uses a rect from the capsule's bottom to 0.55 m above its top (`POWERUP_REACH_UP`) against the ship's catch rect, so a capsule that has slipped just below the ship is still caught.
- **Test:** 300+ non-instant draws in a row alternate; a capsule 0.3 m under the ship's bottom is caught.
- **Status:** Accepted

### D-330 — Tilt Breaker: the plasma refills the energy bar
- **Date:** 2026-11-24
- **Decision (director):** each brick hit gives back 2% of the energy bar and each hit of the ball with the ship 5%, on top of the recharge over time.
- **Brick hits:** every collision of a plasma ball (the main one or a Bounce ball) with a brick, metal and armour hits included. Charged shots, wave shots and missiles don't count.
- **Ship hits:** each bounce off the ship, Sidekicks included (not Lightspeed afterimages).
- **2P:** a ship hit goes to that ship; brick hits go to the ship that last sent the ball up (the server, after a serve).
- The recharge over time (D-084 and before) is unchanged.
- **Test:** a brick hit adds exactly 0.02 and a ship hit 0.05.
- **Status:** Accepted

### D-331 — Tilt Breaker: the Homing Missile looks like a rocket
- **Date:** 2026-11-24
- **Decision (director):** the missile shot is drawn as a missile: a straight, thin metal rocket with a thruster made of particles.
- `Fx.make_missile(band)`: a 0.5 m metal body (cylinder and nose cone, slightly self-lit so it reads against space), a lime band behind the nose (H's colour), four tail fins, and a world-space `CPUParticles3D` thruster (96 additive sparks, 0.35 s, white to yellow to orange to fading grey smoke, growing as they cool) that leaves a trail behind it. It turns to face its flight every frame. It replaces the tinted plasma ball and ribbon trail of D-327.
- The thruster starts with `restart()` (D-303's black-square lesson).
- **Dev:** `--tb-autofire` now also holds the plasma in place after the serve, so test runs don't lose a charge (which ends the upgrade).
- **Status:** Accepted

### D-332 — Tilt Breaker: the Sidekicks are the ship's own end pods
- **Date:** 2026-11-24
- **Decision (director):** the Sidekicks look like the ship's end section (about a third of the model), as tall as the ship, with no new model; the ball-hit shield effect covers them too.
- **How:** each sidekick is the ship model at full scale with `shaders/clip_x.gdshader`, which discards everything outside its outer third along the model's X axis (the model is one centred mesh with one texture, so the shader reuses its albedo texture, roughness and metallic). The left sidekick keeps the left third, the right the right third; each is moved out by a third of the ship, so it docks just beyond the ship's end. The fly-in from below and the belly burner are unchanged (D-327).
- **Reach:** `SIDEKICK_W` is now a third of the ship (0.5 m, was 0.55) so the catch width matches what's drawn.
- **Shield:** the ball-hit shield plane stretches across the sidekicks as they dock, and the hit point is measured against the full catch width.
- **Status:** Accepted

### D-333 — Tilt Breaker: a guaranteed drop after 15 bricks without one
- **Date:** 2026-11-24
- **Decision (director):** after the director cleared all of level 2 without a single drop: if 15 bricks have been destroyed with no drop, the next brick always drops a capsule.
- `_since_drop` counts destroyed bricks since the last drop (any cause but a nuke, which never drops, D-326); when it passes `DROP_PITY` (15) the brick drops one, and every drop resets it. The normal rule (every 8th brick at 70%, D-329) is unchanged, so the longest possible gap is 15 bricks.
- No bug was found in the drop code; with D-329's rule, a whole level without a drop needed every one of its 8th bricks to miss (about 0.3% for a 40-brick level), so it was very bad luck (or a build from before D-329).
- **Test:** destroying a whole level brick by brick never goes more than 15 bricks between drops.
- **Status:** Accepted

### D-334 — Tilt Breaker: no level may hide an unreachable brick
- **Date:** 2026-11-24
- **Bug (director):** level 6's heart (an armoured green brick) was walled in by metal on all four sides, so only Ion, Wave, Missile or Nuclear could reach it, and a player without them could never clear the level.
- **Audit:** a new test (`_trapped_bricks`) checks every level, 1-player and 2-player. From the open space below (and above, once a way opens) the ball passes through empty cells (an empty cell, 0.75×0.4 m, is wider and taller than the 0.32 m ball; the 0.05 m gaps between bricks are not), and any destructible brick it touches breaks and opens its cell, repeated until nothing changes. Metal never breaks. Any destructible brick left is reported. Only level 6 and its 2-player version failed.
- **Fix:** the metal brick under the heart is now an armoured yellow brick (`y`), in both versions. The metal crown (top and sides) stays; you break in from below.
- **Status:** Accepted

### D-335 — Tilt Breaker: the level-10 boss
- **Date:** 2026-11-24
- **Decision (director):** a boss on level 10: a spinning icosahedron with a red "HAL"-style eye sphere in the middle, about 5 times a cube enemy's size. It moves around the top of the level (bricks moved as needed) and never comes down to the player. Every 10–15 s it charges (red particles pouring into the eye) and shoots a slow ray at the player's position. The ray ignores bricks; only the plasma ball (or a Bounce ball) stops it.
- **Body:** `Fx.make_icosahedron`: see-through red circuit panels (45% alpha, random crops) with glowing edges, 1.35 m circumradius (2.7 m across, about 5 cube widths), spinning. The eye (`shaders/hal_eye.gdshader`) is a sphere inside: white-hot pinpoint, red glow, dark lens, silver rim; it brightens while charging and flashes when hit. A red light glows from it.
- **Movement:** a slow Lissajous over the top of the field; its centre never goes below y -4.85 (bottom edge above the bricks) or above -5.3 (top edge clear of the rail); side to side within the walls. Faster on higher tiers like enemies.
- **Attack:** a timer of 10–15 s. The last 1.5 s are the charge (`boss_charge` event: charge particles into the eye, `tb_charge3`). Then a ray (red bolt, 1.1 m long) flies at 3.4 m/s at where the ship is (2P: alternating ships), straight through bricks. A plasma ball or Bounce ball touching it destroys it; touching a ship (catch width, not while invulnerable) destroys the ship (a lost charge). It only fires in play.
- **Fighting it:** 30 HP. The ball bounces off it (1 damage); a charged bolt spends itself on it (its level's hits); a wave shot 2 (once per shot); a missile blast 3 (missiles home on it); the ion beam 3 if it's in the column. Nuclear doesn't touch it. A health bar runs along the top of the play field. Destroyed: 5000 points, a chain of explosions, "BOSS DESTROYED!".
- **Level end:** the level is clear when its bricks are gone and the boss is destroyed, whichever comes last. Enemies keep coming during the fight.
- **Level 10:** rewritten (1P and 2P) with the top six rows empty for the boss and the hive in the bottom four rows (`levels/level_10.txt`, `level2p_10.txt`); the D-334 reachability test passes. Every 10th level (they loop) has the boss. The intro DMD warns "WARNING: BOSS".
- **Tests:** no boss on level 1; it never goes below its limit; it charges and fires; the ray passes the bricks and costs a charge; the ball stops a ray; an empty level waits for the boss and clears when it dies.
- **Dev:** `--tb-level=10 --tb-boss-fire=N` (serves and fires N s into play).
- **Status:** Accepted

### D-336 — Tilt Breaker: start-level select
- **Date:** 2026-11-24
- **Decision (director):** a level select option at the start of the game, after 1 PLAYER / 2 PLAYERS.
- New phase `level` between the players choice (or attract, where 2 players isn't possible) and the difficulty: "START LEVEL", a big "< n >" (1–10, wrapping) chosen with the flippers, "BOSS LEVEL" under 10, LAUNCH to go on. The DMD shows "LEVEL n". Idle for 30 s returns to attract, like the difficulty screen. It defaults to 1 each game.
- Choosing a level builds its rack (and the boss on 10), with that level's enemy tier; the intro drops its bricks in as usual.
- **Status:** Accepted

### D-337 — Tilt Breaker: lost Sidekicks fly away
- **Date:** 2026-11-24
- **Decision (director):** when the Sidekicks are lost by picking up another paddle upgrade, they fly away towards the bottom of the screen.
- They undock and accelerate down and slightly outwards over 0.7 s (6 m down, 0.8 m out, easing in), burners full on, then disappear. The same happens whenever they're lost during play (a lost charge too); they still vanish at once outside play (level end, menus).
- **Status:** Accepted

### D-338 — Tilt Breaker boss: health in the eye's colour, faster smaller rays
- **Date:** 2026-11-24
- **Decision (director):** no boss energy bar; the eye changes colour as the boss loses health: blue, green, yellow, orange, red, then it dies. Boss shots 25% faster and 20% smaller.
- The health bar of D-335 is removed (and its `TB_BOSS` string). `hal_eye.gdshader` takes an `iris` colour; the game blends it through blue, green, yellow, orange and red by health left (full = blue), and the eye's light takes the same colour. The charge sparks stay red.
- Rays: 4.25 m/s (was 3.4), 0.88 m long (was 1.1), 0.128 m half-thickness (was 0.16); the drawn bolt scales with them.
- **Dev:** `--tb-boss-hp=N` sets its health.
- **Status:** Accepted

### D-339 — Tilt Breaker: hitting the boss drops power-ups
- **Date:** 2026-11-24
- **Decision (director):** hitting the boss a few times spawns power-ups, like breaking bricks.
- Every 4 points of damage to the boss (`BOSS_DROP_EVERY`; a ball hit is 1, a missile 3, and so on) drop a capsule from just under it, chosen by the normal rules (blaster/paddle turns, rare 1UP/Nuclear, D-329). It also resets the brick drop counter (D-333). No drop from the killing blow (the level may be ending).
- **Test:** 8 single hits drop 2 capsules, below the boss.
- **Status:** Accepted

### D-340 — Tilt Breaker: the boss has 45 HP
- **Date:** 2026-11-24
- **Decision (director):** the boss's life is 150% of what it was: 45 HP (was 30, D-335). The eye's colour steps (D-338) and the drop every 4 damage (D-339) scale with it, so a fight now drops about 11 capsules.
- **Status:** Accepted

### D-341 — Tilt Breaker: 1UP and Nuclear half as often
- **Date:** 2026-11-24
- **Decision (director):** extra lives (1UP) and Nuclear appear half as often: 4% of drops between them, 2% each (was 8%, D-329).
- **Status:** Accepted

### D-342 — Tilt Breaker: levels 11–20, new enemies, new bricks, boss shields, the level-20 boss
- **Date:** 2026-11-24
- **Decision (director):** a red shield glow where the bosses are hit; ten more levels (11–20) with new content: a mini-icosahedron enemy, a corrupted-paddle enemy, charged and plasma bricks, and a dodecahedron boss on level 20.
- **Boss shield:** a sphere just outside the boss (`shaders/boss_shield.gdshader`): on each hit a red glow and ripple centred on where the hit landed (hex-ish cells, fading in 0.6 s), like the ship's and field's shields but red. `boss_hit` now carries the hit point.
- **Torpedoes:** the boss's ray (D-335) is generalised (`_spawn_torpedo`, per-shot speed, radius and length). All pass through bricks, are stopped by a plasma ball, and cost the ship a charge.
- **Mini-icosahedron** (`kind "ico"`, levels 11+, 30% of spawns; cubes 35%, tetras the rest): an enemy-sized icosahedron of red panels with a small HAL eye. It moves like the other enemies; every 6–10 s it charges for 0.9 s (red sparks, the eye brightens) and fires a small torpedo (0.08 m radius, 0.5 m long, 4.25 m/s) at the ship.
- **Corrupted paddle** (levels 15+, not boss levels): a dark copy of the ship (the ship model through the clip shader, tinted dark) with a red HAL eye. It warps in (grows out of a red flash, 0.8 s, not hittable meanwhile) at 35% down the field, only if no brick is in that band, and slides side to side at 2.2 m/s, bouncing off the walls. It blocks the plasma like a brick. 10 HP: a ball hit 1, any weapon hit 2 (bolt, wave, missile blast, ion), so 10 ball hits or 5 weapon hits or a mix. 1500 points. One at a time, every 18–28 s (first after 12 s). Levels 15–19 keep their bottom two rows clear for it (the test checks the band in 1P and 2P).
- **Charged bricks** (`C`, levels 11+): red art with a pulsing red frame, 2 hits, 200 points. The first hit fires a torpedo straight down from it (0.1 m radius, 0.6 m, 4 m/s); then it shows cracked.
- **Plasma bricks** (`P`): a blue brick with a captured plasma ball on show, 1 hit, 150 points. Breaking it frees the ball as an extra ball (like Bounce Plasma), so a charge is only lost once every ball has sunk, these included.
- **Level-20 boss:** a dodecahedron (`Fx.make_dodecahedron`, blue panels, violet edges) with the same HAL eye (colour by health, D-338), shield, charge-up and movement as level 10's. 60 HP. It fires three torpedoes fanned ±20° (like the Triple Laser) at 70% of the level-10 boss's speed, through the bricks. Bosses alternate: levels 10, 30... icosahedron; 20, 40... dodecahedron.
- **Levels 11–20:** 11 charged front; 12 captive plasma; 13 charged gauntlet; 14 metal fortress with plasma vaults; 15 first contact (corrupted paddles); 16 twin gates; 17 corruption; 18 hive ringed with plasma; 19 the last line; 20 the core (top six rows empty for the boss). 2-player versions are generated by the new `scripts/tools/gen_breakout_2p_levels.py` (the D-285 rule: the 11 columns in the middle, edge columns mirrored out; it reproduces the existing 2P levels). All 40 pass the reachability test (D-334). Levels loop after 20. The level select (D-336) now offers 1–20.
- **Tests:** a charged brick fires one torpedo on its first hit; a plasma brick frees a ball; mini-icosahedrons appear from level 11 and fire smaller torpedoes; the corrupted paddle's band is clear on 15–19, it blocks the ball, and dies to 10 ball or 5 weapon hits; level 20's boss is the dodecahedron and fires three.
- **Dev:** `--tb-enemy-kind=ico` (with `--tb-enemy-low`), `--tb-dark`.
- **Status:** Accepted

### D-343 — Tilt Breaker: a space backdrop for levels 11–20
- **Date:** 2026-11-24
- **Decision (director, with a sketch):** a new background for levels 11–20: Earth in the bottom-left corner, extending under the area the ship protects; a moon-like planet at the top right, slowly orbiting; alien enemies sometimes flying past far in the background, with particle thrusters, darkened so they don't distract.
- **Earth:** a second `Fx.Planet` (radius 10 instead of the horizon's 100) with its centre 5 units left of and 14.2 below the view centre, so the whole curve shows across the bottom-left and its rim passes just under the ship. Coarser surface detail (`detail_scale` 0.7) since the whole disc is seen; it turns very slowly. Drains hit it as they hit the horizon planet (the game's `_planet` points at the visible one).
- **Moon:** a small grey `Fx.Planet` (radius 1.4; grey palette, no clouds, faint halo; `cloud_amount` is new in the planet shader) at the top right (6.4 units right, or inside the view on the narrow cabinet TABLE), going round a small ellipse once every 2 minutes and spinning slowly.
- **Fly-bys:** every 5–11 s a tetra, cube or mini-icosahedron (60% transparent) crosses the view far behind the play (10–15 units deep) at 1.6–3 m/s on a gentle diagonal, tumbling, with a dim orange particle thruster trail.
- `Fx.Planet` gains `restyle()` and `place_at()`. Levels 1–10 (and each 1–10 of later loops) keep the horizon; the backdrop switches at each level start and on the level select.
- **Status:** Accepted

### D-344 — Tilt Breaker: 2 s before relaunching after a lost charge; darker side thrusters
- **Date:** 2026-11-24
- **Decision (director):** the player can't launch a new ball right after dying: a 2-second delay. The ship's side thrusters are darker, as they were distracting and hid where the ship starts and ends.
- **Relaunch lock:** after a lost charge (ball sunk or ship destroyed) `serve_lock` is 2 s; LAUNCH (and the auto-serve) does nothing until it runs out, and PLASMA CANNON READY only shows once it has. Not applied at a level's start.
- **Thrusters:** `Fx.ShipEngine` takes a brightness; the side thrusters use 0.22 (colours and light scaled by it, opacity by its square root so the overlapping particles don't burn white at the nozzle). The belly burners and the Sidekicks' burners are unchanged.
- **Test:** holding LAUNCH after a lost charge keeps the serve for 1 s and launches after 2 s.
- **Status:** Accepted

### D-345 — Tilt Breaker space backdrop: distant fly-bys, a moon with parallax
- **Date:** 2026-11-24
- **Decision (director):** the background enemies must look very far away, well out of the play's reach; the moon reacts a little to the scenery's movement, like the stars but much less.
- **Fly-bys:** 35% of an enemy's size, 72% transparent, 0.5–1 m/s, 40–60 units deep, so they pass behind the Earth and the moon (which hide them) as well as everything in play; thinner, slower thruster trails. One every 8–16 s (was 5–11; they stay on screen longer).
- **Moon parallax:** it swings sideways with the starfield (which turns with the ship's movement, D-049) at 8% of the near stars' swing, along the same arc around the stars' pivot, and eases back to its spot (1/0.6 s), on top of its slow orbit (D-343).
- **Status:** Accepted

### D-346 — Tilt Breaker: corrupted paddles chase the ball and shield red; level-20 boss shape fixed
- **Date:** 2026-11-24
- **Decision (director):** corrupted paddles chase the ball like the player does, but slower, and show a red shield when they hit the ball, instead of moving aimlessly. The level-20 boss model wasn't a dodecahedron.
- **Chasing:** each frame a corrupted paddle steers towards the x of the nearest ball in play (vertically nearest: main or extra), the middle while none is in play: top speed 4.5 m/s (the player's is 11) times the enemy tier's speed, 25 m/s² acceleration; it stops at the walls. Replaces D-342's constant side-to-side slide.
- **Red shield:** a red copy of the ship's shield (`shield.gdshader`, red) on the side the ball hit (above or below), flashing and rippling from the hit point (`dark_hit` now carries where), fading like the ship's.
- **Dodecahedron:** `Fx.make_dodecahedron` paired its face directions' coordinates the wrong way round ((0, ±1, ±φ) instead of (0, ±φ, ±1)), so each "face" took the wrong 5 corners. Fixed (checked numerically: all 12 faces now have 5 equidistant corners) and on screen; no Blender model needed.
- **Test:** a corrupted paddle ends up under a ball 5 m away within 2 s, never faster than its top speed.
- **Status:** Accepted

### D-347 — Tilt Breaker: slower corrupted paddles, darker fly-bys, mini-icosahedrons stay up top
- **Date:** 2026-11-24
- **Decision (director):** the corrupted paddle's top speed lower, well below the player's; background enemies 20% darker; mini-icosahedrons stay in the top 20% of the screen at all times.
- Corrupted paddle top speed 3.0 m/s (was 4.5, D-346; the ship's is 11).
- Fly-bys: transparency 0.78 (was 0.72, so 20% less of them shows) and their thruster colours 20% darker.
- Mini-icosahedrons: their sweep's descent stops with their centre at the top 20% of the field (`ICO_TOP_FRAC`); they never reach the orbit at the bottom or start unstuck circling (D-323), and fire their torpedoes from up there.
- **Test:** with no bricks, a mini-icosahedron never goes below the top 20% in 40 s.
- **Status:** Accepted

### D-348 — Tilt Breaker: READY! art blinks 3 times at the start of each life
- **Date:** 2026-11-24
- **Decision (director):** instead of the GET READY message at the start and the PLASMA CANNON READY message, the director's `ready.png` blinks 3 times on screen at the start of each life; no double warning at the start of the game.
- The big GET READY / LEVEL n text on the TABLE during the intro is gone (the DMD still shows the level and the boss warning). PLASMA CANNON READY (which blinked until the serve) is replaced by READY!: 3 blinks (0.35 s on, 0.2 s off), then it hides, whether or not the plasma has been launched. It starts when play begins and after each lost charge, once the relaunch lock (D-344) has ended.
- Art: trimmed and scaled to 1200 px (`assets/textures/breakout/ready.png`, original in `source/breakout/`), shown up to 760 px wide (within the field on the single screen), centred a little below the middle.
- **Status:** Accepted

### D-349 — Tilt Breaker: GAME OVER and PRESS START art
- **Date:** 2026-11-24
- **Decision (director):** the director's `GAME_OVER.png` and `PRESS_START.png` replace the GAME OVER and blinking PRESS START text on the TABLE.
- GAME OVER (up to 720 px wide) heads the finale above FINAL SCORE; PRESS START (up to 520 px) blinks under the logo in attract as before. The DMD keeps its dot text. Both trimmed and scaled to 1200 px by `scripts/tools/prepare_breakout_titles.py` (which now also makes `ready.png`); recorded in `assets/CREDITS.md`.
- **Status:** Accepted

### D-350 — Tilt Breaker: EASY / NORMAL / HARD art on the difficulty screen
- **Date:** 2026-11-24
- **Decision (director):** the director's EASY, NORMAL and HARD images replace the difficulty names on the difficulty screen.
- Each row shows its art (up to 620 px wide, within the field on the single screen) above its speed and lives line. The chosen one is full size and bright; the others are 70% size and dimmed. The DMD keeps its dot text. Prepared by `scripts/tools/prepare_breakout_titles.py`; recorded in `assets/CREDITS.md`.
- **Status:** Accepted

### D-351 — Tilt Breaker: 1 PLAYER / 2 PLAYER art
- **Date:** 2026-11-24
- **Decision (director):** the director's 1PLAYER and 2PLAYER images replace the text on the players screen.
- Same treatment as the difficulty art (D-350): up to 620 px wide within the field, the chosen one full size and bright, the other 70% and dimmed. The DMD keeps its text. The screen only exists where 2 players are possible (the single landscape screen, D-284), so it was checked there. Prepared by `scripts/tools/prepare_breakout_titles.py`; recorded in `assets/CREDITS.md`.
- **Status:** Accepted

### D-352 — Pillar 6: stable screens
- **Date:** 2026-11-24
- **Decision (director):** a new pillar in the GDD vision: adding, removing or modifying UI elements while playing can't cause other existing elements on the screen to move or drift. Users expect consistency.
- Generalises D-096 (blink with `modulate.a`, never `visible`, so containers don't reflow). In practice: elements that come and go keep their space reserved or are overlays outside layout containers; changing text or size mustn't re-centre neighbours; DMD status lines keep fixed positions.
- **Status:** Accepted

### D-353 — Tilt Breaker: stable menus and DMD lives (pillar 6); smaller title art
- **Date:** 2026-11-25
- **Decision (director):** fix the pillar-6 breaks; on the DMD, more than 4 lives show as a number and one ball ("5 o"); PRESS START, READY! and GAME OVER at 60% of their size; no DIFFICULTY heading; "SLOW BALL" instead of "BALL SLOW" and so on.
- **Menus:** the players and difficulty screens no longer shrink unselected options (that reflowed their columns on every move); every option keeps one size and the choice shows by brightness only (others at 45%, 55% alpha). The level select's "BOSS LEVEL" line keeps its space and fades in and out. DIFFICULTY heading removed (the art says it). `TB_DIFF_INFO` is "%s BALL - %d LIVES".
- **DMD lives:** the lives row is at most 4 dots wide (`LIVES_SLOTS`); with more than 4 lives it shows the number and one dot in that space. The level text and the 2P power bars are placed after 4 slots, so an extra charge never moves them.
- **Sizes:** PRESS START up to 312 px (was 520), READY! up to 456 px (was 760), GAME OVER up to 432 px (was 720), each within the field on the single screen.
- **Status:** Accepted

### D-354 — Tilt Breaker: the director's metallic blue font; level 18 harder; quieter fly-bys
- **Date:** 2026-11-25
- **Decision (director):** a font cut from the director's `metallic_blue_font.png` sheet (A–M, N–Z, 0–9 ! ? &) replaces the retro pixel title font ("nano") everywhere in Tilt Breaker. Level 18 was far too easy: half its plasma bricks become charged bricks. The background fly-bys' panels were too dark and their edge lines too bright.
- **Font:** `scripts/tools/gen_metal_font.py` cuts each glyph at its transparent gaps (rows share a top and bottom, so one baseline), scales rows to 132 px, and writes `assets/fonts/title_metal.png/.json` in the styled-font format (D-062). Lower case maps to the capitals. Marks the sheet lacks are made from its own pieces: `.` and `:` from the "!" dot, `,` from the dot with a slanted tail, `-` from the "!" bar on its side; anything else falls back to the nano font. New font flags: `smooth` (painted art: mipmapped, scaled freely, linear filtered) and `display_size` (29: letters about as wide as the old font's at the same scale). `StyledFonts` and `UI.styled_label` honour them. `TITLE_FONT` is "metal" (the picker/attract title text too, via the game's info). Original in `assets/source/breakout/`; recorded in `assets/CREDITS.md`.
- **Level 18:** 9 of its 18 plasma bricks are now charged bricks, alternating around the ring (1P and 2P).
- **Fly-bys:** panels 55% transparent (were 78%), edge lines at 18% brightness and 60% transparent.
- **Status:** Accepted

### D-355 — Test windows off the desktop; torpedoes ignore the Sidekicks
- **Date:** 2026-11-25
- **Decision (director):** test runs mustn't pop the game window up over the director's screen; torpedoes don't collide with the Sidekicks (only balls do).
- `scripts/dev_run.sh` starts every window at (-32000, -32000) (override.cfg's initial position) and passes `--dev-offscreen`, which makes `Screens` move all its windows off the desktop after laying them out. Screenshots read the viewports, so they still work. `PINGAMES_DEV_VISIBLE=1` shows them as before.
- Torpedoes and boss rays now test the ship's own rect (`paddle_rect`), not the catch width with the Sidekicks (`catch_rect`). **Test:** a torpedo through a Sidekick costs nothing.
- **Status:** Accepted

### D-356 — Fix: homing missiles ignored corrupted paddles
- **Date:** 2026-11-25
- **Bug (director):** rockets ignored the corrupted paddle.
- **Cause:** D-342 added corrupted paddles without adding them to the missile's targets or to what sets it off (its blast already hurt them if they happened to be inside it).
- **Fix:** a live corrupted paddle is a homing target (nearest wins, as with enemies and bricks), and a missile touching one explodes, its blast giving the usual weapon hit (2 of its 10).
- **Test:** a missile aimed from below with a far-off brick goes for the paddle and hits it.
- **Status:** Accepted

### D-357 — Fix: metallic font letters of uneven height
- **Date:** 2026-11-25
- **Bug (director):** in START LEVEL, S, T, R and V were shorter than A, L and E.
- **Cause:** `gen_metal_font.py` squeezed every row to the same height, but the N–Z row is taller on the sheet (it includes Q's tail), so its letters came out about 8% shorter.
- **Fix:** every glyph is scaled by one factor and top-aligned, so all capitals and digits are the same height and Q's tail hangs below. Font regenerated.
- **Status:** Accepted

### D-358 — Metallic font from the director's second sheet (with . , -)
- **Date:** 2026-11-25
- **Decision (director):** `metallic_blue_font2.png` adds `.`, `,` and `-` after `& `; all letters share one height (only parts like Q's tail go past the baseline).
- `gen_metal_font.py` now reads the second sheet (row 3: 0–9 ! ? & . , -) and uses its own period, comma and hyphen, in their drawn positions (glyphs keep their place within the row, top-aligned, one scale for all, D-357). The made-up marks of D-354 are gone except `:`, built from two of the sheet's periods. The glyph cell grew to 162 px so the Q and comma tails aren't clipped (display size follows, 31). Original in `assets/source/breakout/`; credits updated.
- **Status:** Accepted

### D-359 — Charged bricks' torpedoes ignore the ball for 0.2 s
- **Date:** 2026-11-25
- **Decision (director):** when a red charged brick is hit, its torpedo ignores plasma-ball collisions for its first 0.2 s.
- The torpedo starts just under the brick, where the ball that hit it still is, so it was usually blocked at once. Brick torpedoes now carry a 0.2 s `grace` during which no ball (main or extra) stops them; boss and mini-icosahedron torpedoes are unchanged.
- **Test:** a ball hitting a charged brick from below sets off a torpedo that is still flying the next step.
- **Status:** Accepted

### D-360 — Enemies near the ship retreat to the top after a lost charge
- **Date:** 2026-11-25
- **Decision (director):** if an enemy is in the ship's area when the last ball sinks (a lost charge), it flies quickly back to the top of the screen.
- On a sunk ball that costs a charge, every enemy (out of its wormhole) below y 2.0 (the bottom third of the field) goes into a new `retreat` state: straight up at 9 m/s, through the bricks, harmless meanwhile, to just under its spawn height, then back to its sweep. Enemies higher up carry on. (A ship destroyed by an enemy already removes that enemy.)
- **Test:** an orbiting enemy by the ship is back near the top within 2 s and sweeping; one higher up is untouched.
- **Status:** Accepted

### D-361 — Tilt Breaker ends after level 20's boss
- **Date:** 2026-11-25
- **Decision (director):** after defeating the level-20 boss, show the GAME OVER screen with the score, until more levels are added.
- When the last level (`Sim.LEVEL_FILES.size()`, now 20) is cleared, the game skips the level outro and runs the game-over finale (D-044: fade, GAME OVER, FINAL SCORE, then high-score entry or the picker) with its music (D-320). The boss's death explosions play first. Levels no longer loop after 20 in normal play.
- **Dev:** `--tb-win-at=N` clears the bricks and kills the boss at N s.
- **Status:** Accepted

### D-362 — New director's music: Tilt Breaker levels 11–20, Turbo Run stations 2 and 3
- **Date:** 2026-11-25
- **Decision (director):**
  - "Tilt Breaker 2" (`tilt_breaker_2-original.m4a`, 2:21) is the gameplay music for Tilt Breaker's levels 11–20.
  - "Full Throttle" (2:46) and "Coastal Drive" (3:15) are Turbo Run's radio stations 2 and 3. The songs that were there (Maximum Overdrive, One More Round) move to stations 4 and 5.
  - M4A files are converted to MP3 before use.
- **Tilt Breaker:** `_level_music()` picks the track by level: levels 11–20 of each 20 (the same rule as the space backdrop, D-343) play `MUSIC_2`, the others `MUSIC` (D-318). It changes with a fade while the screen is black between levels 10 and 11, and a game started at level 11 or later (level select, `--tb-level`) opens with it.
- **Turbo Run's radio (supersedes D-308's station list):** 1 Turbo Run, 2 Full Throttle, 3 Coastal Drive, 4 Maximum Overdrive, 5 One More Round. The radio keeps five stations, so Nightlife and Dreamstate leave it; their files stay in the repo and credits, unused. The LCD credits the two new songs as "ORIGINAL SOUNDTRACK".
- **Join points (D-227), measured:** Full Throttle is at full strength from its first note (0.5 s); Coastal Drive from about 4.5 s.
- **Files:** each M4A (Opus) became an MP3 (LAME V0) beside the original in the director's asset folder, and the MP3 became the game's OGG (Vorbis q5) as usual: `racer/full_throttle.ogg`, `racer/coastal_drive.ogg`, `breakout/tilt_breaker_2_original.ogg`. Recorded in `assets/CREDITS.md`.
- **Test:** every station has a song file, title, credit, frequency and join point; both Tilt Breaker gameplay tracks exist.
- **Status:** Accepted

### D-363 — Turbo Run: "In Pursuit" plays during a police chase
- **Date:** 2026-11-25
- **Decision (director):** the director's "In Pursuit" (`In_Pursuit.m4a`, 3:10) plays while the police are chasing. It comes in quickly, from its start; at the bust, or once the police car is lost, it crossfades back to the song chosen on the radio.
- **When:** while a police car is in its `chase` state. It ends as the bust begins (not at the fine) and on `police_escape`. In 2P the music is shared, so it plays while either player is being chased.
- **In:** a 0.4 s crossfade (`PURSUIT_IN`) to the theme's first note. Its first 2 s are a quiet lead-in, and it is at full strength from about 2.4 s (measured).
- **Out:** a 3 s crossfade (`PURSUIT_OUT`) back to the radio's song, which picks up where it was when the chase began (`Audio.music_position()`, new) and not from its start.
- **Jingles:** only the radio's song and the chase theme swap. The finish and time-over jingles (D-311) are left alone, and take over from the chase theme as they did from the song.
- **How:** player 1's view (which owns the music) checks each frame of the race (`_pursuit_music`), so it needs no extra simulation events. The siren, lights and POLICE notices are unchanged.
- **Files:** `assets/audio/music/racer/in_pursuit.ogg`, converted as in D-362 (M4A→MP3→OGG Vorbis q5). Recorded in `assets/CREDITS.md`.
- **Checked:** silent dev runs with `--rc-police --rc-crash-at=12 --log-spikes`, 1P and 2P: the theme starts as the police car appears and the song returns at the bust. Not listened to. The escape path uses the same check and wasn't run.
- **Test:** the chase theme's file exists.
- **Status:** Accepted

### D-364 — Turbo Run: police backup, and bumped police cars slow more
- **Date:** 2026-11-25
- **Decisions (director):**
  - While the police are chasing, breaking the speed limit at another camera adds another police car to the pursuit.
  - Bumping into a police car slows it down, more than before.
- **Backup:**
  - **When:** a camera passed over 100 mph (D-156) while the lead car is in `chase` calls one more car from 140 m behind, as the first was. Up to `MAX_POLICE` 3 cars in a chase (lead developer's cap; the view builds that many cars).
  - **The lead car** (`police`, as before) pulls alongside and swerves in to ram.
  - **The second car** pulls alongside on the other side from the lead and holds there without swerving in, boxing the player in. To change sides it drops back and crosses behind the player.
  - **The third car** tails 9 m behind.
  - **Taking over:** a backup car becomes the lead when it gets `LEAD_SWAP` 6 m further up the road than the lead (the lead was bumped or held up), or when the lead gives up. Ram counts stay per car.
  - **Escaping:** each car gives up on its own (D-200). LOST THEM! and the bonus come only when the last chasing car is lost.
  - **A bust:** any car can make it. That car parks across the lane and gives the one fine as before (D-161, D-230); the others stop in line behind with their lights on, and all drive off after the fine.
  - **Police cars keep apart:** one right behind another holds back.
- **Bumps:**
  - A police car the player runs into now keeps 45 % of its speed (`RAMMED_SLOW`, was 55 %, D-198).
  - More contacts count as the player's bump (the police car slows and is shoved aside, no ram counted): any contact with a backup car, and steering into the lead car's side (over 1 m/s sideways towards it) while it isn't swerving in. Before, only running into it from behind did (D-198); a side contact was always a police ram.
- **How:** `Sim.backup` holds the extra cars per player. `_update_police` runs the existing one-car code for each car in turn as `police`, then picks the lead. The view has one rig per car (`_police_rigs`); the screen wash and the single siren follow the nearest car with its lights on. The DMD chase frame, the traffic's yielding and the chase music (D-363) follow the lead.
- **Notice:** each car that joins shows the same THE COPS! notice; no new text.
- **Dev:** `--rc-police --rc-backup=N` starts a chase with N backup cars close behind.
- **Tests:** a camera adds a car up to the cap; the two cars sit one on each side and the third behind; one car lost isn't an escape; a bust gives one fine and every car leaves; bumping a backup car or the lead's side slows it without a ram.
- **Checked:** screenshots of a three-car chase in the windowed and single layouts (the lead and the second car either side of the hero car). The bust and escape with several cars were tested in the simulation, not watched.
- **Status:** Accepted (amends D-135, D-198)

### D-365 — Turbo Run: no notice when a backup police car joins
- **Date:** 2026-11-25
- **Decision (director):** nothing is shown for extra police cars: no THE COPS!, no backup line. Supersedes D-364's "Notice".
- A backup car joining (`police_backup`) shows no TABLE message and no DMD flash. THE COPS! still shows for the first car of a chase (D-158).
- **The cap of three cars (D-364) stays.** The director's view: reaching it would mean the cameras come too often. For reference, cameras are 1,200–2,000 m apart (`Track.TRAP_GAP`), so a third car needs a chase that lasts past two more cameras, each passed over 100 mph. Camera spacing is unchanged.
- **Status:** Accepted

### D-366 — Turbo Run: the director's sunset chrome font
- **Date:** 2026-11-25
- **Decision (director):** a font cut from the director's `sunset_font.png` sheet (the same layout as Tilt Breaker's, D-358: A–M, N–Z, 0–9 ! ? & . , -) replaces the retro pixel title font ("sunset", D-062) everywhere in Turbo Run. All glyphs are one height except Q and the comma, whose tails hang below.
- **Where:** `TITLE_FONT` is "sunset_metal": PRESS START, the menu titles (graphics, start stage, car select, radio), the big race messages (3-2-1, GO!, THE COPS!, BUSTED!, …), NITRO, the rev hint, the finale, and the game's name in the picker and attract (via the game's info). PinPixel UI text and the DMD are unchanged.
- **Font:** `scripts/tools/gen_metal_font.py` now builds both painted fonts from a `FONTS` table (`python scripts/tools/gen_metal_font.py [name]`). Tilt Breaker's output is byte-for-byte the same.
- **Italic sheet:** the letters lean into each other's columns, so they can't be cut at transparent column gaps. A sheet marked `slant` is cut as connected shapes instead: specks are dropped, a small shape lying within a bigger one's span along the slant joins it (the dots of ! and ?), and each glyph keeps its place within its row. Then as D-357: one scale for all (capitals 132 px), top-aligned. Checked: every capital, digit and ! ? & is 131–132 px tall; Q reaches 145 and the comma 153.
- **Spacing:** no extra advance between letters (`gap` 0; the metal font uses 6), since italic boxes already leave air. `display_size` 29, by the same rule as D-354. `:` is built from two periods; anything else falls back to the old "sunset" pixel font.
- **Files:** `assets/fonts/title_sunset_metal.png/.json`; original in `assets/source/racer/`; recorded in `assets/CREDITS.md`.
- **Checked:** screenshots of attract (PRESS START), the radio (CHOOSE YOUR MUSIC) and the race start (GO!) in the windowed and single layouts.
- **Status:** Accepted

### D-367 — Turbo Run: menu choices in the sunset chrome font
- **Date:** 2026-11-25
- **Decision (director):** the new font (D-366) is also used for 1 PLAYER / 2 PLAYERS, for 8-BIT / 16-BIT / HD, and for the start stage ("STAGE 1", "BEACH", …).
- **The choice:** these rows were PinPixel text with "> <" markers and an accent colour. The painted font has no arrows and keeps its own colours, so the chosen row is at full brightness and the others are dimmed (55 % brightness, 70 % opacity). Nothing changes size or moves (D-352).
- **Start stage:** "STAGE n" sits between two plain "<" ">" arrows (PinPixel). It keeps the width of the widest text ("STAGE 10"), so the arrows stay put. The area name is in the font at scale 2.
- **Unchanged:** the small descriptions and hints (PinPixel) and the DMD.
- **Checked:** screenshots of the three screens (windowed and single layouts).
- **Status:** Accepted

### D-368 — Turbo Run: one dark backdrop for every menu, over the whole TABLE
- **Date:** 2026-11-25
- **Bug (director):** the effect that darkens the background behind menus and the results didn't cover the whole screen, and differed between screens.
- **Cause:** each menu added its own dark rectangle inside the UI layer. In landscape that layer is a fixed 16:9 shape centred on the TABLE (D-254), so on a wider window a strip at each side stayed bright. The strengths differed too: 35 % for players, graphics and start stage, 55 % for the radio and the results.
- **Fix:** one rectangle (`_dim`) on the TABLE itself, under the UI layer, filling it whatever its shape. It fades to `MENU_DIM` 50 % in the players, graphics, start stage and radio screens and behind the results, and fades out otherwise. The per-menu rectangles are gone. In 2P each half has its own.
- **Not dimmed, as before:** attract (PRESS START) and car select (its own showroom backdrop).
- **Checked:** screenshots at 2000x1047 (the director's window shape) of the players, graphics and radio screens: dark edge to edge.
- **Status:** Accepted

### D-369 — Turbo Run: oncoming horns at different pitches
- **Date:** 2026-11-25
- **Decision (director):** the oncoming cars' horns shouldn't all sound the same.
- Each honk picks one of seven pitches (`HORN_PITCHES`, 0.76x to 1.3x of the two horn tones, D-213), never the same as the honk before. It multiplies the Doppler pitch (D-213), so the approach and pass-by shift still works. The beeps get a little shorter or longer with the pitch.
- **Checked:** tests only; not listened to.
- **Status:** Accepted

### D-370 — Turbo Run: trucks have deeper horns
- **Date:** 2026-11-25
- **Decision (director):** trucks' horns are deeper by default.
- A honking truck picks from its own set (`HORN_PITCHES_TRUCK`, 0.5x to 0.66x), all below the deepest car horn (0.76x, D-369). The no-repeat rule still applies. Its beeps are longer, as the pitch stretches them.
- **Checked:** tests only; not listened to.
- **Status:** Accepted

### D-371 — Turbo Run: a blue/red font for police messages
- **Date:** 2026-11-25
- **Decision (director):** `cops_font.png`, the sunset font (D-366) in blue and red, is used for police-related messages.
- **Messages:** THE COPS!, BUSTED! and LOST THEM! (`_center_message(text, seconds, COPS_FONT)`). Every other big message keeps the sunset font. The DMD is unchanged.
- **Font:** "cops_metal", built by `gen_metal_font.py` with the same settings as "sunset_metal" (italic sheet cut as shapes, no extra letter gap, `display_size` 29). Files: `assets/fonts/title_cops_metal.png/.json`; original in `assets/source/racer/`; recorded in `assets/CREDITS.md`.
- **The flash (amends D-158):** THE COPS! still flashes red and blue, but as a light tint (was a full red or blue), so the font's own blue top and red bottom still show in both phases.
- **Checked:** screenshots of THE COPS! in the windowed and single layouts (debug key O). BUSTED! and LOST THEM! use the same call and weren't captured.
- **Status:** Accepted

### D-372 — Turbo Run: police cars collide with each other; a count over the lead car
- **Date:** 2026-11-25
- **Decisions (director):**
  - A number above the chasing police car shows how many more cars are coming behind it.
  - Police cars collide with each other, and slow down when they do.
- **The count:** a 3D number in the police font (D-371) floats above the lead car while it is chasing and at least one more car is in the chase. It shows the number of other police cars (1 or 2, D-364's cap). It is part of the 3D view, so it scales with distance and pixelates in the 8-BIT and 16-BIT modes like the car.
- **Collisions (supersedes D-364's "police cars keep apart"):** two police cars that overlap (the same box as the other car contacts) collide: the one behind drops to 60 % of the slower car's speed, the one ahead to 85 % of its own, and each is shoved 0.9 m sideways, turning away (D-239). A pair can't collide again for 0.8 s. Not during a bust, while they park. Event `police_clash` (position, speed): sparks and dust at the contact (D-292) and the bump sound.
- **Test:** a faster police car running into another slows both, the one behind more, and they end up apart.
- **Checked:** screenshots of the count over the lead car in a three-car chase (windowed and single layouts). The collisions were tested in the simulation, not watched.
- **Status:** Accepted

### D-373 — Turbo Run: "Turbo Run (Out of the Park Mix)" on station 3
- **Date:** 2026-11-25
- **Decision (director):** `Turbo_Run_(Out of the Park Mix).m4a` (3:26) replaces song number 3 on the radio.
- **Stations now:** 1 Turbo Run, 2 Full Throttle, 3 Turbo Run (Out of the Park Mix), 4 Maximum Overdrive, 5 One More Round. Coastal Drive (D-362) leaves the radio; its file stays in the repo and credits, unused.
- **Join point (D-227), measured:** at full strength from about 7 s.
- **Files:** `assets/audio/music/racer/turbo_run_out_of_the_park.ogg`, converted as in D-362 (M4A→MP3→OGG Vorbis q5). Recorded in `assets/CREDITS.md`.
- **Status:** Accepted

### D-374 — Turbo Run: "PICK YOUR RIDE"
- **Date:** 2026-11-25
- **Decision (director):** the car select title reads PICK YOUR RIDE (was CHOOSE YOUR CAR).
- Both texts change: the title (`RC_CHOOSE_CAR`) and the 2-player line, now "PLAYER n: PICK YOUR RIDE" (`RC_CHOOSE_P`).
- **Status:** Accepted

### D-375 — Turbo Run: the backup count moves to the DMD; no thump when a drift ends
- **Date:** 2026-11-25
- **Bugs (director):**
  - The number over the police car belongs on the DMD's police car, not on the car in the gameplay view. (Lead developer's reading of "the number on top of police car is in the DMD car, not the gameplay car": D-372's number was over the 3D car only.)
  - While drifting, besides the skid and the engine, a short deep noise sounds whenever the car changes angle; it should go.
- **The count (supersedes D-372's count):** the DMD's chase frame (D-162) shows "+N" in cyan over its police car, N being the other police cars in the chase. Nothing floats over the 3D cars any more.
- **The noise:** the drift-points sound (`rc_drift_bank`, D-121) plays each time a drift ends with points, which is whenever the car straightens or swings the other way. Its lowest part was a 100→55 Hz thump; that part is removed. The brass stab and the tyre swoosh stay. (Lead developer's diagnosis from the code; not confirmed by ear.)
- **Checked:** a screenshot of the DMD in a three-car chase. The sound was not listened to.
- **Status:** Accepted

### D-376 — Turbo Run: police count as x2 / x3; the skid loop no longer clicks
- **Date:** 2026-11-25
- **Decision (director):** the DMD's police count shows nothing for one car, "x2" for two and "x3" for three (was "+1", "+2", D-375).
- **Bug (director):** a periodic clicking noise while drifting.
- **Cause:** the skid sound is a short loop of a tone plus filtered noise. The tone joins up at the loop point but the noise didn't: its level jumped where the loop restarted, a click every 0.4 s, and the same 0.4 s of hiss repeating gave it a pulse.
- **Fix:** `_loop_wav` generates the noise a little past the loop's end and blends that tail (30 ms) into the start, so every loop joins smoothly (skid, engine, wind, rain, siren, passing cars). The skid loop is 1.2 s long (was 0.4 s), so its hiss repeats a third as often. (Lead developer's diagnosis from the code; not confirmed by ear.)
- **Status:** Accepted

### D-377 — Turbo Run: "High Tide" on station 4
- **Date:** 2026-11-25
- **Decision (director):** `High_Tide.m4a` replaces song number 4 on the radio.
- **Stations now:** 1 Turbo Run, 2 Full Throttle, 3 Turbo Run (Out of the Park Mix), 4 High Tide, 5 One More Round. Maximum Overdrive (Bogart VGM) leaves the radio; its file stays in the repo and credits, unused. Station 4's LCD credit is now ORIGINAL SOUNDTRACK.
- **Length:** the M4A's header says 2:42, but it holds 5:21 of continuous audio (no silent gap); the whole 5:21 is used.
- **Join point (D-227), measured:** at full strength from about 1.5 s.
- **Files:** `assets/audio/music/racer/high_tide.ogg`, converted as in D-362 (M4A→MP3→OGG Vorbis q5). Recorded in `assets/CREDITS.md`.
- **Status:** Accepted

### D-378 — Turbo Run: High Tide re-supplied at 2:42
- **Date:** 2026-11-25
- **Decision (director):** `High_Tide.m4a` was replaced with a 2:42 file; use that one (supersedes D-377's 5:21 length note).
- **Change:** `high_tide.ogg` reconverted from the new file (M4A→MP3→OGG Vorbis q5), 2:42. The inbox's `High_Tide.mp3` was regenerated from it too. Station 4 and its ~1.5 s join point (measured again) are unchanged.
- **Status:** Accepted

### D-379 — First-run controls setup
- **Date:** 2026-11-25
- **Decision (director):** the first time the game runs, it asks the player for the keys and buttons:
  1. Instructions: first run, set up your keys/buttons, ESC skips optional buttons, any key or button continues.
  2. Left (required), Right (required), Start (required), left magna save (optional), right magna save (optional), Exit.
  3. If magna saves weren't given, explain that LEFT + RIGHT held together provide their functions.
  4. Explain how to reach the operator menu; any key starts the game.
  The operator menu can run it again. Also (director): "our Launch and Start buttons are redundant".
- **Screen:** `shell/modes/setup.gd`, a shell mode on the TABLE (BACKGLASS: title; DMD: the button asked for). It reads raw presses with CabinetInput's capture, so it works whatever the bindings are. Nothing is stored until the last page is confirmed; then each button replaces that action's binding of the same kind (key or pad) and `operator.setup_done` is saved.
- **Lead developer's choices (open to the director):**
  - **Start and Launch:** the setup asks for one START button and stores it as the `launch` action. Every screen accepts LAUNCH wherever it accepts START, and only LAUNCH charges Tilt Breaker's shot, so that one button does everything. The two actions still exist separately in the code and in the operator's CONTROLS page; merging them fully is a separate decision.
  - **Exit is required:** the operator menu (hold EXIT 5 s) and leaving a game depend on it.
  - **Hints say what the buttons do today:** left magna = brake (Turbo Run), dash left (Tilt Breaker), fire (Sky Striker); right magna = shift gear, dash right, fire. (The request had shift on the left and brake on the right, and "launch ball" on both; the games aren't wired that way.)
  - **The LEFT + RIGHT note** is shown as asked. Today holding both shifts gear in Turbo Run and sets off the bomb in Sky Striker; Tilt Breaker has no dash without magna saves.
  - A key already given to another button in the same run is refused. ESC on a required button is refused.
- **Single-screen layout:** gamepads have a fixed layout there (D-256), so only keys can be set. A gamepad press on the first page skips straight to the last one.
- **When it shows:** at startup while `operator.setup_done` is false. Not on touch-only devices, in VR, headless, or in automated runs (`--press`, `--screenshot`, `--mode`, `--skip-setup`). `--mode=setup` shows it for testing. Existing installs have no `setup_done` yet, so they see it once.
- **Operator menu:** CONTROLS > RUN SETUP AGAIN (returns to the operator menu).
- **Test:** the pages in order; required and optional skips; a repeated key; START stored as launch; the magna note; the single-screen gamepad cases.
- **Status:** Accepted

### D-380 — Correction to D-379: Tilt Breaker's blaster is on LEFT + RIGHT
- **Date:** 2026-11-25
- **Correction (director):** in Tilt Breaker, holding LEFT + RIGHT charges and fires the blaster. D-379 was wrong to say only LAUNCH charges the shot: both flippers do it on every layout (D-074), and LAUNCH held does the same on a single screen (D-264).
- **So the setup's LEFT + RIGHT note holds in all three games:** Turbo Run shifts gear, Sky Striker sets off the bomb, Tilt Breaker fires the blaster. What the magna saves add in Tilt Breaker is the dash, which has no two-button equivalent.
- No code change.
- **Status:** Accepted

### D-381 — Turbo Run: the director's painted hand for the REV! hint
- **Date:** 2026-11-25
- **Decision (director):** `hand-sign.png` replaces the REV! hand icon (D-197). It is too high-res as supplied, and needs 16-BIT and 8-BIT versions.
- **Versions** (`scripts/tools/gen_hand_sign.py`, from `assets/source/racer/hand_sign.png`, 2048×2048):
  - **HD:** 216×216, smooth.
  - **16-BIT:** 48×48 pixel art, 20 colours.
  - **8-BIT:** 27×27 pixel art, 6 colours.
  The pixel versions have a hard edge and a dark 1 px outline, and are sized to that mode's own UI pixels (D-233), so each of their pixels is one screen pixel of the mode.
- **In game:** all three are square, with the fingertip at the left edge half-way down, and shown at 108×108 UI px (the hand itself is about 108×56; D-230's was 118×70). The game picks the version for the current graphics mode. Position, pokes (D-209) and the 2P downward-pointing form (D-297) are unchanged; REV! sits just above the hand.
- **Removed:** the drawn hand `rev_hand.png` and its generator `gen_rev_hand.py`.
- **Checked:** screenshots of the countdown in HD, 16-BIT and 8-BIT, windowed and single layouts. The 2P form wasn't captured.
- **Status:** Accepted

### D-382 — Turbo Run: painted fonts drawn with nearest-neighbour in 8-BIT and 16-BIT
- **Date:** 2026-11-25
- **Bug (director):** the racer's fonts are blurry in the 16-BIT and 8-BIT modes. Reduce them with nearest-neighbour instead, keeping the solid colours.
- **Cause:** the painted fonts (D-366, D-371) are large atlases shrunk with smooth, mipmapped filtering (D-354). That is right in HD, but in the low-resolution UI (D-233) it blended the colours into a soft smear.
- **Fix:** in 8-BIT and 16-BIT, every label in a painted font is sampled with nearest-neighbour from the full-size atlas, through `games/racer/shaders/hard_text.gdshader`, which also makes each glyph pixel fully solid or fully clear (no half-transparent edge). HD keeps the smooth filtering. The game switches them when the graphics mode changes (`_refont`; `UI.styled_label` marks such labels with `smooth_font`).
- **Applies to:** all the racer's text in those fonts: menus, PICK YOUR RIDE, REV!, GO!, the police messages, the finale.
- **Checked:** screenshots in 8-BIT and 16-BIT (graphics menu, car select, countdown; single layout, and the 16-BIT countdown windowed), and HD unchanged.
- **Status:** Accepted

### D-383 — Windows remember where they were left
- **Date:** 2026-11-25
- **Decision (director):** the game remembers the last window position and size, in case the windows are moved by hand.
- **Which windows:** the windowed layout's three (TABLE, BACKGLASS, DMD) and the single-screen layout's one. The cabinet layouts (2 and 3 screens) fill their monitors and are unchanged; the browser and Android have no window to place.
- **What is kept:** position, size and whether it was maximised, per window and per `windowed_monitor` setting (so choosing another monitor in the operator menu still starts from that monitor's default). Stored in `pingames.cfg` under `[windows]`, about a second after a window stops moving.
- **Coming back:** a stored place is used only if the window's top strip would still be on a connected monitor (and the size is sane); otherwise the default layout is used.
- **Dev runs:** off whenever a run places or sizes the windows itself or is automated (`--dev-offscreen`, `--screenshot`, `--press`, `--single-size`, `--single-portrait`, the preview flags), so test runs stay repeatable and never write to the real settings.
- **Test:** reading a stored place back; a place off every monitor, above the screen, or malformed is ignored.
- **Not checked live:** moving a real window and restarting needs the game in the foreground on the director's desktop; only the stored-place logic is tested.
- **Status:** Accepted

### D-384 — Turbo Run: the director's pixel-art fonts for 8-BIT and 16-BIT
- **Date:** 2026-11-25
- **Decision (director):** `sunset_font_8bit.png` and `sunset_font_16bit.png` are the title font for the 8-BIT and 16-BIT modes; the police fonts can be recolours of them. (This follows a test of a dark inner line drawn by shader on the painted font, which came out uneven because the painting has its own edge; that test is removed.)
- **Reading the sheets** (`scripts/tools/gen_pixel_font.py`): each sheet is pixel art enlarged on a grey card (2730×1536; one art pixel is 10.66 px on the 8-bit sheet, 5.33 px on the 16-bit one). Every art pixel is read back from the middle of its cell, the card and the soft glow round the letters are removed, and the colours are snapped to the art's most used ones (4 for 8-bit, 14 for 16-bit). Letters are found by their bright fill, since neighbours touch through their dark lines. ":" is two of the sheet's periods; marks the sheet lacks fall back to the old pixel font.
- **Fonts** (`assets/fonts/title_*.png/.json`, marked `"pixel": true`): `sunset_8` (21 px tall), `sunset_16` (42 px), and `sunset_16s`, the 16-bit art at half size (21 px), made by the script. Police versions `cops_8`, `cops_16`, `cops_16s`: the yellows turn blue and the reds stay red, the dark line unchanged.
- **In game (supersedes D-382 for these fonts):** in 8-BIT and 16-BIT every label in the painted sunset or police font switches to the pixel version, drawn one art pixel per screen pixel, unfiltered; HD keeps the painted fonts. `UI.styled_label` records each label's style and scale so the game can switch when the graphics mode changes. The D-382 shader is removed.
- **Sizes:** pixel fonts only come in whole sizes, so text sizes differ from HD in these modes:
  - 8-BIT: all text uses the one 21 px font (84 UI px tall). Titles and REV! are about 45 % taller than in HD, menu choices about the same, the big centre messages (GO!, THE COPS!) smaller.
  - 16-BIT: titles and smaller text use the half-size font (47 UI px, a little smaller than HD's 58); menu choices and centre messages use the full 42 px font (94 UI px).
- **Lead developer's note:** the half-size 16-bit font is a machine reduction of the director's art and is rougher than the two drawn sheets; a drawn sheet at that size would replace it directly.
- **Checked:** screenshots of the menus, car select, radio, countdown and THE COPS! in both modes, windowed and single layouts; HD unchanged.
- **Status:** Accepted

### D-385 — Turbo Run: the pixel fonts are hand-finished by the director
- **Date:** 2026-11-25
- **Decision (director):** the six pixel-font images of D-384 (`assets/fonts/title_sunset_8/16/16s.png`, `title_cops_8/16/16s.png`) were cleaned by hand: stray pixels removed, missing pixels filled. These files are now the masters.
- **Consequence:** `scripts/tools/gen_pixel_font.py` would overwrite them, so it refuses to run without `--force`. The `.json` glyph boxes are unchanged.
- **Checked:** all six keep their size, have no half-transparent pixels, nothing outside a glyph's box, and the same number of colours as before.
- **Status:** Accepted

### D-386 — Turbo Run: police pixel fonts re-made from the cleaned sunset ones
- **Date:** 2026-11-25
- **Context:** the director fixed the remaining holes in the sunset pixel fonts (D-385). The three police images hadn't been updated with those fixes, and the two 16-bit ones had turned pink over purple.
- **Change (lead developer, following D-384's "the police fonts can be recolours"):** `title_cops_8/16/16s.png` are recoloured again from the current sunset images: yellows and light oranges to blue, everything warmer to red, the dark line unchanged. `gen_pixel_font.py --police` does only this, so it can be repeated after any further hand edit of the sunset images.
- **Kept:** the director's previous police images are in `exports/font_backup/` (not in the repo).
- **Status:** Accepted

### D-387 — Scanlines for the 8-BIT and 16-BIT modes, an operator option
- **Date:** 2026-11-25
- **Decision (director):** add a scanline effect to Turbo Run's 8-BIT and 16-BIT modes, in the manner of MAME's scanline pass; it must be optional, switched on in the operator menu.
- **Effect** (`games/racer/shaders/scanlines.gdshader`, written for this game; MAME's file was the reference for the idea only, no code taken): one bright line per low-resolution row (270 or 480 rows on the short side) with a darker gap between rows. Bright pixels spread into the gap and dark ones leave it wider, as on a tube. A small brightness boost makes up for the light the gaps take. It covers the 3D view and the UI layer alike. Under about two screen pixels per row it fades out, since the lines can't be drawn evenly that small.
- **Option:** `operator.scanlines`, **off by default**; operator menu, first page: SCANLINES (8-BIT / 16-BIT) ON / OFF. HD is never affected.
- **Checked:** off by default; on in 8-BIT and 16-BIT, windowed and single layouts; the menu entry.
- **Status:** Accepted

### D-388 — EXIT steps back one menu inside a game's menus
- **Date:** 2026-11-25
- **Decision (director):** in menus the quit button should just go back one menu.
- **Rule:** game modules get `back() -> bool` (`core/game_module.gd`). On EXIT or BACK the shell asks the game first; a game showing one of its menus steps back and returns true. Otherwise EXIT does what it did (leaves; on a single screen asks QUIT GAME?, D-260) and BACK does nothing.
- **Turbo Run:** music → car select (2P: player 2's car → player 1's car) → start stage → graphics → players (when two can play) → title. From the title EXIT leaves the game. Stepping back from the music select returns to the title music; stepping back to the players menu undoes the 2-player choice.
- **Tilt Breaker:** difficulty → start level → players (when two can play) → title. To make this possible the 2-player game is now set up when the last menu is confirmed, not when 2 PLAYERS is picked. The start level keeps its value when stepped back to.
- **Sky Striker:** has no menus; unchanged.
- **Checked:** step-back sequences in both games by scripted runs (single layout).
- **Status:** Accepted

### D-389 — Turbo Run HUD: score, clock and stage in the title font; no buttons text
- **Date:** 2026-11-25
- **Decision (director):** use the new fonts for the timer, the stage text and the score; remove the "4 BUTTONS / 2 BUTTONS" text.
- **Change:** those three labels use the title font (painted in HD, the pixel fonts of D-384 in 8-BIT / 16-BIT). The SCORE and TIME captions stay in the UI font. The buttons text and its two strings are removed.
- **Low time:** the font keeps its own colours, so the clock no longer turns yellow; it still flashes red under 10 s. In 2P the position (1ST / 2ND) no longer changes colour.
- **Portrait layout (lead developer):** the title font is much wider than the old one (in 8-BIT every label is 84 UI px tall), and score + clock + stage no longer fit in one row at high scores. In portrait the clock is alone on the first row and score (left) and stage (right) share the row under it. Landscape is unchanged (clock under the score, stage at the right).
- **Status:** Accepted

### D-390 — Turbo Run: pixel-art logos for 8-BIT and 16-BIT
- **Date:** 2026-11-25
- **Decision (director):** the director wants to edit the 8-bit and 16-bit logos.
- **Files:** `assets/textures/racer/logo_8.png` (225 px wide, 8 colours) and `logo_16.png` (400 px wide, 24 colours): first drafts reduced from the painted logo by `scripts/tools/gen_racer_logo_pixel.py`, one image pixel per screen pixel of the mode, hard edge. The title screen shows them unfiltered in those modes; HD keeps `logo.png`. The director finishes them by hand; the script refuses to run again without `--force`.
- **Status:** Accepted

### D-391 — Turbo Run: a repaint leaves the car's lamps their own colours
- **Date:** 2026-11-25
- **Decision (director):** the car recolouring should not affect the lights of the car.
- **Change** (`car.gdshader`): inside each model's lamp areas (the same boxes that light up at night and when braking, D-144) the texture keeps its own colour. On the models whose tail box is wider than the lamps, only lens colours are kept there (reds and the dark housings), so the paint round them is still repainted.
- **Dev:** `--rc-paint=N` races the chosen car in paint N.
- **Status:** Accepted

### D-392 — Turbo Run: white rim removed from the tall forest trees
- **Date:** 2026-11-25
- **Bug (director, screenshot):** the tall trees had white borders.
- **Cause:** the cut-outs kept a pale rim of their white background along the edge (about 15 % of `pine_1`'s edge pixels, 8 % of `pine_2`'s).
- **Fix:** `scripts/tools/defringe_sprites.py`: pale, colourless pixels within 5 px of the edge, and the half-clear ones, take the colour of the nearest proper pixel. The shape is unchanged. Applied to `sprites/racer/hd/pine_1.png` and `pine_2.png`.
- **Not changed:** `tree_cypress`, `tree_oak`, `fern` and `palm_1` measure a similar rim; left until the director asks (the snow spruce's white is its snow).
- **Status:** Accepted

### D-393 — Test windows open on the second monitor
- **Date:** 2026-11-25
- **Decision (director):** open the Godot windows on the second screen. Supersedes D-355's off-the-desktop default.
- `scripts/dev_run.sh` starts the window centred on monitor 1 (counted from 0; `PINGAMES_DEV_MONITOR` changes it) and passes `--dev-screen=N`, which makes `Screens` move every window it opens onto that monitor, keeping each one's place within it. They still never take focus. With no such monitor they go off the desktop as in D-355, and `PINGAMES_DEV_HIDDEN=1` asks for that.
- Window places are not remembered in these runs (D-383).
- **Status:** Accepted

### D-394 — Turbo Run: rim clean-up on four more sprites; 8-bit font updated
- **Date:** 2026-11-25
- **Decision (director):** fix `tree_cypress`, `tree_oak`, `fern` and `palm_1` as well (the "not changed" list of D-392).
- **Done:** `scripts/tools/defringe_sprites.py` applied to those four files in `sprites/racer/hd/`. Shapes unchanged.
- **Font:** the director updated `title_sunset_8.png` again; `title_cops_8.png` re-made from it (`gen_pixel_font.py --police`, D-386).
- **Status:** Accepted

### D-395 — Turbo Run: the snow spruce's snow was see-through
- **Date:** 2026-11-25
- **Bug (director):** `pine_snow` had transparent pixels where it should be white, inside the outline.
- **Cause:** removing the white background had also removed the white snow.
- **Fix:** `scripts/tools/fill_sprite_holes.py`: every clear or half-clear pixel that the outside can't reach becomes solid, laid over snow white (244, 248, 255). The outline is unchanged. Applied to `sprites/racer/hd/pine_snow.png`.
- **Status:** Accepted

### D-397 — Test windows: on the monitor that isn't the main one, never flashing on the main
- **Date:** 2026-11-25
- **Bug (director):** after D-393 the test windows appeared in the middle of the main screen. Monitor 1 is the main one on the director's PC, and the window was opened centred on it.
- **Fix (supersedes D-393's placement):** the windows start off the desktop again (D-355). `Screens` then puts them on the first monitor that is not the main one (`--dev-screen=other`), by its top-left corner. A window bigger than that monitor runs off its far edges, not onto the main monitor. A test window is never put on the main monitor: with a single monitor it stays off the desktop.
- **Status:** Accepted

### D-396 — Turbo Run forest: the director's broadleaf tree
- **Date:** 2026-11-25
- **Decision (director):** `tree.png` (asset folder) is another tree for the forest.
- **Asset:** copied to `assets/source/racer/tree_forest.png`; `scripts/tools/prepare_forest_tree.py` writes `sprites/racer/hd/tree_forest.png` (trimmed, 1000 px tall, its soft pale glow removed, rim cleaned as in D-392).
- **In the forest (lead developer's choices):** sprite kind `tree_forest`, 14 m tall (the pines are 17 m and 13 m), sized like the pines. About one tree in four in the two back rows; none in the row nearest the road, because its crown is 12 m wide and would hang over the tarmac.
- **Status:** Accepted

### D-398 — Turbo Run: the snowy rock's snow cap was see-through
- **Date:** 2026-11-25
- **Bug (director):** `snow_rock` had transparent pixels inside the outline.
- **Cause:** as with the snow spruce (D-395), the white snow went with the white background; here only a thin, broken line of the cap's edge was left, so the cap was not enclosed.
- **Fix:** `fill_sprite_holes.py --gap 6` thickens the outline while tracing the outside, so breaks up to about 12 px don't let it in; the cap is filled with snow white. Applied to `sprites/racer/hd/snow_rock.png`.
- **Status:** Accepted

### D-399 — Turbo Run: beach houses 25 % bigger
- **Date:** 2026-11-25
- **Decision (director):** make the houses beside the beach 25 % bigger.
- **Change:** `house_1` 5.5 → 6.9 m, `house_2` 8.0 → 10.0 m, `house_3` 5.0 → 6.25 m tall (widths follow). The lifeguard tower is unchanged. They stand 16–26 m from the kerb, so none reaches the road.
- **Status:** Accepted

### D-400 — Turbo Run HUD: score under the stage, clock higher
- **Date:** 2026-11-25
- **Decision (director):** move the score under the STAGE and push the timer a bit up.
- **Change:** the SCORE caption, the score and the drift points sit under the stage text at the top right, right-aligned, in both layouts. The clock starts 16 px higher (46 px from the top, was 62), just under the radar lights; in landscape it is now the first thing at the top left, where the score was. Supersedes D-389's portrait row of score left / stage right.
- **Status:** Accepted

### D-401 — Turbo Run HUD: TIME and SCORE in the title font; the two blocks placed
- **Date:** 2026-11-25
- **Decision (director, marked screenshot):** TIME in the sunset font, centred over its number; SCORE in the sunset font too. A green square marked the time block (top left, under the radar lights) and a red one the stage + score block (top right).
- **Change:** both captions use the title font (the pixel fonts in 8-BIT / 16-BIT). The time block is as wide as its widest line with TIME centred over the number. Both blocks start 78 px from the top, clear of the radar lights (supersedes D-400's 46 px), and in landscape 82 px in from the sides, as marked. Portrait keeps the clock in the middle and 40 px side margins.
- **Status:** Accepted

### D-402 — Turbo Run: "Turbo Pixel" on station 5; no Bogart VGM credit in Turbo Run
- **Date:** 2026-11-25
- **Decision (director):** `Turbo_pixel.m4a` replaces the fifth song; remove Bogart VGM from the credits.
- **Stations now:** 1 Turbo Run, 2 Full Throttle, 3 Turbo Run (Out of the Park Mix), 4 High Tide, 5 Turbo Pixel: all the director's, all credited ORIGINAL SOUNDTRACK on the radio. One More Round leaves the radio; its file stays in the repo and in `assets/CREDITS.md`, unused.
- **Credits:** the two Bogart VGM pages are gone from Turbo Run's title-screen DMD cycle (now logo, hints, high scores), and their strings are removed.
- **Length:** the M4A's header says 1:57, but it holds 2:17 of continuous audio (no silent gap), as High Tide's first file did (D-377); the whole 2:17 is used.
- **Join point (D-227), measured:** at full strength from the start (0.5 s).
- **Files:** `assets/audio/music/racer/turbo_pixel.ogg`, converted as in D-362 (M4A→MP3→OGG Vorbis q5).
- **Open (lead developer):** the game selection menu still plays Bogart VGM's Chillwave Nightdrive (D-308), which is CC BY 3.0 and needs a credit shown with the game. The Turbo Run DMD pages were the only in-game credit. Until the director decides (another menu track, or a credit kept somewhere), builds made from this state would play that track uncredited.
- **Status:** Accepted

### D-403 — The game selection menu plays the director's "Start Menu"
- **Date:** 2026-11-25
- **Decision (director):** replace Chillwave Nightdrive with `Start_menu.m4a`. Supersedes D-308's choice of song, and closes D-402's open point.
- **File:** `assets/audio/music/shell/start_menu.ogg` (33 s, looped; M4A→MP3→OGG Vorbis q5). Its length matches its header and it has no silent lead-in.
- **Result:** the game no longer plays any Bogart VGM track, so no CC BY credit is owed in the game. The five `bogart_*.ogg` files stay in the repo with their rows in `assets/CREDITS.md`, unused.
- **Status:** Accepted

### D-404 — Turbo Run HUD: drift points in the title font
- **Date:** 2026-11-25
- **Decision (director):** the drift score notification at the right of the screen must use the sunset font.
- **Change:** the DRIFT line under the score uses the title font at its smallest size (the pixel fonts in 8-BIT / 16-BIT). `--rc-drift-show` (dev) keeps it on screen.
- **Status:** Accepted

### D-405 — Turbo Run: out of time under 50 mph, the car just stops
- **Date:** 2026-11-25
- **Decision (director):** when running out of time, if the car is going under 50 mph don't do the sideways drift, just stop it.
- **Change:** the view decides at the moment time runs out: below 50 mph shown, the car brakes to a stop facing ahead, with no sideways turn, tyre smoke or squeal (D-105's slide is for 50 mph and over). The slide past the finish line (D-222) is unchanged. The simulation is unchanged: the car slows the same way, and a checkpoint reached on momentum still saves the run.
- **Status:** Accepted

### D-406 — Turbo Run: the time-over slide starts at 100 mph
- **Date:** 2026-11-25
- **Decision (director):** make it under 100. Supersedes D-405's 50 mph: out of time below 100 mph shown, the car just brakes to a stop facing ahead; at 100 mph and over it slides sideways as before.
- **Status:** Accepted

### D-407 — Turbo Run: the skid squeal no longer flutters
- **Date:** 2026-11-25
- **Bug (director):** turning and drifting still plays a repetitive noise that should not be there; only the skid and the engine should be heard. D-376's fix did not remove it.
- **Measured this time:**
  - The simulation holds the drift steadily (no on/off flicker of the drift or the auto-brake), and no one-shot sound repeats during a drift.
  - The skid loop recorded through the game's mixer has no click where it joins, so the join was not the noise; D-376's diagnosis was wrong.
  - The squeal's tone had its pitch wobbled 25 times a second (883–1017 Hz), a constant rapid flutter over the hiss. It is the only repeating thing in the drift sound.
- **Fix:** the 25 Hz wobble is gone. The squeal's pitch now wanders slowly (three sweeps of 0.4, 0.8 and 1.2 Hz, 904–1006 Hz in all), with a little second harmonic, at the same loudness. The loop is 2.4 s (was 1.2 s), so the hiss repeats half as often. The recording confirms no pitch movement faster than 1.2 Hz and no click.
- **Not confirmed by ear:** test runs are silent (D-100); the director's ear is the check. D-376's smooth loop joins stay.
- **Status:** Accepted

### D-408 — Turbo Run: nitro tanks rock, cast a shadow, and are easier to collect
- **Date:** 2026-11-25
- **Decision (director):** the nitro pick-ups wobble, get a shadow, and their collision area grows 10 % on each side.
- **Wobble (lead developer's reading of "wobble horizontally up and down"):** the tank rocks like a seesaw, one end up as the other goes down, 0.2 rad (about 11°) each way, about once every 1.3 s, about its middle. It keeps its up-and-down bob (D-103) and the stepped frames of the retro modes.
  - The sprite shader faces the camera and ignores a node's rotation, so `sprite.gdshader` has a `roll` (and `roll_pivot`) value, set once per frame for the nitro sprite through `Sprites.set_roll`. Every tank rocks in step.
- **Shadow:** a soft dark blob on the road under each tank, 2.4 m wide and 3.6 m along the road (long, because the chase camera sees it nearly edge-on), shrinking 15 % as the tank rises. It is darker than the scenery's blobs (D-253) so it reads on asphalt, and fades at night and in tunnels as they do.
- **Collision:** the reach is 1.87 m to each side (was 1.7) and 0.66 of a car length ahead and behind (was 0.6): `Sim.PICKUP_DX`, `Sim.PICKUP_DS`.
- **Checked:** screenshots in the windowed and single layouts.
- **Status:** Accepted

### D-409 — Turbo Run: D-407's skid squeal reverted
- **Date:** 2026-11-25
- **Decision (director):** the new skid sound is worse, and the repetitive noise is still there. Supersedes D-407.
- **Change:** the skid loop is back to what it was before D-407 (950 Hz squeal with its 25 Hz wobble, 1.2 s loop). D-376's smooth loop joins stay.
- **What this rules out:** the noise is not the skid loop. The director describes it as close to the upshift sound, repeated.
- **Open (lead developer):** the next suspect is the engine's rev limiter (D-112), which drops the engine's pitch 18 times a second while the revs are in the red, as in L gear at its top speed. In a simulated run it was active in 15 % of drift frames when bends were taken in L and never in H. Not changed yet: waiting for the director to say whether the noise comes with the needle in the red.
- **Status:** Accepted

### D-410 — Turbo Run: the director's sound for menu selections
- **Date:** 2026-11-25
- **Decision (director):** use `start_sfx.m4a` for menu selections in the racing game.
- **Change:** converted M4A→MP3→OGG (D-023), to `assets/audio/sfx/racer/start_sfx.ogg` (2.0 s, not looped). Turbo Run plays it as `rc_menu_ok` wherever it played the shared synth `start` jingle: entering the players, graphics, car select and radio screens, and confirming the radio song to start the race. Moving between options keeps `rc_shift`; an invalid pick keeps `error`. Other games and the shell keep the synth `start`.
- **Status:** Accepted

### D-411 — Turbo Run: the director's checkpoint sound; menu and checkpoint sounds restart instead of overlapping
- **Date:** 2026-11-25
- **Decision (director):** play `checkpoint.m4a` when crossing a checkpoint. If menu selections are pressed quickly, stop the previous sound for the new one.
- **Change:** converted M4A→MP3→OGG (D-023), to `assets/audio/sfx/racer/checkpoint.ogg` (3.2 s, not looped). It is registered as `rc_checkpoint` and replaces the synth brass fanfare, which is removed. `rc_menu_ok` (D-410) and `rc_checkpoint` are now in `RESTART_SFX`: starting either stops its own previous play if it is still sounding. The checkpoint is included because at 3.2 s two close checkpoints would overlap (lead developer's call).
- **Status:** Accepted

### D-412 — Turbo Run: the checkpoint sound doesn't restart
- **Date:** 2026-11-25
- **Decision (director):** checkpoints are far apart, so two can't be crossed within the 3.2 s of the sound. Supersedes D-411's inclusion of `rc_checkpoint` in `RESTART_SFX`.
- **Change:** `RESTART_SFX` holds only `rc_menu_ok`. The checkpoint sound always plays to the end.
- **Status:** Accepted

### D-413 — Turbo Run: the menu selection sound fades out
- **Date:** 2026-11-25
- **Decision (director):** fade out the end of the `start_sfx` jingle (D-410).
- **Change:** `start_sfx.ogg` is re-made from the MP3 with a 0.55 s quarter-sine fade-out from 0.6 s (just after the peak at 0.45 s) and cut at 1.2 s, dropping the near-silent tail. It was 2.0 s. The MP3 and M4A in the asset inbox are unchanged.
- **Status:** Accepted

### D-414 — Turbo Run: the director's edited checkpoint sound
- **Date:** 2026-11-25
- **Decision (director):** the director edited `checkpoint.mp3` in the asset inbox.
- **Change:** `checkpoint.ogg` is re-made from the edited MP3 (OGG Vorbis q5). It is 1.7 s (was 3.2 s), with no leading silence. The M4A is no longer the source.
- **Status:** Accepted

### D-415 — Turbo Run: gates are cloth banners hanging from poles
- **Date:** 2026-11-25
- **Decision (director):** make the checkpoints more like cloth banners hanging from poles, as sprites if needed.
- **Change:** the START, CHECKPOINT and FINISH! gates are no longer 3D boxes (posts, a solid beam and a floating `Label3D`). Each gate is one painted sprite (`games/racer/gate_art.gd`): two poles with red bands, a base plate and a gold finial, a rope between their tops, and a cloth banner hung from it by loops, with the gate's `tr()` text in PinPixel (shrunk in steps of 12 to fit long translations). Checkpoint and start banners are red with cream piping; FINISH! keeps D-223's deeper red and bigger yellow letters, with chequered hems, and the chequered line on the road.
- **How:** the art is drawn once per text into a `SubViewport` (`_gate_texture`, cached per game) and shown on a 48 × 20 divided quad by `shaders/banner.gdshader`. The rope and banner sag 0.35 m in the middle. The cloth ripples up to 0.32 m with gusts, still at the rope, freest at the hem, pinned at its ends, and the poles never move. The gates are unshaded like the sprites, so the ripple also shades the folds. RETRO pixelates the gate at 20 texels per metre (finer than the sprites' ~12 so the text reads) and bands colours; the wave moves in stepped frames (10 or 20 fps, D-098), smoothly in HD. At night the gates take half the sprites' moonlit tint, because the old beam glowed and the text must stay readable.
- **Sizes:** the poles stand where the old posts did (9.5 m from the road's centre); the banner is 3.0 m deep (FINISH! 3.8 m), its top 9 m up; letters are about 1.8 m tall.
- **Dev flag:** `--rc-at-gate[=N]` starts the race N m (default 60) before the next checkpoint gate.
- **Checked:** screenshots of CHECKPOINT in 16-BIT and HD, FINISH! in the windowed layout, START at night in 8-BIT in the single layout.
- **Status:** Accepted

### D-416 — Turbo Run: nitro tanks are collected from further to the sides
- **Date:** 2026-11-25
- **Decision (director):** the nitro pick-up's collision is too small; collect them from a bit further away on the sides.
- **Change:** the side reach (`Sim.PICKUP_DX`, car centre to tank centre) is 2.4 m, up from D-408's 1.87 m (+28 %). A lane is 3.75 m wide, so a car still has to move towards the tank's lane rather than collect it from the middle of the next lane. The reach along the road (0.66 of a car length) is unchanged.
- **Status:** Accepted

### D-417 — Windows renders with DirectX 12 (Vulkan as fallback)
- **Date:** 2026-11-25
- **Decision (director):** move the Windows build to DirectX 12, in preparation for stereo 3D on the Leia SR display, whose SDK weaves only through DirectX 9–12 or OpenGL.
- **Change:** `project.godot` sets `rendering/rendering_device/driver.windows="d3d12"` with `fallback_to_vulkan=true`, so a PC without DirectX 12 starts on Vulkan. Forward+ is unchanged. Web and Android keep their own renderers.
- **Checked:** Turbo Run (HD, clear weather) and Tilt Breaker look the same as on Vulkan, including the three-window layout; with vsync off Turbo Run ran at ~700 fps on DirectX 12 against ~620 on Vulkan (short runs, RTX 5080). The exported release build starts on D3D12 12_0. Not measured: first-launch shader cache stutter.
- **Status:** Accepted, pending the director's playtest

### D-418 — Stereo 3D for Leia SR displays: Turbo Run and Tilt Breaker (branch `stereo-3d`)
- **Date:** 2026-11-25
- **Decision (director):** make the two 3D games stereoscopic with the LeiaSR SDK. Turbo Run: the 3D play area in depth, the UI and DMD floating in front. Tilt Breaker: the ship, bricks and plasma floating in front of the 3D background further away; the stars at different distances.
- **Native bridge:** a GDExtension, `LeiaSR` (`native/leiasr/`, C++ on godot-cpp's 4.5 branch at a pinned commit, built by `scripts/build_leiasr.ps1` with the VS 2022 Build Tools; the DLL is committed in `native/bin/` through LFS). It connects to the SR service, finds the SR display, reads the tracked eye positions, and runs the SDK's DirectX 12 weaver on Godot's own D3D12 device and command queue (D-417). The SR runtime DLLs are delay-loaded, so the extension loads on any Windows PC; nothing happens without the SR software and an active SR display. Leia's runtime is not redistributed: stereo only works on PCs with it installed.
- **Stereo layer** (`core/stereo.gd`, autoload `Stereo`), single-screen layout only: each eye is a stack of layers, back to front, each shifted sideways for its depth. A game registers its layers (its 3D from a left and a right camera; backgrounds); the whole single-screen page (HUD, DMD, side panels) is drawn once into a transparent overlay without the game's 3D, and floats 14 px (at a 1920-wide window) in front. The pair is laid out side by side at the window's size per eye and woven into the window (fullscreen on the SR display) each frame; the weave runs on the render thread and uses the previous frame's pair (one frame of latency).
- **Modes:** `--stereo=sr` (the default when an SR display is found; `auto` waits at most 0.5 s), `sbs` and `anaglyph` (dev previews in the window, for screenshots), `off`.
- **Turbo Run:** a second pixel viewport shares the world; two perspective cameras either side of the chase camera, parallel with shifted frusta, converge 1.5 m past the car (the car at the screen's depth, a touch in front); the horizon's parallax is 1.2 % of the image width. Both eyes go through the pixel pass. Scanlines are off in stereo (they read the screen behind, which the overlay lacks). Not in two-player mode.
- **Tilt Breaker:** in stereo the TABLE draws only its 2D; two transparent eye viewports share its world through an orthographic pair turned 0.45° about the playfield's centre, so the ship, bricks and plasma sit at the screen's depth and the planet and space backdrop lie behind. The starfield's three bands are drawn separately behind them (far −30, mid −25, near −21 px); the far band brings the dark of space.
- **Checked (side-by-side screenshots, parallax measured between the eyes):** Turbo Run: HUD in front, car at the screen, horizon behind. Tilt Breaker: DMD and panels in front, ship and bricks at the screen, planet behind, stars furthest. Normal runs unchanged. **Not yet checked:** weaving on the SR display. The Odyssey 3D (G90XF) was connected but not active on the desktop, so the SR service reported no display.
- **Open:** head-tracked cameras (the eye positions are read but not yet used to move the cameras), and depth tuning on the display.
- **Status:** In progress

### D-419 — Stereo 3D: weaving runs on the Odyssey 3D
- **Date:** 2026-11-25
- **Report (director):** `--stereo=sbs` only shows the side-by-side preview in a window; the Samsung needs woven 3D through the LeiaSR service, fullscreen.
- **Finding:** `sbs` and `anaglyph` are dev previews only (D-418). The woven output is `sr`, the default once an SR display is active. Earlier the Odyssey 3D was connected but not on the desktop, so `sr` could not start. With the display active (desktop 1920×1080 at 0,0, physical 59.7 × 33.6 cm), `--layout=single` found it, went fullscreen on it at 3840×2160, created the DirectX 12 weaver, and the captured frame shows the woven interlace. To run: `scripts
un.ps1 --layout=single` (or add `--stereo=sr`).
- **Status:** Accepted; 3D look and depth to be judged by the director on the display

### D-420 — Stereo: less ghosting on Turbo Run's road; Tilt Breaker's stars drift steadily
- **Date:** 2026-11-25
- **Report (director):** ghosting on the road markings. In Tilt Breaker, make the background stars move more noticeably, always in one direction.
- **Ghosting:** the near road (bottom of the view, 4–5 m) stood well in front of the screen with D-418's convergence at 9.5 m, so its bright markings had the largest parallax in the scene. The screen's depth is now 5 m ahead (the near road; the car just behind the screen) and the horizon's parallax is 1.0 % of the width (was 1.2 %). The weaver is told the pair is sRGB-encoded (`setShaderSRGBConversion(true, true)`), so its crosstalk cancelling works in linear light, and its latency is 3 frames (the weave reads the previous frame's pair, plus Godot's frame queue) for eye prediction (`LeiaSR.configure`).
- **Stars (mono and stereo):** the starfield drifts 4× faster (`STAR_DRIFT` 0.016 rad/s, was 0.004). The ship's movement still speeds it up or slows it, but never below a quarter of the drift, so it never reverses.
- **Status:** Accepted, pending the director's look on the display

### D-421 — Stereo: head tracking
- **Date:** 2026-11-25
- **Decision (director):** add head tracking.
- **How:** each frame the eye cameras follow the SR tracker's predicted eyes (mm from the display's centre), relative to the display's default viewing position, clamped to 250 mm.
  - **Turbo Run (perspective):** the window shows a virtual screen at the convergence distance, as wide as the camera's view there. The eyes move with the head at half its movement (`HEAD_GAIN` 0.5, scaled from the display's 59.7 cm width), stay level and `far_frac` apart (not the real eye spacing, which would make the horizon's parallax ~10 % of the width), and each frustum stays pinned to the virtual screen, so the scene is seen as through a window.
  - **Tilt Breaker (orthographic):** no perspective to shift, so the pair turns about the playfield's centre: 1.2° per 100 mm of head movement sideways and up/down.
- **Checked:** `--stereo-debug` prints the tracked eyes once a second; on the Odyssey 3D they arrive in mm and follow the viewer. Without a tracked face the eyes report the default position, and the cameras stay where they were.
- **Status:** Accepted, pending the director's look on the display

### D-422 — Stereo: head tracking removed
- **Date:** 2026-11-25
- **Decision (director):** the head tracking seems to do nothing; remove it. Supersedes D-421.
- **Change:** the eye cameras are a fixed pair again (D-418's layout, with D-420's depths): Turbo Run's parallel pair converging 5 m ahead, Tilt Breaker's orthographic pair turned 0.45° about the playfield. `--stereo-debug` is gone. The weaver still tracks the eyes for its own weaving, and `LeiaSR.eyes()` stays in the extension, unused.
- **Status:** Accepted

### D-423 — Tilt Breaker: brick debris flies at the viewer; the blaster charge comes from the viewer
- **Date:** 2026-11-25
- **Decision (director):** the particles from broken bricks fly towards the viewer, and the blaster's power-charge particles come from the viewer's position towards the ball.
- **Camera:** the orthographic camera is 60 units back (was 20, `CAMERA_DIST`). An orthographic view looks the same from any distance, so the 2D picture is unchanged, but there is now room for things to fly out of the screen in stereo (the far plane moves back with it).
- **Debris (D-087):** fired towards the camera (its back direction, 20° off vertical) in a 10° cone at 30–45 units/s with drag and no gravity, for 1.0 s (was 0.8): 25–40 units out. The shards grow to 2.6× before fading (an orthographic view doesn't enlarge near things, so the growth sells the approach in 2D). In stereo they come about 10 px in front of the screen, about as far as the HUD.
- **Charge (D-053):** the particles start on a ring 30 units towards the viewer (`Fx.aim_charge_from`, set each time a charge starts, from the ship's current orientation) and are pulled down the line of sight into the charge point. In 2D they still close in on the nose; in stereo they fly in out of the screen.
- **Stereo auto mode:** dev runs (`--dev-offscreen`, scripts/dev_run.sh) no longer switch to the SR display by themselves, because one took the director's screen fullscreen during this check. They still can with `--stereo=sr`.
- **Checked:** side-by-side and 2D screenshots with `--tb-autofire`; parallax measured: debris in front, bricks and ship at the screen, planet behind.
- **Status:** Accepted, pending the director's look on the display

### D-424 — Tilt Breaker stereo: the charge starts near the ship; glows no longer cut off
- **Date:** 2026-11-25
- **Decision (director):** the charge particles should come from the viewer's side but not from that far: start them close to the ship. Supersedes D-423's 30 units.
- **Change:** `CHARGE_FROM` is 5 units towards the viewer.
- **Bug (director):** the charging blaster was cut off at the top in stereo.
- **Cause:** D-418's eye viewports were transparent, layered over separate star layers. Additive glows (the blaster's halo, plasma, Environment glow) add colour but no opacity, so over empty space they vanished when layered, leaving a hard-edged box where the halo met the ship.
- **Fix:** each eye viewport is opaque and draws the stars as its own background (Environment BG_CANVAS, a canvas layer -1 in that viewport). The three bands are shifted per eye for their depths (far −30, mid −25, near −21 px), drawn a margin wider than the view so no edge shows. Depths are unchanged: stars furthest, planet behind, playfield at the screen.
- **Checked:** side-by-side screenshot with `--tb-autofire`: the halo matches 2D.
- **Status:** Accepted

### D-425 — Tilt Breaker: debris goes straight at the viewer; the level-clear ship flies to the middle and out
- **Date:** 2026-11-25
- **Decision (director):** the brick particles should spread less over the level and just move towards the camera. On level clear, the ship should fly to the middle of the screen and towards the viewer, not up and off the screen.
- **Debris:** the cone is 3° (was 10°, D-423), so the shards stay over their brick and come straight out, growing.
- **Outro (D-068):** the ship goes from where it settled to a point 30 units along the line of sight in front of the middle of the view (`CAMERA_TARGET`), easing in as before, growing to 3.2× (was: 13 units up the screen and 7 towards the camera). In two-player each ship heads for the middle of its half. In stereo it comes out to about the HUD's depth.
- **Dev flag:** `--tb-outro-at=N` plays the level-clear outro N s into play (`--tb-win-at` doesn't reach it in a dev run).
- **Checked:** side-by-side screenshots through the outro; the ship's parallax grows towards the viewer.
- **Status:** Accepted

### D-426 — Turbo Run: hunting the drift tick; sound test and recording dev options
- **Date:** 2026-11-26
- **Report (director):** a ticking sound while drifting, which seems to come every time the car changes angle.
- **Measured (lead developer):** the game's own mix, recorded during a 60 s race in 16-BIT with drifts, has nothing tied to the car's angle steps. Around 168 steps the level in every band, from 0 Hz to 22 kHz, is the same as around random moments. No sound effect plays at a step, and frames at steps take the usual 6 ms (slowest frame of the run: 18 ms), so a stall at the step is ruled out too. Not yet checked: the sound on the director's own audio output, which a dev run doesn't use.
- **Dev options added:**
  - `--rc-sound-test`: no skid squeal and no music (the Music bus is muted for the run), so the director can hear whether the tick is still there with only the engine, wind, traffic and effects.
  - `--rc-rec-audio=<dir>` (`--rc-rec-secs=N`, default 40): records the master bus from the start of the race and writes `race.wav` and `race_log.txt` (each frame's drift, rpm, engine pitch, skid level, gear and speed; every sound effect; every change of the car's view), then quits.
  - `--rc-drift-bot`: steers into every bend fast enough to drift and holds the drift; the autopilot drives the rest.
- **Status:** In progress, waiting for the director's test

### D-427 — Turbo Run sound test: only the hero car's one-shots
- **Date:** 2026-11-26
- **Report (director):** the tick is still there with no skid squeal and no music (D-426). Next test: remove the engine sound and every sound not from the hero car.
- **Change:** `--rc-sound-test` now also silences the engine (both layers), wind, passing traffic, police siren, horns, rain, radar detector, and every race sound effect except the hero car's own: gear clunk, backfire, downshift chirp, bumps, crash, nitro, perfect shift/start (`TEST_SFX`). Menu sounds and the low-time clock tick stay.
- **Checked (recording, 45 s in 16-BIT with drifts):** the race is silent apart from the countdown, the nitro pick-up, one crash and the low-time ticks from 38 s; the 15 s of drifting in it are silent.
- **Status:** In progress, waiting for the director's test

### D-428 — Turbo Run sound test: groups can be brought back one at a time
- **Date:** 2026-11-26
- **Report (director):** with D-427's sound test the noise is gone. Something muted in D-427 makes it. (The skid squeal and the music were already off in D-426, when the noise was still there.)
- **Change:** `--rc-sound-keep=<groups>` (comma-separated) brings groups back into `--rc-sound-test`: `engine` (body and whine), `wind`, `traffic` (passing cars, horns, siren), `rain`, `radar`, `sfx` (every race sound effect), and also `skid` and `music`. The recording's frame log (`--rc-rec-audio`, D-426) now also holds throttle, auto-brake, the engine's two levels, the traffic ducking and the wind level. `--rc-drift-wiggle` (dev) makes the drift bot counter-steer in short taps.
- **Measured (lead developer):** with the drift bot, holding the drift or tapping, the engine's pitch and levels, the ducking and the wind move smoothly through every drift (no step over 0.5 dB or 0.5 pitch in 939 drift frames), and the auto-brake never switches. The bot doesn't reproduce the noise; the director's test decides.
- **Status:** In progress, waiting for the director's test

### D-429 — Turbo Run: no sound when drift points are banked
- **Date:** 2026-11-26
- **Found (director's test):** `--rc-sound-test --rc-sound-keep=sfx` (D-428) brings the noise back, and it had gone with every race sound effect muted (D-427). In that group only one sound plays during drifting: `rc_drift_bank` (D-121, D-375), the brass stab over a tyre swoosh played when a drift ends with points.
- **Why it repeated:** a drift ends 0.25 s after the player stops steering into the bend (`DRIFT_EXIT_HOLD`) and starts again 0.12 s after steering back in. Adjusting the car's angle through a bend breaks and restarts the drift, and each break banked its points with the sound. The drift bot held every drift through its bend, so the recordings (D-426) had it only once per bend. This also explains the earlier reports: D-376's "periodic clicking" and D-407 and D-409's noise "close to the upshift sound, repeated". D-376, D-407 and D-409 looked in the wrong place (the skid loop, then the rev limiter).
- **Decision (lead developer, from the director's first report: "just the skidding and the engine"):** the sound is removed. Banked points still show under the score and as the DMD's drift animation.
- **Kept:** the dev options from D-426 to D-428 (`--rc-sound-test`, `--rc-sound-keep`, `--rc-rec-audio`, `--rc-drift-bot`, `--rc-drift-wiggle`).
- **Status:** Accepted, pending the director's test

### D-430 — Turbo Run: one drift score through a whole bend
- **Date:** 2026-11-26
- **Decision (director):** the drift score should keep growing until the car stops turning, even through changes of angle.
- **Change:** a drift that breaks (0.25 s without steering into the bend, `DRIFT_EXIT_HOLD`) no longer banks its points at once. They wait for `DRIFT_RESUME` = 1.0 s (`Sim.drift_resume_t`). If the car drifts again within that time, the same drift goes on and its points keep growing; otherwise they are banked as one drift. A crash, a slow-down below the drift speed or the race ending banks them at once, as before. Points don't grow during the break. The DRIFT counter under the score stays on through the breaks and fades once the points are banked; the DMD's drift animation plays once per bank.
- **Tests:** a released drift keeps its points for a second and then banks once; three drifts with short breaks bank once, as one drift.
- **Status:** Accepted

### D-431 — Turbo Run: the director's new nitro tank sprite
- **Date:** 2026-11-26
- **Decision (director):** a new `sprites/racer/hd/nitro.png`: a pixel-art style blue tank with a valve and gauge.
- **Change:** the director's 2048 × 2048 file had the tank in the middle of empty canvas (and faint stray pixels across it), so in the game it would have shown at 70 % of its height and floated 0.4 m up. It is cropped to the tank, stray pixels below 16 alpha cleared, and Lanczos-scaled to 338 × 1024, like the other HD sprites. The untouched original is kept as `assets/source/racer/nitro_director.png`. It still stands 2.6 m tall in the world, a little wider than before because of the gauge.
- **Open (director's call):** the label reads "NOS" in a red box, the logo of a real brand (Nitrous Oxide Systems). The project uses original content only and may be sold.
- **Dev flag:** `--rc-nitro-show` keeps a tank 22 m ahead of the car, for screenshots.
- **Checked:** HD, 16-BIT and 8-BIT; windowed and single layouts.
- **Status:** Accepted

### D-432 — Turbo Run: the saloon is the easy car; the hot hatch stays in traffic
- **Date:** 2026-11-26
- **Decision (director):** the new `saloon.glb` replaces the easy car for the player; the old easy car (the hot hatch) stays a traffic car. The saloon gets colours, joins the traffic, and its exhaust is checked for the nitro flames.
- **Model:** run through `prepare_racer_car.py`: full 33k-tri mesh, 4.5 m long (1.93 m wide with mirrors, 1.34 m tall), nose +Z, 256 px albedo for 8-BIT/16-BIT; HD uses the original 4096 px texture (`saloon_saloon_albedo.jpg`, imported like the others: VRAM-compressed, mipmapped, 2048 px limit). Blender's JPEG wouldn't load in Godot, so it is re-encoded as a plain baseline JPEG.
- **Per-model settings** (from `measure_racer_car.gd`, orthographic renders and rays at the mesh):
  - **Exhaust:** one big pipe at x −0.41, 0.26 m up, tip at z −2.07: the nitro and backfire flames come out of it (checked with the new `--rc-boost`). The ring at the other corner is a tow hook, not a pipe.
  - **Plate:** 0.36 × 0.18 m at 0.41 m up, just behind its recess (surface at −2.186).
  - **Lamps:** two round tail lamps a side (red outer, amber inner): tail box |x| 0.33–0.76, y 0.68–0.95, red lenses only; head lamps |x| 0.5–0.76, y 0.54–0.77. Night tail glow on the outer lamps (0.64, 0.82); indicators on the inner amber lamp and the front side marker.
  - **Wheels:** axles at z +1.278 and −1.219, 0.33 m up, rim 0.235 m, the 5-spoke rim picture.
  - **DMD picture:** `dmd_car_saloon.png` (22×7) from a side render, as for the hot hatch (D-313).
- **Colours:** the easy car's hue is 0.0, the saloon's own blue (was 0.13 on the hot hatch). Its paint is a strong blue, so the paint choices (D-236/D-312) and the traffic's random hues recolour it like the other models.
- **Traffic:** a fifth of the cars are saloons (`id % 5 == 2`, from the red car's two fifths), pool of 6. The mix is now red car, saloon and hot hatch a fifth each, the hatchback two.
- **Dev flags:** `--rc-boost` keeps the nitro on; `--rc-traffic-show` puts one car of each traffic model just ahead, each in another paint.
- **Note for the director:** the body closely resembles a real car (the Nissan Skyline GT-R R34, especially the round twin tail lamps). D-140 kept the police car off real-car designs; whether this needs changing is the director's call.
- **Checked:** HD and 16-BIT screenshots with nitro on; the traffic row in five paints.
- **Status:** Accepted

### D-433 — Turbo Run: traffic grows in steps in 8-BIT and 16-BIT
- **Date:** 2026-11-26
- **Decision (director):** in 8-BIT and 16-BIT, traffic coming down the road should not scale smoothly as it comes closer, but in simulated steps, like the rotation (D-092, D-208).
- **How:** `_sprite_scale` scales each traffic vehicle (cars and trucks) about its own origin so its size on screen snaps to a ladder of sizes, as if picked from a set of pre-drawn sprites: it holds one size, then jumps to the next as it nears. Rungs are 0.14 apart in log size (~15 %) in 8-BIT and half that (~7 %) in 16-BIT, like the rotation's frame counts. Nearer than 8 m (passing beside the camera) it stays smooth, so close passes don't flicker. The car stays exactly on its spot on the road; only its size snaps. HD is unchanged.
- **Status:** Accepted, pending the director's look

### D-434 — Turbo Run: scenery, gates and pick-ups grow in steps too
- **Date:** 2026-11-26
- **Decision (director):** the stepped sizes of D-433 also for the other sprites: trees, checkpoints, nitro pick-ups and the rest.
- **How:** done in the shaders, since the roadside sprites are drawn in batches (MultiMesh): `sprite.gdshader` (every roadside sprite kind: trees, palms, signs, houses, crowds, the gantry, speed cameras, nitro tanks) and `banner.gdshader` (the start, checkpoint and finish gates) scale each sprite about its base by the same ladder as the traffic: `size_step` (0.14 in 8-BIT, 0.07 in 16-BIT, 0 in HD, from `_size_step()`), smooth nearer than 8 m. `Sprites.set_size_step` sets it on every sprite material (and new ones), with the graphics mode. Blob shadows under the sprites keep their smooth size.
- **Status:** Accepted, pending the director's look

### D-435 — Turbo Run: the second saloon replaces the first
- **Date:** 2026-11-26
- **Decision (director):** `saloon2.glb` replaces `saloon.glb` (D-432); it does not look like a real car (D-432's note).
- **Model:** prepared in place of the first (same file names, so the code is unchanged apart from its measurements): full 32k-tri mesh, 4.5 m (1.94 × 1.33 m). Its texture is in many small pieces and turned to mush at 256 px, so it gets a 1024 px albedo for 8-BIT/16-BIT, like the supercar (D-210). HD uses its original 4096 px texture. The first saloon's original is removed from `source/racer/`; `saloon2.glb` is kept there.
- **Measurements:** one big exhaust at x −0.41, 0.275 m up, tip at z −2.06 (the nitro flame comes out of it); plate 0.36 × 0.18 at 0.42 m, just behind its recess (surface −2.19); a full-width rear light bar, tail box |x| 0–0.76, y 0.70–0.87 (red lenses only), night glow at its outer ends (0.6, 0.79); round headlamps as before; indicators at the bar's ends and the front side markers; axles at z +1.294 and −1.195, 0.33 m up, rim 0.24 m. New DMD picture.
- **Checked:** HD and 16-BIT with nitro on; recoloured in the traffic row.
- **Status:** Accepted

### D-436 — Turbo Run: a news helicopter at the second checkpoint
- **Date:** 2026-11-26
- **Decision (director):** `heli.glb` (no blades) flies in at the second checkpoint, hovers ahead of the player's car for 4–5 s, then flies away, turning a bit sideways for effect. The blades are round transparent textures of blurry turning blades. A chopper sound plays while it is on screen.
- **Model:** `prepare_racer_car.py` at 11 m nose to tail (29k tris, 2.8 m wide, 3.85 m tall), nose +Z, 1024 px albedo for 8-BIT/16-BIT and the original 4096 px texture for HD. Drawn with the cars' shader (`_car_instance`), so it takes the toon look and HD switch.
- **Rotors:** `rotor_blur.png` (256 px, `gen_rotor_blur.py`): two dark blades whose motion blur trails behind them, a faint disc, a dark hub. The main rotor is a 10 m disc on the mast (model 0, 3.66, 1.86), spun 2.6 turns/s; the tail rotor a 1.7 m upright disc at (0.45, 2.38, −4.65), 4.5 turns/s.
- **Flight** (`games/racer/heli.gd`): 
  - **In (3 s):** from 150 m ahead, 30 m to the side (the side the car isn't on) and 34 m up, easing to a stop 28 m ahead of the car, 7 m up; it swings round from 70° to face the car, nose down then a flare, banking.
  - **Hover (4.5 s):** keeps 28 m ahead at the car's speed, over the road between the centre and the car's line, facing the car (filming it); it swings ±25° sideways, drifts ±2 m, bobs, and banks with the swing.
  - **Out (3.5 s):** turns away to 150°, noses down 16°, banks, and accelerates off ahead, 40 m to the side and 26 m up.
  - In 8-BIT/16-BIT it turns and grows in steps like the traffic (D-092, D-433). Not in two-player.
- **Sound:** a procedural loop (`_loop_wav("chopper")`): 13 blade thumps a second (a 55/110 Hz boom with a burst of air) over a thin turbine whine. It plays only while the helicopter is out, fading in as it arrives and out as it leaves.
- **Dev flag:** `--rc-heli` brings it in at once.
- **Checked:** HD and 16-BIT screenshots of the arrival and the hover.
- **Note for the director:** its livery reads "NEWS 4", "NEWS COPTER 4", "LIVE EYE". "News 4" is a common station name, used by real stations.
- **Status:** Accepted, pending the director's look and listen

### D-437 — Turbo Run: the helicopter at the first and the first city checkpoint, leaving over the camera; two more mesas
- **Date:** 2026-11-26
- **Decision (director):** the helicopter comes at the first checkpoint and the first city checkpoint instead of the second; when leaving it flies towards the player and camera. `mesa2.png` and `mesa3.png` add variety in the desert.
- **When:** `_heli_checkpoints()`: checkpoint 1, and the checkpoint at the end of the first city stage (`Track.STAGE_AREAS`, stage 6: checkpoint 6). Supersedes D-436's second checkpoint.
- **Exit (2.6 s, was 3.5):** it turns back to nearly face the car (±12°), noses down 18° and flies at the camera, gathering speed: 75 m back along the road, climbing 9 m, lining up just off the car's line, so it grows and passes over the top of the view, ending well behind. The chopper is loudest as it passes over, then fades.
- **Mesas:** `prepare_mesas.py` trims the paintings and scales them to 1024 px wide (`sprites/racer/hd/mesa_2.png`, `mesa_3.png`); originals kept in `source/racer/`. Sprite kinds `mesa_2` and `mesa_3`, 45 m tall like the first; each desert mesa is one of the three, picked from its position (a third each), with the same random size and sinking into the dunes.
- **Checked:** HD screenshots through the exit; 16-BIT desert screenshots with the new mesas.
- **Status:** Accepted

### D-438 — Turbo Run: "Abrupt Cutoff" on radio station 5
- **Date:** 2026-11-26
- **Decision (director):** replace station 5's Turbo Pixel (D-402) with `Abrupt Cutoff.m4a`.
- **Asset:** converted M4A → MP3 V0 (beside the original in the asset folder) → OGG Vorbis q5 (`assets/audio/music/racer/abrupt_cutoff.ogg`, 3:05). The first two M4As had broken timestamps (a direct MP3 came out 4:59, then 8:02); the director's third file converts cleanly and is the one used.
- **Start:** a softer intro (about −25 dB) runs to ~16 s, then the song is at full strength (−17 dB), so the station starts it 15.5 s in (`MUSIC_SKIP`), like the other build-ups. Its title on the radio: ABRUPT CUTOFF. `turbo_pixel.ogg` stays in the repo, unused.
- **Status:** Accepted

### D-439 — Unused music removed from the repo
- **Date:** 2026-11-26
- **Decision (director):** remove the music tracks the game no longer uses, and clean up the credits.
- **Removed** (no code referenced them): Tilt Breaker's `n_dimensions.ogg` (Matthew Pablo; unused since D-318) and its original `source/breakout/n-dimensions_retro.mp3`; the five Bogart VGM songs `bogart_chillwave_nightdrive`, `bogart_dreamstate`, `bogart_maximum_overdrive`, `bogart_nightlife`, `bogart_one_more_round` (unused since D-403); the director's `coastal_drive.ogg` (since D-373) and `turbo_pixel.ogg` (since D-438). Each with its `.import`.
- **Credits:** their rows are gone from `assets/CREDITS.md`, and the notes about kept-but-unused files are trimmed. No Matthew Pablo or Bogart VGM credit is needed any more. The GDD's music table now lists the music actually used.
- **Status:** Accepted

### D-440 — Turbo Run: the helicopter hovers closer
- **Date:** 2026-11-26
- **Decision (director):** make the helicopter hover closer to the camera.
- **Change:** it hovers 16 m ahead of the car (was 28, D-437) and 5.5 m up (was 7), so about 24 m from the camera. The fly-in ends there and the exit starts from there; the exit still ends well behind the camera.
- **Status:** Accepted

### D-441 — Turbo Run: a better helicopter sound
- **Date:** 2026-11-26
- **Report (director):** the helicopter sound is quite bad.
- **Cause:** D-436's loop was a sine thump with white, hashed noise and a loud whine: thin, buzzy and harsh.
- **New sound** (`Heli.chopper_sound()`, a seamless 2 s loop made once, 52 ms): blade slaps 11 a second (two blades at 5.5 turns/s), each a sharp crack of band-passed noise (250–1700 Hz, 2.5 ms attack, 45 ms decay) over a low thump that drops in pitch, each pass a little different; the rotor wash, low-passed noise that swells with every pass; the tail rotor's 55 Hz buzz of band-passed noise; a faint turbine whine. The mix is low-passed twice at 2.4 kHz (energy above 3.5 kHz ~17 dB below the body) and gently soft-clipped; the noise's run-on is blended into the loop's start.
- **In play:** louder near the camera (×22 m/distance, 0.35–1.5), with a gentle Doppler: the pitch rises as it closes in (up to +12 %) and drops as it goes away. Overall level −6 dB.
- **Status:** Accepted, pending the director's listen

### D-442 — Turbo Run: the night helicopter's searchlight and position lights
- **Date:** 2026-11-26
- **Decision (director):** the second helicopter (the city checkpoint, at night) has a searchlight and position lights.
- **Lights** (`Heli.night_lights`, model space from renders; nose +Z, left +X): red on the left stabiliser tip, green on the right (±1.39, 2.24, −3.0), white on the tail (0, 2.2, −5.45), a red beacon on the roof (0, 3.2, 1.1) that flashes for 0.12 s once a second. Small glowing HDR lamps, picked up by the environment's glow.
- **Searchlight:** a lamp under the nose, below the camera pod (0, 0.42, 3.9), with a `SpotLight3D` (9° half-angle, no shadow) that follows the player's car, lighting it and a pool on the road, and a visible beam: an additive cone that reaches just past the car, brightest down its middle.
- **When:** whenever the helicopter is out and it is dark: off by day, fading in from the night level 0.3 to 0.7, so the city one at night has them and the first one (stage 1, day) doesn't.
- **Checked:** HD and 16-BIT screenshots with `--rc-heli --rc-night`.
- **Status:** Accepted

### D-443 — Turbo Run: the police gives up sooner once you're out of range
- **Date:** 2026-11-26
- **Decision (director):** police chases last too long; once mostly out of range the police should slow down and give up.
- **Cause:** the escape count (D-200) only ran once the police had first caught up with the player (D-203). A car still catching up never gave up, however far behind, until it closed in or 25 s passed (`CATCH_UP_MAX`); after that the player needed 4 s in a row more than 120 m ahead.
- **Change** (`Sim`):
  - The count also runs while it is still catching up, after `ESCAPE_GRACE` 6 s from when it appears (it appears 140 m behind, already past the gap).
  - `ESCAPE_TIME` is 2.5 s (was 4). `ESCAPE_GAP` stays 120 m, most of the DMD chase indicator's 150 m.
  - While the count runs, its top speed eases down to 80 % (`ESCAPE_SLOW`), so it visibly drops back; then it gives up as before (lights off, falls behind, escape bonus).
  - Getting closer again still starts the count over.
- **Test:** a police car still catching up, with the player flat out ahead and out of range, gives up between 6 and 9.5 s.
- **Status:** Accepted, pending the director's playtest

### D-444 — Turbo Run: desert mesas floating in the air
- **Date:** 2026-11-26
- **Bug (director, two screenshots):** mesas floated above the desert, some over a strip of purple haze.
- **Cause 1:** mesas stand 70–130 m from the road. On the inside of a bend the drawn ground strip is cut short (at 0.75 / curvature, D-094) so it doesn't fold back over the road, and beyond that edge its skirt falls away into the haze (D-197). A mesa placed there stood on the ground model's height with no drawn ground under it.
- **Fix 1:** `Track._ground_reaches` checks the bend at the mesa and 40 m either side (half the widest mesa at its largest scale); a mesa that would overhang cut ground moves to the outside of the bend, or is left out if both sides are short. Probe: 8–20 desert mesas on three seeds, none over cut ground.
- **Cause 2:** D-437 trimmed the new mesa paintings at any alpha, keeping a faint halo (below half opacity, which the sprite shader cuts) of ~135 px under the rock, so their rock stood ~7 m above the sprite's base.
- **Fix 2:** `prepare_mesas.py` trims at the visible outline (alpha above half). The trimmed pictures are wider for their height, so `mesa_2` and `mesa_3` are 30.5 m tall (was 45), which keeps them the same size as before (57–60 m wide).
- **Checked:** HD desert screenshots: the mesas stand on the sand.
- **Status:** Accepted

### D-445 — Turbo Run: mesas stand in the sand on slopes; white halos cleaned from the sprites
- **Date:** 2026-11-26
- **Bug (director, screenshot):** a mesa still floated: a gap under its road-side edge. The director also asked for the sprites to be checked for white halos.
- **Cause:** a mesa is a flat picture ~60 m wide, standing on the ground at its centre; the desert ground rises away from the road (and rolls with the dunes), so the road-side half hung over lower ground.
- **Fix:** each mesa is sunk by the drop from its centre to its road-side edge (and along the road, half its width either side), plus the dunes' 1.6 m, on top of D-216's 2 m. Its painted apron slopes into the sand.
- **Halos:** a measure of pale pixels on each sprite's outer 2 px that are much paler than the art 2–8 px further in (sprites already cleaned in D-392/D-396 score ~0 %), checked against close-ups on a dark background. Real halos (dotted white outlines left by the white backgrounds) on the original `mesa`, `bush_1`, `bush_2`, `cactus_1`, `cactus_2`, `palm_1`, `palm_2`, `crowd_1`–`3` and `lifeguard`: cleaned with `defringe_sprites.py` (D-392), which recolours only pale, colourless rim pixels from the art next to them; the shapes and white paint (the lifeguard hut, the crowd's clothes) are unchanged. The director's `mesa_2`/`mesa_3` are clean. High scores on the houses, chalets, town house, gantry, signs, snow rock, snow spruce and desert bush are their own white or grey paint, snow, or pale twigs, so they are left as they are.
- **Checked:** HD desert screenshots; before/after close-ups.
- **Status:** Accepted

### D-446 — Turbo Run 8-BIT: jumpier car animations
- **Date:** 2026-11-26
- **Decision (director):** make the car animations even more jumpy in 8-BIT; the rotation is already fine.
- **Change:** the cars' own animations get their own step multiplier, `_car_mult`: 0.55 in 8-BIT (was 1.0, shared with the rotation), 2.0 in 16-BIT (unchanged), 0 in HD. In 8-BIT:
  - spins, roll-overs, the turn back after a roll, the time-over slide and the landing bounces run at ~5.5 frames a second (was 10);
  - the wheels turn in coarser steps;
  - approaching cars, the police and the helicopter grow in ~29 % steps (was ~15 %, D-433).
- **Unchanged:** the 32-view rotation (`_anim_mult`), the scenery's and gates' size steps (D-434), the gates' wave, the pick-ups' bob, and everything in 16-BIT and HD.
- **Status:** Accepted, pending the director's look

### D-447 — Turbo Run 8-BIT: nearly 16-BIT's resolution
- **Date:** 2026-11-26
- **Decision (director):** keep 8-BIT's palette and jumpiness (D-446), but bring its resolution closer to 16-BIT's for definition.
- **Change:** 8-BIT renders the world, and its HUD layer, at 420 px on the short side (`NES_SHORT`; was 270, D-207; 16-BIT is 480). The scanline count follows. Its palette snap and dither, its rotation steps and D-446's jumpier car animations are unchanged, so it still reads differently from 16-BIT, a little chunkier.
- **Checked:** 8-BIT and 16-BIT screenshots side by side.
- **Status:** Accepted

### D-448 — Turbo Run: stepped sizes hold still between steps
- **Date:** 2026-11-26
- **Bug (director):** with the stepped sizes (D-433, D-434, D-446), an object jumped bigger, then shrank a little smoothly, then jumped again, and so on.
- **Cause:** the step correction held the size steady against the object's depth only. The chase camera's view widens with speed (and more with nitro, D-098), which shrinks everything on screen smoothly; normally the approach hides it, but with the approach turned into steps the widening showed on its own between them.
- **Fix:** the size on screen is taken as 1 / (depth × tan(half the view angle)): `_sprite_scale` uses the camera's angle, and the sprite and banner shaders use the projection's scale (`PROJECTION_MATRIX[0][0]`). Between steps each object now holds its size on screen; it changes only at a step.
- **Status:** Accepted, pending the director's look

### D-449 — Turbo Run: steps with this frame's camera; lamps, rocks and the police step too
- **Date:** 2026-11-26
- **Report (director):** after D-448 the shrinking between steps still happened a little; street lamps didn't grow in steps.
- **Cause:** traffic and the helicopter took their step from the camera before it moved for the frame: the last frame's camera, about a metre behind at speed, so their size still drifted between steps. Lamps and rocks are 3D props with the standard toon material, which the sprite shaders' steps (D-434) never reached; the police cars were never stepped.
- **Fix:** one pass after the camera update (`_apply_steps`): traffic, the police and the helicopter on the cars' ladder (D-446); lamps, their night glows and rocks (`Scenery` kinds, MultiMesh instances re-set from their placed transforms) on the scenery's ladder (D-434), skipped while hidden. `_step_scale(pos, step)` is the shared rule (D-448: depth and zoom).
- **Checked:** 8-BIT city at night: the lamp glows stay on the lamp heads.
- **Status:** Accepted, pending the director's look

### D-450 — Turbo Run 8-BIT: 350 px, 30 frames a second
- **Date:** 2026-11-26
- **Decision (director):** 8-BIT at 350 pixels; the game runs at 30 fps in 8-BIT.
- **Resolution:** 350 px on the short side, world and HUD layer (`NES_SHORT`; D-447 had 420; 16-BIT is 480).
- **Frame rate:** choosing 8-BIT (`_apply_gfx`) sets `Engine.max_fps` to 30 (`NES_FPS`); 16-BIT and HD set it back to uncapped (vsync paces them). Leaving Turbo Run clears the cap, so the shell and Tilt Breaker are unaffected. The simulation is time-based, so speeds and timings are unchanged; only the picture updates half as often.
- **Checked:** `--print-fps`: 8-BIT holds 30, 16-BIT uncapped (500+ with vsync off); 8-BIT screenshot.
- **Status:** Accepted

### D-451 — Turbo Run: `--rc-no-dim` keeps the race undimmed behind menus
- **Date:** 2026-11-26
- **Decision (director):** a flag to remove the dark layer (D-368) over the gameplay in Turbo Run's menus.
- **How:** with `--rc-no-dim` on the command line, the dim layer stays clear in every menu phase (players, graphics, stage, radio, finale). Without it, nothing changes.
- **Status:** Accepted
### D-452 — Turbo Run: traffic never drives through traffic
- **Date:** 2026-11-26
- **Decision (director):** traffic cars must not pass through each other; they drive behind, or stop.
- **How:** after each traffic car moves, it looks up to 90 m ahead in its own direction of travel for the nearest car in line with it (sideways overlap plus 0.3 m). It brakes (up to 16 m/s²) to that car's speed, 6 m behind it, allowing a little more speed the more room there is. If that car is stopped or coming towards it, it stops. It is never let closer than 1 m (a hard hold, for spawns and shoves). No overtaking: a car caught behind a truck follows it.
- **Covers:** same-lane catch-ups, cars pulled over for the police, and oncoming cars dodging a crashed player into a lane that's in use.
- **Test:** a fast car behind a truck settles at the truck's speed without overlapping; an oncoming car stops short of a stopped one.
- **Status:** Accepted, pending the director's look
### D-453 — Turbo Run: faster traffic changes lanes to pass slower traffic
- **Date:** 2026-11-26
- **Decision (director):** faster traffic cars switch lanes to get past slower ones (extends D-452, which only made them follow).
- **When:** a car (not a truck) held up within 45 m by one going at least 3 m/s under its own cruising speed moves to the other lane of its direction (2 ↔ 3 our way, 0 ↔ 1 oncoming).
- **Only if clear:** nothing in the new lane from 15 m behind (plus 2.5 s of anything closing on it) to 20 m ahead, nothing coming the other way in it within 250 m, and no player there or about to arrive on the same terms. Not while waiting, yielding to the police or dodging.
- **The move:** the lane switches at once and an offset eases the car across at 2.5 m/s (a lane in 1.5 s), its nose turned into the move; 5 s before it changes again. It stays in the new lane (no moving back). D-452's following still applies throughout, so it brakes for anything in its path, including both lanes while it's between them. With no way past, it follows as before.
- **Tests:** passing a truck with the other lane clear; following and stopping when both lanes are blocked; no two cars ever overlap in either case.
- **Status:** Accepted, pending the director's look
### D-454 — Turbo Run: cars run their low beams in the rain
- **Date:** 2026-11-26
- **Decision (director):** in rain, the cars' lights come on (the lamp textures light up) but throw no beams on the road.
- **How:** the car shader's `lamps` level for the player, the rival, the police and traffic is the larger of the usual level (night, tunnels) and the rain's: 0.8 at full rain (`RAIN_LAMPS`), rising with the smoothed rain weight. Head lamps glow and tail lamps get their dim running glow. The beams, light pools and street-lamp level still follow night and tunnels only (`_lamps`), so nothing new is lit on the road. Snow and fog are unchanged.
- **Checked:** HD rain screenshot: the player's and traffic's tail lamps glow, no beams.
- **Status:** Accepted, pending the director's look
### D-455 — Turbo Run: the car you crash into reacts too
- **Date:** 2026-11-26
- **Decision (director):** crashing into another vehicle should affect that vehicle as well.
- **Crash at speed:** a rear-ended car is shoved on by 45% of the closing speed; an oncoming car is stopped dead and knocked back a little. Either way it spins part way round (about 0.5–1.4 rad, more the further off-centre the hit), slides 1.8 m away from the player, and skids to a stop (28 m/s²) with its hazards on. It stays there for 3.5 s from the hit (and doesn't wait for, dodge or pass anything meanwhile), then drives off, easing back into its lane and straightening up.
- **Low-speed knock (D-223's soft bump):** the same at 40%.
- **Bumps:** a rear bump also kicks its tail aside (sway), as side-swipes already did (D-239).
- **Trucks:** too heavy to spin. Rear-ended, they're shoved on as before (D-317); hit head-on, they stop with hazards on.
- **Facing:** traffic now faces by its cruising direction (`v0`), so an oncoming car knocked backwards doesn't flip round.
- **Others:** traffic behind a knocked car follows or passes it (D-452, D-453).
- **Test:** a rear-ended car is shoved, spun, slid aside and stopped with hazards on, then drives off.
- **Status:** Accepted, pending the director's look
### D-456 — Turbo Run: crashed-into cars stay put; no weather on the beach or in the desert
- **Date:** 2026-11-26
- **Decision (director):** cars the player crashes into don't drive on again; no fog or rain on the beach or desert stages.
- **Wrecks (supersedes D-455's "drives off"):** a car crashed into (or knocked at low speed) stops spun round and slid aside with its hazards on, and stays there until it's left behind; traffic follows or passes it (D-452, D-453). A truck hit head-on stays too; a rear-ended truck is still shoved on (D-317).
- **Weather (amends D-219):** the beach and the desert have no weather kinds (the desert's haze goes too). A spell whose middle falls there is clear, and a spell from a neighbouring area fades out as the road enters them. The random draws are unchanged, so later spells keep their kinds.
- **Tests:** the crashed-into car stays stopped; sampled every 50 m over ten stages, the beach and desert never have weather.
- **Status:** Accepted
### D-457 — Turbo Run: traffic is held inside tunnel walls and the town barrier
- **Date:** 2026-11-26
- **Bug (director):** a car crashed into inside a tunnel slid through the wall.
- **Cause:** D-455's slide (1.8 m) and side-swipe shoves moved traffic sideways with no wall check; only the player and the police were held by walls.
- **Fix:** after a traffic car moves, it's held inside the tunnel walls (`TUNNEL_HALF`), or in town inside the sidewalk barrier (`side_wall`), less half its width and 0.1 m. What went past the wall is taken off its shove, so a knocked car stays against the wall.
- **Test:** a car knocked towards a tunnel wall never goes past it.
- **Status:** Accepted
### D-458 — Turbo Run: a spun car's corners stay inside the walls
- **Date:** 2026-11-26
- **Bug (director):** cars crashed into still clipped into the tunnel wall a bit (after D-457).
- **Cause:** D-457 held the car's centre half its width from the wall, but a car spun by a crash (D-455) or swaying reaches further sideways: its front or rear corner.
- **Fix:** the sideways reach counts the turn: half the width times cos(yaw) plus half the length times sin(yaw) (yaw = crash spin plus sway, up to 90°), plus 0.15 m. A car that turns more while against the wall is eased away from it.
- **Test:** D-457's tunnel test now checks the turned car's full reach, not just its centre.
- **Status:** Accepted
### D-459 — Tilt Breaker: bricks shatter into textured pieces; the ship reaches the outer columns
- **Date:** 2026-11-26
- **Decision (director):** broken bricks explode into pieces carrying the brick's texture, not flat-coloured shards; the ship may move into the side walls far enough for its centre blasters to hit every column.
- **Shatter:** a broken brick (the `brick` event) bursts into 5 × 2 blocks cut from it (`Fx.BrickShatter`). Each block uses the brick's own material, with its crop shifted to its part of the brick's circuit art, and the brick's mode (armoured, metal, charged) and pulse phase. The motion is D-423/D-425's: almost straight at the viewer (4° cone, parting 2.5 units/s from the middle), 30–45 units/s slowing, tumbling, growing to 2.6× and then shrinking away over `DEBRIS_LIFE`. The fireball stays. Other explosions (armour hits, enemies, the boss) keep their coloured shards.
- **Ship reach:** the ship's limit is now the farther of the old one (its catch width inside the walls) and the outermost column's centre (half a column width from the wall). The ship slides partly into the walls; the ball still bounces off the walls as before.
- **Dev flag:** `--tb-fire-at=<s>` fires a column-clearing bolt at that time, to watch bricks break.
- **Checked:** screenshot of a column shattering; test: the ship reaches the outer column centres at both walls.
- **Status:** Accepted, pending the director's look
### D-460 — Turbo Run: PURSUIT mode
- **Date:** 2026-11-26
- **Decision (director):** a new 1-player mode, chosen from the 1P / 2P menu: drive the police car after a speeding car; the difficulty is which of the three cars you chase. No checkpoints, a clock; drive fast, pick up nitro and dodge traffic to close in. In close range: lights, chase music, bump it until it breaks (damage meter); it's rubber-banded, always on screen unless the player crashes; nitro doesn't carry the police car far past it. Stop it before time runs out. The stages loop (after snow, forest, then the beach of stage 1).
- **Director's answers:** after a bust, the next speeder comes with more time (the run lasts until time is up); 90 s at the start, +60 s per bust; menus are graphics, target, radio (no start stage).
- **Menu:** the players menu now always shows (PRESS START goes there even when 2 players isn't possible): 1 PLAYER, 2 PLAYERS (only where possible, D-284), PURSUIT. The flippers move through it, wrapping.
- **Target select:** the car select as CHOOSE YOUR TARGET; the card's clock row becomes RAMS (how many average rams stop it). The paint chosen there is the speeders'.
- **Sim (`Sim.pursuit`, `setup_pursuit`):**
  - The police car: top 86 m/s, grip 1.1. No speed cameras, no police chasing; stage crossings just count (`stage` event).
  - The speeder (`Sim.speeder`): 600 m ahead at the start, cruising at 0.8 × its car's top. Within 160 m (`ENGAGE_RANGE`) the chase is on (`engaged`); past 450 m off again.
  - Rubber band while engaged: it holds a gap that drifts between the target's min and max (easy 3–22 m, normal 6–28, hard 9–34; 7 s period), at the player's speed ± a correction (up to +10/+14/+18 m/s faster, 12 slower), capped at 1.2 × its top. While the player is crashed, and 4 s after, it flees at 1.08 × top.
  - Nitro: more than 10 m past it, the police car is eased down to its speed.
  - Traffic: it picks the lane with the most room ahead (oncoming cars by how soon they'd meet), one lane at a time, sticking to its own unless another is clearly better; brakes behind what's in its way; hitting a car knocks it (D-455) and slows itself. Engaged, it sometimes swerves away from a police car right behind it (more often the harder the target). Held inside tunnel and town walls.
  - Ramming: contact pushes it on (from behind) or apart (side), never through. Each ram adds the target's damage (easy 0.34, normal 0.25, hard 0.17) plus 0.006 per m/s of closing speed, 0.6 s apart. At 1.0: wrecked, `busts` + 1, +60 s, 50,000 points (+10,000 per earlier bust); it skids to the roadside and stays until left behind; the next speeder appears 900 m ahead 2.5 s later.
  - Traffic yields to the player's lights while engaged (D-163's pull-over).
- **Track:** `Track.loop`: stage areas cycle `LOOP_AREAS` (the ten stages plus a forest); no finish town; speed cameras aren't placed (same random draws, so the road is otherwise unchanged).
- **View:**
  - The player's car is the police model with its light bar (`_add_light_bar`, shared with the police cars): flashing and siren while engaged. Its own flare sprites stay hidden and its siren light is softer and shorter (they'd sit right under the camera).
  - The speeder and the wreck: the target's model in the chosen paint, with a smoke plume from half damage (riding with the car), thick once wrecked.
  - HUD: SUSPECT and the gap (feet under 1,000 ft, else miles; --- between speeders) and, while engaged, the damage meter (top left). Finale: SUSPECTS BUSTED: n.
  - DMD: the police car (lights while engaged) and the speeder side on at the real gap (up to 250 m), the damage bar, the gap, the clock and the speed.
  - Music: the chase theme (D-363) while engaged.
  - Time of day loops: stages 1–10 as a race, the 11th (forest) runs the morning on to stage 1's afternoon.
  - The helicopter (D-436) comes at the same stages, round the loop.
- **Dev flags:** `--rc-pursuit` (with `--rc-skip-intro`), `--rc-target=N`, `--rc-speeder-near` (60 m ahead), `--rc-speeder-dmg=0..1`.
- **Not done:** pursuit scores go in the same high-score table as races.
- **Checked:** tests (the loop; the start; the rubber band keeps it within 60 m once caught up; nitro doesn't carry the police car past; rams wreck it, +time, the next one up the road). Screenshots: the players menu, the target select, the chase by day and night (HD and 16-BIT), a damaged speeder smoking, the portrait layout.
- **Status:** Accepted, pending the director's play-test
### D-461 — Turbo Run pursuit: the clock right over the suspect distance
- **Date:** 2026-11-26
- **Decision (director):** the timer on top of the suspect distance, closer together (too much empty space).
- **How:** the pursuit block (SUSPECT, the distance, the damage meter) now sits in the clock's own column, right under the number (D-460 had it in the left column, under the clock in landscape but after it). Landscape: TIME, then SUSPECT, left-aligned. Portrait: centred under the clock, and in a pursuit the clock block moves into the top row between the empty left column and STAGE/SCORE, so stage and score stay at the top instead of being pushed down. Races keep D-389's portrait layout.
- **Checked:** screenshots in both layouts.
- **Status:** Accepted
### D-462 — Turbo Run pursuit: the player's lights blink; an arrow marks the target
- **Date:** 2026-11-26
- **Decision (director):** in the chase the player's police lights are on and visibly blinking; a red arrow shows over the target car for a few seconds when the player reaches it.
- **Lights:** the player's own light bar (D-460 had hidden its flares) now lights its red and blue halves in turn: a lit block over each painted lamp, and a small glow (half the police cars' flare size) drawn over the roof (no depth test, so the roof never cuts it). The siren lights stay soft (D-460).
- **Arrow:** when the chase comes on (`pursuit_on`), the 2-player tag's red triangle (D-290, now `_tag_triangle`, shared), 1.4× its size and without the label, bobs over the speeder for `TARGET_TAG_TIME` (3 s).
- **Checked:** screenshots: the arrow over the speeder as the chase starts, the roof light blinking.
- **Status:** Accepted

### D-463 — Turbo Run pursuit: you gain on the speeder flat out, faster with nitro
- **Date:** 2026-11-26
- **Bug (director):** chasing the normal car, it was impossible to gain on it; it stayed at about the same distance. Flat out should gain slowly, nitro faster.
- **Cause:** D-460's rubber band held the speeder at a wanted gap from the player whatever the player did.
- **Fix (supersedes D-460's rubber band):** in the chase the speeder drives at a set speed under the police car's top: 10 / 7 / 5 m/s under (easy / normal / hard; `TARGETS.gain`). Flat out the police car gains slowly; nitro (+20 m/s) roughly doubles that. It only waits for the player: more than `STAY_GAP` (90 m) ahead, it slows to 0.4 m/s per m past that under the player's speed (never under half its chase speed), so it stays in sight. Bends slow it like the player: no faster than a car with its grip takes them before the auto-brake (it was taking tight bends flat out). A ram from behind now leaves the police car at 0.95 of the speeder's speed (was 0.88), so a hit doesn't lose the chase. Crashing still lets it get away (it flees, D-460), and nitro still can't carry the police car far past it.
- **Test:** on a straight, flat out from 85 m behind: about 25 m gained in 4 s; with nitro, about 52 m.
- **Status:** Accepted, pending the director's play-test
### D-464 — Turbo Run pursuit: a longer approach, three times the rams, a smooth bouncing arrow, gradual smoke
- **Date:** 2026-11-26
- **Decision (director):** the arrow was too big and pixelated: make a nice one, or a PNG to replace, that bounces on the car a few times and disappears. Reaching the speeder was too quick. It took too few hits: at least 3x. A black blob appeared on the speeder after a few hits: just smoke, coming out progressively with damage.
- **Arrow:** `assets/textures/racer/target_arrow.png` (128 px; `scripts/tools/gen_target_arrow.py`): a smooth red arrow with a dark outline and highlight, drawn with filtering, constant size on screen. Replace the PNG to restyle it (tip at the bottom centre). It shows the first time the police car gets within 45 m of each speeder (D-462 showed it as the chase came on, ~150 m out): it drops onto the roof and bounces three times, each lower (0.6 s each), then fades over 0.4 s (2.2 s in all).
- **Approach:** the speeder starts 1,000 m ahead (was 600), the next ones 1,200 m (was 900), and cruises at 0.85 of its top (was 0.8). Without nitro the normal car takes about a minute to reach.
- **Rams:** a third of D-460's damage per ram (easy 0.113, normal 0.083, hard 0.057, + 0.002 per m/s of closing speed): about 9 / 12 / 18 rams. The target card shows the count, pips at a quarter of it.
- **Smoke (replaces D-460's plume):** puffs thrown forward at 0.86–0.9 of the car's speed, so they trail a short way behind it instead of sitting on it (the black blob was the plume bunched on the bonnet). From 15 % damage, light grey and thin, darker and thicker as it builds; a wreck pours it out.
- **Note:** the 90 s clock (+60 per bust) is unchanged; with the longer approach and more rams it may need raising after play-testing.
- **Checked:** tests; screenshots of the arrow over the speeder and of the smoke trail.
- **Status:** Accepted, pending the director's play-test
### D-465 — Turbo Run pursuit: an easier approach; reaching the speeder extends the clock
- **Date:** 2026-11-26
- **Decision (director):** after D-464 the escaping car was too hard to reach; also give a time extension (a checkpoint) when reaching pursuit distance.
- **Approach (between D-460 and D-464):** the speeder starts 800 m ahead (D-464 1,000), the next ones 1,000 m (1,200), cruising at 0.78 of its top (0.85). The normal car closes at about 22 m/s flat out: under 40 s without nitro.
- **Extension:** the first time the chase comes on for each speeder (within 160 m), +30 s (`REACH_TIME`), shown like a checkpoint (the checkpoint sound, the background flash and the DMD's TIME +30). Losing it and catching up again gives nothing more.
- **Test:** reaching the speeder extends the clock.
- **Status:** Accepted, pending the director's play-test
### D-466 — Turbo Run pursuit: the arrest, no START banner, the police radio on the DMD
- **Date:** 2026-11-26
- **Decision (director):** after busting a car, stop in front of it (like the police in a race) and issue a fine, then turn back into the road and restart the clock. Remove the START banner. On the DMD, a police radio with a scrolling call ("Calling all units. A <colour> sports car reported going 150 mph. Engage the suspect and stop it."), and one for each next car after a bust.
- **Arrest (`Sim.arrest`):** once wrecked, the speeder stops in its lane (D-460 slid it to the roadside). The police car drives itself: round it on the side with more road, then across the lane `ARREST_AHEAD` (7 m) in front, turning across it in stepped frames (`arrest_swing`, like D-161). Parked `ARREST_HOLD` (1.5 s): the fine, the bust's points (FINED +points, the DMD's fine animation). `ARREST_FINE_HOLD` (1.2 s) later it turns back into the road (1 s) and the player drives on, in L. The clock stops through it; traffic can't hit it meanwhile. The next speeder is called `NEXT_WAIT` after it ends. The +60 s still comes at the bust.
- **START:** no start banner in a pursuit.
- **Police radio:** at GO and when each next speeder is called in, the DMD shows a handset (blinking light, a level bar on its display) beside DISPATCH, with the call scrolling right to left: "CALLING ALL UNITS... A <COLOUR> <SALOON|SPORTS CAR|SUPERCAR> CLOCKED AT <its top, to the nearest 10> MPH. ENGAGE THE SUSPECT AND STOP IT!" The colour's name comes from the painted DMD picture (the average hue of its saturated dots; black, grey or white if it has none). Replaces STOP THAT CAR! and NEW SUSPECT.
- **Dev flag:** `--rc-bust-at=<s>` wrecks the speeder at that time.
- **Test:** the bust: parked across in front of it at the fine, the clock held, then on; the next speeder up the road.
- **Checked:** screenshots of the DMD radio and of the arrest.
- **Status:** Accepted, pending the director's play-test
### D-467 — Turbo Run pursuit: the director's radio call with the DMD dispatch
- **Date:** 2026-11-26
- **Decision (director):** play calling_all_units.mp3 (and static.mp3, radio static) when the DMD radio shows.
- **How:** `assets/audio/sfx/racer/calling_all_units.ogg` (1.3 s, from the director's MP3, OGG q5) plays as `rc_dispatch` each time the dispatch starts (at GO and for each next speeder).
- **Pending:** static.mp3 wasn't in the asset folder; it will play under the call once added.
- **Status:** Accepted
### D-468 — Turbo Run pursuit: radio priority and the engage report; varied, tougher speeders; the police car at HARD speed
- **Date:** 2026-11-26
- **Decision (director):** the first radio message as soon as the car starts moving; another when engaging (the police car reporting to central); radio messages take priority on the DMD (no drift, nitro or other animations over them until they're gone); the cars after the first a random model and colour, their specs rising for difficulty; the police car as fast as the HARD 1P car.
- **Radio:** the first call starts at GO (D-466). Engaging now plays a report (`RC_REPORT`: "UNIT 7 TO CENTRAL... SUSPECT IN SIGHT. IN PURSUIT NOW!") with the radio sound; the +30 s (D-465) shows as a centre message instead of the DMD's checkpoint animation. While a radio message runs, every DMD animation and flash is cut and held off (`_dmd_anim` returns; each frame `stop_anim` and the new `Dmd.clear_flash`).
- **Speeders:** the first is the chosen target in the chosen paint. Each next one is a random model (saloon, sports car, supercar) in a random paint, with specs from the chosen difficulty plus its level (speeders already busted): +2 m/s top speed per level (up to +10), grip +4 % (up to +20 %), 0.7 m/s less under the police car in the chase (`gain`, down to 2), 8 % less damage per ram (compounding), swerving more often and faster. The radio call names its model, colour and top speed. The view keeps a car per model for the speeder and the wreck.
- **Police car:** top 88 m/s (the HARD car's; was 86).
- **Tests:** the gain test now over 2 s (the faster police car closes the old 4 s window), canisters cleared in its lead-in; each next speeder is faster, tougher and in a random paint.
- **Checked:** screenshots: the next speeder (a random car and paint) and its radio call.
- **Status:** Accepted, pending the director's play-test
### D-469 — Turbo Run: police light bars glow as ovals
- **Date:** 2026-11-26
- **Decision (director):** the police lights shouldn't be circles; ovals stretching a little outside the top, like a real light bar (reference photo).
- **How:** every police light bar (the race police and the player's in a pursuit) flashes a wide oval glow per half (1.25 x 0.42 m; the player's 0.75 of that) with two white-hot cores, drawn in code (`_bar_glow_texture`), centred further out on the bar (0.42 m) and on it (y 1.42) so the glow reaches a little past the bar's ends. Replaces D-147's round puff. The player's lit lamp blocks (D-462) sit on the bar (y 1.37; they floated above it).
- **Checked:** night screenshots, cropped on the bar, lit.
- **Status:** Accepted
### D-470 — Turbo Run: knocked traffic slides to its own road edge
- **Date:** 2026-11-26
- **Bug (director):** after a crash, the traffic car slid towards the centre of the road.
- **Cause:** D-455 slid it directly away from the car that hit it (or a random way on a square hit), so a hit from its outer side, or a coin toss, sent it inwards.
- **Fix:** a knocked car always slides out towards the edge of its own side of the road (the sign of its x), and its spin follows; the tunnel and town walls still hold it (D-457, D-458). Only a car right on the centre line goes by the hit.
- **Test:** the rear-ended car in lane 2 ends up further out.
- **Status:** Accepted
### D-471 — Turbo Run pursuit: AN ORANGE in the radio call
- **Date:** 2026-11-26
- **Bug (director):** the radio said "A ORANGE".
- **Fix:** the article is its own string: `RC_ARTICLE_AN` ("AN %s") before a colour starting with a vowel, `RC_ARTICLE_A` otherwise; `RC_DISPATCH` takes the result.
- **Status:** Accepted
### D-472 — Turbo Run pursuit: the arrow on sight, ENGAGING!, the arrest camera
- **Date:** 2026-11-26
- **Decision (director):** the red arrow over the target as soon as it appears in the distance; no bonus-time notice when engaging, just ENGAGING!; when busting, the stopped car ended up off the bottom of the screen.
- **Arrow:** shown (bounce and fade, D-464) the first time each speeder comes within the view distance (`VIEW_AHEAD`, 900 m) during the race, not at 45 m.
- **Engaging:** the centre message is ENGAGING! (police font); the +30 s (D-465) is still added but no longer announced (no time notice, checkpoint sound or flash). The radio report (D-468) still plays.
- **Arrest camera:** the police car parks in front of the busted car, so the busted car was behind it, under the chase camera. While arresting, the camera eases 14 m further back and 5 m higher (and back after), so both cars stay on screen.
- **Checked:** tests; a screenshot of the arrest view.
- **Status:** Accepted, pending the director's play-test
### D-473 — Turbo Run pursuit: a believable arrest; a gentler second speeder
- **Date:** 2026-11-26
- **Bug (director):** stopping and starting again, the police car turned 90 degrees while sliding forward as if on ice; and the jump in difficulty from the first speeder to the second was huge.
- **Arrest motion (replaces D-466's swing):** the car's heading follows its motion: the angle of its sideways speed against its forward speed (`arrest_swing`, smooth, no stepped frames), held while it stands. It overtakes on a fixed side (`arrest.pass`) and pulls in straight in front while both cars brake hard together; as it comes down through its last 10 m/s it steers 2.4 m across the busted car's lane, so it stops angled across it (about 70 degrees). It only moves across while rolling. Leaving, it pulls away along its nose into the next lane that way, straightening as it gains speed, and hands back once it's in the lane at 8 m/s.
- **Second speeder:** called in 650 m ahead (was 1,000; the player starts from a stop after the arrest), and the per-level steps halved: +1 m/s top (up to +8), +2 % grip (up to 15 %), 0.35 m/s less to gain (down to 2.5), 4 % less damage per ram, smaller swerve and lateral increases. (The random model is only the look; the specs come from the chosen difficulty.)
- **Test:** the arrest ends parked in front of it, turned across, the clock held.
- **Status:** Accepted, pending the director's play-test
### D-474 — Turbo Run: light bar from behind, no dark circles, police tail lamps in rain, a metal crash sound
- **Date:** 2026-11-26
- **Decision (director):** the police lights render in front of the bar and are mostly hidden by the car (show them front and back); a black circle still appears on the target when hit; the police cars' rear lights look wrong in the rain (not the shape of the red lamps); the collision sound is a bouncy bump, not metal clashing.
- **Light bar:** each flashing glow (D-469) has a twin 0.5 m further back on the bar, so seen from behind the roof doesn't hide it.
- **Circles:** the speeder's smoke and the collision dust used the pixel-art puff, a hard-edged disc that read as a dark circle; both now use a soft, feathered puff (`_smoke_texture`, filtered).
- **Police tail lamps:** the police model had no lamp area (`LAMP_BOXES`), so the car shader's default box lit its bodywork whenever lamps were on (rain, D-454, and night). It now has its own: a wide rear box, red lenses only, so the lamps' own shape lights.
- **Sound:** `rc_bump` (every car-to-car and soft knock) is now metal on metal: a hard noise crunch, a short dull knock and three inharmonic panel rings dying quickly (was a sine thud with a soft clank).
- **Checked:** screenshots: rain pursuit (the police car's rear lamps), a night race chase (the light bar, the dust). The sound isn't checked by ear.
- **Status:** Accepted, pending the director's look and listen
### D-475 — Turbo Run pursuit: the arrow again after it got away
- **Date:** 2026-11-26
- **Decision (director):** when the target runs away out of sight, the red arrow appears again on catching up.
- **How:** when the chase is lost (`pursuit_off`, past 450 m, SUSPECT LOST), the arrow is re-armed; it then shows (bounce and fade, D-464) as the chase comes back on (within 160 m). A new speeder still gets it as soon as it's in sight (D-472).
- **Status:** Accepted
### D-476 — Turbo Run: graphics first, then the mode; the player's light bar from behind
- **Date:** 2026-11-26
- **Decision (director):** choose 8-BIT / 16-BIT / HD first, then the game mode; the player's flashing lights still looked off from behind.
- **Menus:** PRESS START, then the graphics, then 1 PLAYER / 2 PLAYERS / PURSUIT, then the start stage (races) or the target (pursuit). EXIT steps back the same way (mode to graphics to title; stage or target to the mode).
- **Light bar (the player's):** each half's lit block now matches the bar (0.62 x 0.09 m, at its height) and reaches past its back face, so from behind the bar's own half lights up (D-462's block sat inside the bar; a first try floated on top). Its siren light (D-460) only works at night; by day it only tinted the player's own rear window.
- **Checked:** a cropped screenshot of the lit bar from behind; the menu order.
- **Status:** Accepted
### D-477 — Turbo Run pursuit: the player's siren light by day again
- **Date:** 2026-11-26
- **Decision (director):** keep the red/blue tint the player's own siren light gave the rear window in daylight.
- **How:** reverts D-476's night-only siren light for the player's car: it lights as in D-460 (soft, short range), day and night. The rest of D-476 stands.
- **Status:** Accepted
### D-478 — Turbo Run: the police car's lit areas, from the director's marks
- **Date:** 2026-11-26
- **Decision (director):** marked on a screenshot: the two lamp halves of the light bar (either side of the middle box) light in a pursuit; the thin strip right across the back is the rear light (tunnels, night, rain).
- **Light bar:** the player's lit block per half is now the lamp's size (0.4 x 0.085 m, 0.36 m out from the middle), not the whole half (D-476), so the middle box stays dark.
- **Rear light:** the police model's lamp area (D-474) is now that strip: |x| up to 0.98 m, 0.79 to 0.86 m high, all texels (it isn't red in the texture). The car shader takes a per-model feather for the tail box (`tail_soft`, default 0.06 m as before); the police strip uses 0.012 m, as the default bled over the panel below.
- **Checked:** cropped rain screenshots from behind.
- **Status:** Accepted
### D-479 — Turbo Run pursuit: the arrow stays longer
- **Date:** 2026-11-26
- **Decision (director):** the target's arrow disappeared too early.
- **How:** it shows 5 s (was 2.2): the three bounces (1.8 s), then it rests over the car, then fades over the last 0.4 s.
- **Status:** Accepted
### D-480 — Turbo Run pursuit: faster radio text; a random clocked speed
- **Date:** 2026-11-26
- **Decision (director):** the radio text scrolls faster; the clocked speed is random in a range.
- **How:** the DMD radio scrolls at 70 dots/s (was 42). The call's speed is random each time, from 15 mph under to 25 mph over the speeder's top speed, to the nearest 5 mph (was its top, to the nearest 10).
- **Status:** Accepted
### D-481 — Turbo Run: the police car's rear LED line and the light bar where the bar is
- **Date:** 2026-11-26
- **Report (director):** the rear light lit a band in the middle of the lamps; the real light is the LED line along their top and round their ends (marked), red in tunnels, at night etc. The roof lights seemed to be only at the front of the car, hidden from the player; the bar's two lamp halves must clearly flash red and blue.
- **Measured:** orthographic renders of `police2.glb` (rear, side, top) with its HD texture. The LED line is red in the texture (dark red in parts): y 0.87 to 0.90 across the middle, dropping to 0.75 at the ends, hooks back in to |x| 0.45, out to |x| 0.9. The roof bar is at z −0.48 to −0.17 (behind the roof's middle), |x| up to 0.6, y 1.34 to 1.42; its lamp halves are |x| 0.15 to 0.6.
- **Rear light (supersedes D-478's strip):** the lamp area is the whole lamp cluster (|x| up to 1.0, y 0.72 to 0.92), red texels only, so the LED line's own shape lights. The car shader's red test is now per model (`tail_red`: least red, ratio over green and blue; default 0.3 and 1.8 as before); the police car uses 0.08 and 2.5, so the line's dark reds light too. D-478's 0.012 m feather stays. The two night glows (D-198) move from the line's middle to the lamps at its ends (|x| 0.72, y 0.81; `tail_glow`).
- **Light bar:** D-462's lit blocks and the glows sat at z +0.15, about 0.45 m in front of the bar, so from behind the roof and the bar hid them. The lit block per lamp half now wraps the painted lamp (0.46 × 0.085 × 0.33 m at |x| 0.375, y 1.387, z −0.32), on every police car, not only the player's. The glows sit on the bar's front and back faces (the player's on its middle), the siren lights over it.
- **Checked:** tests; pursuit screenshots from behind by day and at night.
- **Status:** Accepted
### D-482 — Turbo Run pursuit: the arrow shows between 200 and 150 ft
- **Date:** 2026-11-26
- **Decision (director):** the red arrow over the target car appears between 200 and 150 ft.
- **How (supersedes D-464's trigger, D-472, D-475 and D-479's 5 s):** the arrow shows while the gap to the speeder is between 200 ft and 150 ft (61 to 45.7 m), every time the gap is in that range: it drops and bounces three times, rests over the car, and fades over 0.4 s once the gap leaves the range (closer or further).
- **Status:** Accepted
### D-483 — Turbo Run: random traffic that can always be dodged
- **Date:** 2026-11-26
- **Decision (director):** make the traffic random without causing impossible-to-dodge situations.
- **Before:** every race used the same seed (7) for the track and the traffic, so the traffic was the same each time.
- **Random:** the traffic has its own random stream (`Sim.randomize_traffic()`), seeded afresh each race; the track, pickups and the rest keep the race's seed. `--rc-tseed=N` repeats one. Tests keep the shared stream.
- **Always a way past (`Sim.lanes_stay_open`):** for any speed a player might drive at (20 to 110 m/s, every 5), the cars they would reach within any 1.5 s of driving may fill at most two of the four lanes. So two lanes are always open, for long enough to move across (a lane takes about 0.3 s at full steering). A new car that would break this isn't placed; another is tried on the next step, so the traffic stays as dense (about 11 cars ahead).
- **Lane changes (D-453):** a car doesn't start a pass that would break the rule for a player about to reach it (within 8 s at their own speed, ±10 m/s). Otherwise two cars side by side in our lanes could meet oncoming traffic right in front of the player.
- **Not covered:** cars that change speed after they appear (following, yielding to the police, knocked cars) can still bunch up; the rule is checked when a car appears and when one changes lanes.
- **Tests:** 12 seeds give 12 different traffics, each keeping the rule at every speed, with as many cars as before.
- **Status:** Accepted
### D-484 — Turbo Run: every model's rear lamps checked against renders
- **Date:** 2026-11-26
- **Decision (director):** the police car's rear light is right when braking, but in tunnels it's still two circles; check and fix the other models the same way.
- **Method:** `scripts/tools/render_car_views.py` (Blender, headless) renders each model from behind, the side and above, unlit, at a known scale; the lit texels (lamp box and red test) and the night glows were drawn over the renders and compared with the lamps.
- **Police, saloon:** no round night glows (D-198) any more: a light bar lights in its own shape (`tail_glow: false`; supersedes D-481's move). The saloon's bar lights to its dark edges.
- **Sports car (red):** it used the shader's default box, which also lit the red paint above, below and at the corners of its lamps. Now its own area: the two pill-shaped clusters (|x| 0.19 to 0.71, y 0.735 to 0.855, corners rounded 0.055 m; `tail_round` in the car shader).
- **Supercar:** its yellow paint passed the red test and lit inside the box, while its dark red lenses didn't. The red test is stricter on colour and looser on brightness (0.08, 5×): the red lamps and grille light, the amber outer lamps and the paint don't.
- **Hot hatch:** the box was looser than the cluster and lit red paint round it; now the cluster only (|x| 0.57 to 0.862, y 0.70 to 0.888).
- **Hatchback:** the lit area was right; its night glows sat inboard of the lamps and are now on them.
- **Trucks:** their tail lamps didn't light at all (only glow dots, 0.3 m above the lamps). Both trucks now have a lamp area (red lenses only) that lights at night, in tunnels and in rain, and the dots sit on the lamps. Their headlamps stay glow dots.
- **Glows:** each model's night glows are placed by `tail_glow` on its red lamps, not at the box's middle.
- **Checked:** tests; the overlays; one night screenshot (the supercar). Not each model in the game.
- **Status:** Accepted
### D-485 — Turbo Run pursuit: a smaller arrow with TARGET over it, from 300 ft
- **Date:** 2026-11-26
- **Decision (director):** the red arrow 20 % smaller, with a TARGET text on top; shown from 300 ft.
- **How:** the arrow's size is 0.8 of D-464's. TARGET (`RC_TARGET`, PinPixel, the tag red with a dark outline, like the rival's tag D-290) sits just above it, bounces and fades with it. The range (D-482) is now 300 ft down to 150 ft.
- **Checked:** a pursuit screenshot.
- **Status:** Accepted
### D-486 — Turbo Run pursuit: no dark blob where the damaged car's smoke starts
- **Date:** 2026-11-26
- **Report (director):** sometimes a black circle where the smoke comes from on the damaged target car.
- **Cause (likely):** at high damage the smoke was dark (grey 0.3) and dense (alpha 0.7), and every puff started small at one point at nearly full strength, so the newest puffs piled up into a dark disc at the source.
- **Fix:** puffs start spread over a 0.3 m sphere and fade in over the first third of their life (was 12 %); the heaviest smoke is lighter and thinner (grey 0.42, alpha 0.5).
- **Checked:** not seen in a run yet (it needs a heavily damaged speeder up close); the director to confirm.
- **Status:** Accepted
### D-487 — Turbo Run pursuit: the tunnel turns see-through for an arrest
- **Date:** 2026-11-26
- **Decision (director):** when busting a car in a tunnel, as the camera moves back, make the tunnel semi-transparent so the cars can be seen.
- **How:** while the arrest camera (D-472) is out and the player or the camera is inside a tunnel, the tunnel's walls, roof and portals fade to 30 % solid (`ARREST_TUNNEL_ALPHA`), with the camera's move, and back as it returns. The materials are only switched to blending while faded, so nothing changes the rest of the time.
- **Checked:** tests only; not seen in a run (it needs a bust inside a tunnel).
- **Status:** Accepted
### D-488 — Turbo Run: the helicopter comes in over the camera and turns with its movement
- **Date:** 2026-11-26
- **Report (director):** the helicopter's flight makes no sense: it appears out of thin air (it could fly in from the top of the screen) and turns the wrong way for the movement it's making.
- **Cause:** it started in mid-sky, 150 m ahead and 30 m to one side, and came in with its nose turned 70° towards the side it came from, so it flew sideways and backwards. Hovering, its turn and bank ran at another rate (0.8 rad/s) than its sideways drift (0.6), so half the time it leaned and turned against its own movement.
- **Fly-in (supersedes D-436's):** it starts 24 m behind the car, 16 m up (behind and above the camera), and comes over the camera into the top of the screen, nose first and nose down, overtaking the car. It flares as it slows, then swings round by its side to face the car, banking into the turn, and settles into the hover. The chopper sound is loud almost at once, as it passes overhead.
- **Hover:** it drifts out to its side and back (4 m); its nose (up to 25°) and bank (6°) follow its sideways speed.
- **Leaving (D-437):** still at the camera and over it, now straight from where it hovered, with its nose and bank easing level (it side-stepped and banked for no reason).
- **Checked:** screenshots of the end of the turn, the hover and the exit. The first second of the fly-in (the entry at the top of the screen) wasn't caught in a screenshot; the director to confirm.
- **Status:** Accepted
### D-489 — Turbo Run pursuit: the fine animation shows the busted car
- **Date:** 2026-11-26
- **Report (director):** the BUSTED animation on the DMD in a pursuit shows two police cars instead of one police car and the busted car.
- **Cause:** the animation (D-135) draws the player's car and a police car pulling up; in a pursuit the player's picture is the police car.
- **Fix:** in a pursuit's fine, the car drawn is the busted speeder's picture, in its paint (`DmdAnims.busted_sprite`); a race's own bust still shows the player's car.
- **Checked:** tests only. Not seen on the DMD: in the quick dev bust (`--rc-bust-at=1`) the first radio call was still showing, and it has priority over animations (D-468). The director to confirm.
- **Status:** Accepted
### D-490 — The collection is called VPin Games, with the director's logo
- **Date:** 2026-11-26
- **Decision (director):** rename the game from PinGames to VPin Games; the director added a logo, `vpingames.png`.
- **Name:** shown as VPIN GAMES (`APP_TITLE`, still used on the DMD), in the window titles, the project name (`config/name`, which the browser build's page title and app name follow), the Windows and Android app names, and the README.
- **Logo:** `assets/textures/shell/logo.png` (the director's picture cropped to its content, 1280 px wide; `scripts/tools/prepare_shell_logo.py`, the original kept in `assets/source/shell/`). It replaces the marquee-font title on the attract title page (TABLE and BACKGLASS) and on the game picker (`UI.shell_logo`). The app icons are the logo on a dark rounded tile (replaces D-177's placeholder and its `gen_app_icon.py`).
- **Left as they are, on purpose:** the settings folder and file (`%APPDATA%\PinGames\pingames.cfg`: renaming would lose settings and scores unless moved), the Android package ids (`org.pingames.*`: a new id installs as a second app), the export file names and deploy addresses (`exports\PinGames-*.apk`, `web.phoenixfox.net/pingames/`), the `PINGAMES_DEV_*` variables, the repository and its folder, and the name in older log entries. Each is the director's call.
- **Checked:** tests; a screenshot of the game picker (the logo over SELECT GAME). The attract title page and its backglass weren't seen.
- **Status:** Accepted

### D-491 — Turbo Run pursuit: an upright damage bar with DAMAGE inside it
- **Date:** 2026-11-26
- **Decision (director):** make the pursuit damage bar vertical, with the D A M A G E text drawn inside the bar.
- **How:** the bar under SUSPECT and the distance is now upright (48 x 252 px) and fills from the bottom; the word (`RC_DAMAGE`) runs down it, a letter a line, in the UI font, over the fill. It replaces the word above a 260 x 24 bar. Same place (under the clock block, D-461), same colours (red; blinking yellow from 75 %).
- **Checked:** tests; a pursuit screenshot with a damaged speeder.
- **Status:** Accepted
### D-492 — Turbo Run pursuit: a see-through damage bar in a metal frame, on the left in portrait
- **Date:** 2026-11-26
- **Decision (director):** on 3 screens place the damage bar on the left side of the screen; make it transparent except a metallic frame and the text inside; fill it from the bottom up with red, 50 % transparent.
- **Look:** no backing any more: a metal frame (a dark edge, bright steel, darker steel inside; 7 px), the letters of DAMAGE down it, and the fill behind them, red at half strength, rising from the bottom (it still blinks yellow from 75 %, also at half strength). 58 x 260 px.
- **Place:** with a portrait TABLE (the cabinet layouts, and any tall window) it sits on the HUD's left side, 40 px in and 24 % down the screen (`PURSUIT_BAR_AT`). With a landscape TABLE it stays under SUSPECT and the distance (D-491), which is already at the left there.
- **Checked:** tests; a portrait pursuit screenshot with a damaged speeder.
- **Status:** Accepted
### D-493 — Turbo Run pursuit: on one screen the damage bar sits left of the timer; no stage message on the DMD
- **Date:** 2026-11-26
- **Decision (director):** on 1 screen put the damage bar to the left of the timer and distance; the DMD shouldn't show stage changes in a pursuit.
- **Bar:** with a landscape TABLE (the one-screen layouts) the bar stands at the HUD's left edge, level with the top of the clock, and the clock, SUSPECT and distance block sits to its right (it was under that block, D-491). Portrait is as D-492. The bar is always a child of the HUD now, placed by its layout.
- **DMD:** a pursuit's stage crossings (D-460) no longer flash STAGE n on the DMD; the HUD's stage number still counts.
- **Checked:** tests; a landscape pursuit screenshot.
- **Status:** Accepted
### D-494 — Turbo Run pursuit: the damage bar is as tall as the timer and distance block
- **Date:** 2026-11-26
- **Decision (director):** the damage bar needs to be aligned vertically with the time + distance.
- **How:** in landscape the bar starts at the top of TIME and ends at the bottom of the distance: it takes the block's top and height each frame (never shorter than its letters need), and the letters stay centred in it. It sat a little higher and was shorter than the block (D-493).
- **Checked:** tests; a landscape pursuit screenshot.
- **Status:** Accepted
### D-495 — Turbo Run pursuit: the damage bar's fill a bit more solid
- **Date:** 2026-11-26
- **Decision (director):** make the damage bar fill a bit more solid.
- **How:** the fill is 68 % solid (`PURSUIT_BAR_FILL`; D-492 had 50 %), red and the yellow blink alike.
- **Checked:** tests only.
- **Status:** Accepted
### D-496 — Turbo Run pursuit: the speeder's damage slowly goes down when it isn't being hit
- **Date:** 2026-11-26
- **Decision (director):** make the damage go slowly down if the target is not being hit.
- **How:** 3 s after the last ram (`HEAL_WAIT`) the speeder's damage drops by 2 % of the bar a second (`HEAL_RATE`: a full bar would empty in 50 s), until the next ram, whether or not the chase is on. A wrecked car stays wrecked. The bar, the smoke and the DMD follow it down.
- **Tests:** a speeder at 50 % left alone keeps it for 3 s, then is down to about 36 % after 10 s.
- **Status:** Accepted
### D-497 — Turbo Run pursuit: the police car's siren has three tones
- **Date:** 2026-11-26
- **Decision (director):** more than one siren sound for the cop car in pursuit mode, like a real cop car.
- **Tones** (`OWN_SIRENS`, each a seamless loop made in code with the two-tone siren's square-and-sine voice, its pitch sweeping smoothly up and down): a **wail** (600 to 1400 Hz over 4 s), a **yelp** (the same sweep in 0.32 s) and a **phaser** (750 to 1450 Hz, 12.5 times a second).
- **When:** while the chase is on, by the gap to the suspect: the wail further than 85 m off, the yelp from there in, the phaser within 32 m (right behind it, ramming). It drops back a tone 14 m further out than it stepped up, so it doesn't flutter at the edge. The tone switches at once, as on a real car. Silent when the chase is off, during the arrest, and in the menus.
- **Unchanged:** the race's police cars (chasing the player) keep their two-tone siren (D-135); the player's pursuit car no longer uses that one.
- **Checked:** tests only. Not heard: the director to judge the sound.
- **Status:** Accepted
### D-498 — Turbo Run: the SHIFT notice uses the game's title font
- **Date:** 2026-11-26
- **Decision (director):** the shift notice in the middle of the screen should use the sunset font.
- **How:** the blinking SHIFT word beside the gear lever is drawn with `UI.styled_label` in the game's title font (`sunset_metal`, D-366) at scale 3, as the other big words are (D-062). It was red UI dot text, 144 px. Its place, blink and rise are unchanged.
- **Checked:** tests only. The notice wasn't caught in a screenshot (the test runs' autopilot shifts by itself).
- **Status:** Accepted
### D-499 — Turbo Run: the engine settles at top speed
- **Date:** 2026-11-27
- **Decision (director):** the car's sound at top speed is a bit annoying and sounds as if the engine is forced.
- **Cause:** at top speed in H the revs sit at the top of the tachometer, so the rev limiter's bounce (D-112: the pitch dropping 18 times a second) ran the whole time, on the engine's highest note with the whine at its loudest.
- **How:** the limiter bounces only where it tells the player something: in L at the redline (time to shift) and revving on the grid. In H the note rises less over the rev range (`ENGINE_H_PITCH` 1.15, L keeps 1.5: about 17 % lower at top speed) and the whine rises 15 dB instead of 22 (`ENGINE_H_WHINE_DB`), so top speed is a steady, lower cruise. Nitro still lifts the pitch.
- **Checked:** tests only. Not heard: the director to judge the sound.
- **Status:** Accepted
### D-500 — Styled fonts: fixed-width digits for numbers that change
- **Date:** 2026-11-27
- **Decision (director):** the score font should be fixed width, so the numbers don't shake when they change.
- **How:** `StyledFonts.get_font(style, tabular)` builds a second version of a styled font in which the digits 0-9 all take the widest digit's advance, each centred in its cell; letters and punctuation are unchanged. `UI.styled_label(..., tabular)` asks for it, and Turbo Run's pixel-font swap (D-384) keeps it in 8-BIT and 16-BIT.
- **Used by:** Turbo Run's score, clock, drift points and the pursuit's distance. Titles and other text keep the proportional digits.
- **Tests:** the tabular sunset fonts (HD, 8-BIT, both 16-BIT) have one digit width.
- **Status:** Accepted
### D-501 — Turbo Run 2P: a little catch-up for the car behind
- **Date:** 2026-11-27
- **Decision (director):** in two-player mode add a bit of rubber-banding to keep things interesting.
- **How:** the car behind gets more top speed and engine pull, growing with the gap: nothing within 40 m (`CATCH_FROM`), rising evenly to +8 % top speed (`CATCH_TOP`, nitro's too) and +25 % pull (`CATCH_PULL`) at 300 m or more (`CATCH_FULL`). The leader is never slowed. The tachometer and gears are unchanged; the speedometer shows the real speed.
- **1P and pursuit:** unchanged.
- **Tests:** none side by side, full for the car far behind, none for the leader, none in 1P.
- **Status:** Accepted
### D-502 — Turbo Run 2P: the race map on the line between the halves
- **Date:** 2026-11-27
- **Decision (director):** in two-player mode draw a map in the split of the screens: a black line with markers for the stage borders and an icon for each player's car.
- **How:** the black line between the halves (D-289) is now the map (`games/racer/split_map.gd`, drawn in code over both halves). The whole race runs up it, start at the bottom (300 px up, above the gauges) and finish at the top (90 px down, between the two DMDs): a white tick at the start and at every stage border, a chequered bar at the finish. Each car is a small top-down car icon placed by its distance: P1 yellow on the left of the line, P2 cyan on the right (the DMD strip's colours, D-289), so both show when they are level.
- **Proposed by Claude, for the director to judge:** the icons' colours (player colours rather than each car's paint), their size (26 x 46) and the map covering the whole race even when starting from a later stage.
- **Tests:** a car's place on the map is its share of the race.
- **Status:** Accepted
### D-503 — Turbo Run: side hits bounce both cars 20 % more
- **Date:** 2026-11-27
- **Decision (director):** when hitting cars on the side, bounce both cars 20 % more.
- **How:** a side-swipe with traffic throws the player sideways at 8.4 m/s (`SIDE_BOUNCE`, was 7.0) and shoves the other car 1.92 m (a truck 0.96 m; were 1.6 and 0.8). The two players swiping each other (2P) both bounce at 7.2 m/s (`RIVAL_SIDE_BOUNCE`, was 6.0). In a pursuit, side contact with the speeder uses the same 8.4 m/s for the player and pushes the speeder 20 % further.
- **Unchanged:** the speed lost, the turn away (D-239), and the police ramming the player or being rammed (D-142, D-198), which are hits rather than side-swipes.
- **Checked:** tests only.
- **Status:** Accepted
### D-504 — Turbo Run: police rams bounce both cars 20 % more
- **Date:** 2026-11-27
- **Decision (director):** police rams too (after D-503).
- **How:** when the police car slams into the player, the player is thrown sideways at 10.8 m/s (`HIT_BOUNCE`, was 9.0) and the police car moves 1.44 m the other way (was 1.2). When the player runs into the police car, it is shoved 1.68 m aside (was 1.4) and the player bounces at 5.4 m/s (half of `HIT_BOUNCE`, was 4.5).
- **Unchanged:** the speed lost, the turn away, the third hit's spin-out, and police cars clashing with each other (D-372).
- **Checked:** tests only.
- **Status:** Accepted
### D-505 — Turbo Run: car bits fly out of a contact, in each car's colour
- **Date:** 2026-11-27
- **Decision (director):** make some particles blast out of cars when there is contact, in the colour of the car texture, representing car bits.
- **What:** every contact between vehicles throws out small flat pieces (13 cm, tumbling) from both of them, on top of the sparks and dust (D-292): 14 from each vehicle for a bump or ram, 30 and bigger for a crash. Each vehicle's pieces go up and out to its own side of the contact, carried along at about the car's speed, then drop behind and fade (0.8 s).
- **Colour:** the paintwork's colour is read from the vehicle's own texture (the average of its strongly coloured texels, which is how the car shader tells paint from glass and chrome, D-312; a texture with hardly any, such as a grey truck, gives its overall average), then repainted as the car is (hue turn, black, grey; as `car.gdshader`). Pieces vary between that colour and a darker shade of it. The police car's are white and black.
- **Where:** side-swipes and nose-to-tail bumps with traffic, crashes into a car or truck (the other vehicle is the nearest one), the two players touching, police rams both ways, police cars clashing, and the pursuit's hits on the speeder.
- **Code:** `_bits`, `_paint_color` and `_traffic_kind` in `games/racer/game.gd` (the last one now also picks the traffic model for drawing).
- **Tests:** the red car's colour comes out red, a repaint changes it, black is black. **Checked:** a staged truck crash screenshot (orange pieces from the car, grey from the truck).
- **Status:** Accepted
### D-506 — Turbo Run map: stage markers are red circles with a black border
- **Date:** 2026-11-27
- **Decision (director):** make the stage markers in the 2-player map red circles with a black border.
- **How:** the white ticks of D-502 give way to red discs (9 px radius) with a 3 px black rim, at the start and at every stage border. The chequered finish bar stays.
- **Status:** Accepted
### D-507 — Turbo Run: the race map in 1 player too, down the left side
- **Date:** 2026-11-27
- **Decision (director):** display the map in 1 player too, at the left side of the screen, not touching the screen's end.
- **How:** the same map (`split_map.gd`, `solo`) is part of the 1P HUD: its line stands 56 px in from the left edge and runs only from the start (300 px up, above the tachometer) to the finish (90 px down), with the player's yellow car icon on the line.
- **Not in a pursuit (proposed by Claude):** a pursuit has no finish line to drive to, and in landscape its damage bar stands at the left edge (D-493). 2P keeps its map on the split (D-502).
- **Checked:** tests; a portrait 1P screenshot.
- **Status:** Accepted
### D-508 — Turbo Run: the 1P map closer to the left edge
- **Date:** 2026-11-27
- **Decision (director):** move the 1-player map closer to the edge, leaving just a handful of pixels between the map and the edge.
- **How:** the line stands 26 px from the left edge (was 56, D-507). The 1P finish bar is 4 chequers wide instead of 6, so its left end is 6 px from the edge; the stage circles end 14 px from it and the car icon about 12 px. 2P is unchanged.
- **Checked:** tests; a portrait 1P screenshot.
- **Status:** Accepted
### D-509 — Turbo Run: the 1P map at the screen edge, its line from the first marker to the finish
- **Date:** 2026-11-27
- **Decision (director, with a marked-up screenshot):** place the map where the green line is (close to the left edge of the screen, from the finish height down to near the bottom, left of the tachometer); the black line starts under the first red marker and stops under the goal marker, not past or before.
- **Cause of the gap:** on a landscape screen wider than 16:9 the HUD is a centred 1920 x 1080 area (D-254), so a map inside the HUD could not get nearer the screen edge than that area does.
- **How:** the 1P map is drawn on the TABLE itself, not in the HUD (it shows and hides with the HUD; not in 2P or a pursuit). Its line is 36 px from the screen edge (`SOLO_X`), the finish 90 px from the top and the start 50 px from the bottom (`SOLO_BOTTOM`). On a landscape screen where the HUD starts less than 60 px in (16:9 or narrower) the tachometer is in that corner, so there the start stays 300 px up, above it. The line runs exactly from the start marker to the finish bar. Supersedes the positions of D-507 and D-508.
- **Checked:** tests; screenshots in portrait, in the single-screen layout at 16:9, and at 21:9 (a wide screen like the one in the screenshot).
- **Status:** Accepted
### D-510 — Turbo Run: realistic contact effects (streak sparks, textured shards that bounce, smoke)
- **Date:** 2026-11-27
- **Decision (director):** make the contact particles more realistic: fewer, another shape, smoke, less travel, closer to the ground; sparks like a grinder's (smaller, brighter). After Claude's proposal: all three parts, and the shards carry the car's texture.
- **Sparks** (supersede the dots of D-303 and D-310): 100 per contact (150 in a crash), each a thin streak along its own flight (2.2 cm wide, up to about half a metre long), turned to face the camera, drawn additively at 1.6 times white so the scene's glow blooms on them. White-hot, cooling through yellow and orange to dull red. They stream for under half a second from the contact point, which rides along with the car, back and outward in a cone, slowing in the air and falling. A streak is never thinner than about a pixel, so it survives 8-BIT and 16-BIT. `shaders/spark.gdshader`.
- **Shards** (supersede the particle bits of D-505): 6 per vehicle in a bump or ram, 13 in a crash (were 14 and 30), irregular flat pieces with 3 to 5 corners, 6 to 14 cm across. Each shows a patch of the vehicle's own texture taken from its paintwork and repainted as the car is (`shaders/shard.gdshader`, the hue rules of the car shader); the police car's come from its white and its black. They are thrown low (under a metre) and to their vehicle's side, tumble, bounce once or twice on the road, then lie flat, skid to a stop and are left behind. Moved by the game, not the particle system (which can neither bounce nor tumble a piece). At most 80 at once per view.
- **Smoke:** a scrape leaves a thin light-grey wisp trailing from the contact for a third of a second; a crash makes a dark puff where it happened and a grey trail from the car for about two seconds. The tan road dust (D-292) stays, a little thinner.
- **Where:** as D-505: traffic bumps and side-swipes, crashes, the two players, police rams and clashes, the pursuit's hits and the wreck.
- **Code:** `games/racer/contact_fx.gd` (one per view), called from `_contact_at` in `game.gd`. Both shaders are in the loading warm-up (D-178). `--rc-burst` stages a contact every half second.
- **A bug found on the way:** a spark's brightness used pow() of a value that could fall a hair below zero; the result is not a number, and the glow smeared each such pixel into a white disc. The shader clamps it.
- **Tests:** shard patches come from the red car's red paintwork; trucks and the police car have patches; a shard stays below a metre, lands and stops. **Checked:** staged contacts in HD and 16-BIT screenshots. Not seen in motion: the director to judge.
- **Status:** Accepted
### D-511 — Turbo Run contact effects: shards seen flying, no black blob in smoke, sparks at the moment of the hit
- **Date:** 2026-11-27
- **Reports (director, after D-510):** the shards show lying on the road but aren't seen flying out; the black circle blob seen before on a smoking car is there again; the sparks look good but feel delayed to the hit.
- **Shards:** they were thrown towards their own vehicle's side, so under it, and were back on the road in a third of a second. Now they are twice the size (12 to 26 cm across), start at 0.3 to 0.7 m, go up at 1.6 to 3.6 m/s (to about roof height, no more) and spread both ways across the road, leaving at 88 to 99 % of the car's speed so they stay beside and behind it. They bounce a little higher and skid much longer (the road takes 9 m/s² off them, was 30) before they are left behind.
- **Black blob, the real cause:** a CPUParticles3D emitter draws a stray black puff at its origin (already noted for the tyre smoke, D-100). The speeder's smoke (D-464) and the contact smoke and dust (D-292, D-510) all used such emitters; the earlier fixes changed the texture and the colour (D-474, D-486) and so did not cure it. All of them are now our own pooled puffs in one MultiMesh (`ContactFx.puff`, at most 256), which fade in over the first fifth of their life: the road dust, the scrape wisp, the crash puff and trail, and the damaged speeder's and wreck's smoke (same colours, rate and drift as before). The contact smoke is also lighter and thinner (crash puff mid grey at 30 %, trail light grey at 22 %), and keeps most of the car's speed so it trails behind instead of vanishing at once.
- **Sparks:** four fifths of them now leave in the first tenth of a second (they were spread evenly over 0.4 s, so the fan built up after the hit). They are also slower (up to 22 % of the car's speed, was 50 %: some shot metres up into the sky) in a slightly narrower cone.
- **Still CPUParticles3D:** the sparks only. They are additive, so a black puff adds nothing and cannot show.
- **Tests:** as D-510 (the shard's flight still stays under 1.2 m and ends at rest). **Checked:** a staged contact at 150 mph in a screenshot (sparks, flying shards, wisp, no blob). The damaged speeder's smoke was not seen up close in a run: the director to confirm the blob is gone there.
- **Status:** Accepted
### D-512 — Turbo Run: square pixel sparks in 8-BIT and 16-BIT; the 1P map runs from the clock caption to the tachometer
- **Date:** 2026-11-27
- **Decision (director):** in 16-BIT and 8-BIT the metal scratch particles are pixelated. The single player map lines up at the top with the top of the TIME text and at the bottom with the top of the tachometer.
- **Sparks:** in 8-BIT and 16-BIT each spark is a hard square, 2 of the low-resolution pixels across, sitting on the pixel grid, in flat colours (white, yellow, orange, red: the heat ramp in steps of a third), fully there or gone, and not over white, so the glow leaves it alone. HD keeps the streaks of D-510. One uniform (`pixels`) on the spark shader, set with the graphics mode.
- **1P map** (supersedes the ends of D-509; its place by the left edge stays): the top of the finish marker is level with the top of the TIME letters, the bottom of the start marker with the top of the tachometer arc, in portrait and landscape. Read from the HUD each frame, so it follows the layout. The 2P map is unchanged.
- **Checked:** windowed HD screenshot, measured: finish marker top and TIME top on the same row, start marker bottom one pixel above the arc; 32:9 screenshots in 16-BIT and 8-BIT. The sparks were caught in the 8-BIT shot only, and not seen in motion: the director to judge their size.
- **Status:** Accepted
### D-513 — Turbo Run sparks: brighter, light golden yellow, changing colour over their life
- **Date:** 2026-11-27
- **Decision (director):** the sparks need to be brighter, light golden yellow, with a colour change over their life.
- **Colour:** a spark starts light golden yellow, turns gold by a third of its life, orange by half, orange-red by four fifths, and fades out dark red (was white, yellow, orange, red, D-510).
- **Brightness:** HD draws them at 2.6 times white (was 1.6), so the glow blooms more on them. 8-BIT and 16-BIT stay at full brightness with no glow (D-512), with the ramp in steps of a quarter (was a third), so the yellow, gold, orange and red steps all show.
- **A bug fixed on the way:** D-512 made the HD sparks invisible. Its pixel path sets the vertex's screen position, and once a shader sets that anywhere the engine stops filling it in, so the HD path drew nothing. The shader now always sets it.
- **Checked:** HD and 16-BIT screenshots of staged contacts (HD: a white-gold burst at the hit, golden streaks cooling to orange and red; 16-BIT: square yellow and orange pixels).
- **Status:** Accepted
### D-514 — Turbo Run city: an urban motorway (walls, overpasses, tunnels) instead of crossroads
- **Date:** 2026-11-27
- **Decision (director):** in the city stage, instead of crossroads, walls like some motorways through cities have; some overpasses and tunnels.
- **Walls:** a concrete wall 4.5 m high stands on both sides, on the barrier that already held the car (D-216), so nothing changes in how the car or the traffic is stopped. It uses the tunnels' concrete panels with the yellow guide stripe, lit by the scene, and has a flat cap. It rises over the first metres of the city, runs into each tunnel mouth, and the buildings and street lamps show over it.
- **Overpasses** (replace the junctions of D-216, same spacing of 260 to 420 m): a road crosses over on a concrete deck 14 m wide with parapets, its underside at tunnel height (6.5 m), on an abutment at each wall and piers further out. The buildings leave it a gap; no lamp stands under it. Scenery only. None within 40 m of a tunnel mouth.
- **Tunnels in town:** the city had none. Gentle sections wholly inside it may now be a tunnel of 140 to 300 m (6 in 10 of those that qualify, at least 500 m apart, clear of the checkpoints as ever). Its mouth is a concrete face between the building lines, 10 m high, and the buildings stand on beside it. Everything else is the tunnel of D-127 (walls, lamps, sound, no rain).
- **Removed:** the cross streets with zebra crossings and the traffic lights (`junction.gdshader`, the light builder in `city.gd`, the `tlight` object).
- **A bug fixed on the way:** buildings were scaled along the world's axes, not their own, so where the road had turned they were skewed and their corners reached towards the road (seen poking through a tunnel wall). Now scaled along their own axes: the blocks are square to the road everywhere.
- **Code:** `track.gd` (`overpasses`, `_maybe_city_tunnel`, `city_wall_h`), `city.gd` (`build_walls`, `build_overpasses`), `tunnel.gd` (the town portal).
- **Tests:** the city has at least 5 overpasses, all in the city and none at a tunnel; at least one city tunnel; a wall in the city and none on the beach. The older tunnel test now allows buildings beside a tunnel.
- **Checked:** night screenshots of stages 6 and 7 in HD (windowed) and 16-BIT (32:9): walls, an overpass, a city tunnel inside and its mouth. Not seen in daylight (the city is always at night) nor in motion.
- **Status:** Accepted
### D-515 — The Android APK also installs and shows on Android TV
- **Date:** 2026-11-27
- **Decision (director):** an Android build of the single-screen version; then whatever Android TV needs: a banner and the LEANBACK_LAUNCHER intent filter.
- **Single screen:** the "Android" preset already is the single-screen version (D-251: `Config.layout()` gives `single` on Android). No change; `scripts\build_android.ps1` builds it.
- **Android TV, one APK for phones and TVs:**
  - the preset's `package/show_in_android_tv` is on: Godot adds the LEANBACK_LAUNCHER category next to LAUNCHER;
  - a banner, 320x180: the VPin Games logo on the app icon's dark tile (`scripts/tools/prepare_tv_banner.py` writes `scripts/android/res/drawable-xhdpi/tv_banner.png`; that folder has a `.gdignore`);
  - the touch screen and leanback are declared "not required", so a TV accepts the app.
- **How:** Godot has no export option for the banner or those two declarations, and `android\` (its build template) is not in the repo. The build script copies the banner into the template and adds `android:banner` and the two `uses-feature` lines to its main manifest, once; on a fresh checkout it builds once to get the template, patches it and builds again. The Quest build shares the template; the additions do nothing there.
- **Nothing else needed in the game:** the touch overlay only shows on a touch screen, and a gamepad uses the single-screen pad layout (D-256).
- **Checked:** the built APK's manifest (aapt2): banner set, LEANBACK_LAUNCHER present, both features not required. Not run on a TV or a phone.
- **Open:** a TV remote without a gamepad. Left and right should work as the flippers; whether its centre button arrives as Enter (START) is not verified, and it has no button for LAUNCH. The director to say if a remote-only layout is wanted.
- **Test:** the Android preset shows on Android TV.
- **Status:** Accepted
### D-516 — Turbo Run two players: a helicopter in each half, for its own player
- **Date:** 2026-11-28
- **Report (director):** in two-player games only player 1 triggers the helicopter, and player 2's screen does not show it at all.
- **Cause:** D-436 meant "not in two-player", but the check ran when the view's world was built: player 1's is built before the mode is chosen, so it had a helicopter anyway; player 2's is built afterwards and had none.
- **Decision:** each half has its own helicopter, called by its own player's checkpoints (the first, and the first in the city, D-437) and filming that player's car. Supersedes D-436's "not in two-player". The halves are separate worlds, so a player doesn't see the other's helicopter; each half plays its chopper sound while its own is out.
- **Checked:** a 2P screenshot (32:9, `--rc-2p --rc-heli`): the helicopter hovers in both halves, ahead of each player's car.
- **Status:** Accepted
### D-517 — Turbo Run: a random time of day that turns with the stages; the helicopter keeps clear of tunnels and flies over overpasses
- **Date:** 2026-11-28
- **Decision (director), time of day:** the game starts at a random time of the day and it progresses as the stages change: day and night last 2 stages each, sunset 1 and dawn 1. Supersedes the fixed schedule of D-193 and D-225 (day 1-3, sunset 4-5, night 6-8, dawn 9-10) and the pursuit loop's own timing (D-460).
- **How:** the day is a cycle of 6 stages (`sky.gd`, `CYCLE`): day 07:30 to 16:24, sunset to 18:24 (the sun sets late in that stage), night to 04:54, dawn to 07:30 (the sun rises a little before half way). A race starts at the beginning of one of those 6 stages, picked at random (`sim.tod_start`), so each kind of light lasts whole stages. Proposal: the director may prefer any moment of the day instead of a whole stage. Both players of a 2P race share the start. The pursuit runs round the same cycle. The attract demo stays in daylight.
- **Consequence:** every area can now be seen at any hour: the city by day, the beach at night. Nothing in the scenery was changed for that.
- **Dev flags:** `--rc-tod-start=N` picks the starting stage of the cycle (0-1 day, 2 sunset, 3-4 night, 5 dawn). `--rc-tod`, `--rc-night` and `--rc-sunset` still fix the time (now in cycle stages).
- **Report (director), helicopter:** the second helicopter clips through an overpass and a tunnel; it should spawn somewhere else or fly over them.
- **Decision:** both.
  - **Tunnels:** called at its checkpoint, it comes only once no tunnel is within 450 m ahead (it is out for 10 s); it waits up to 25 s for that, then does not come. If it still meets a tunnel it climbs over the mouth (out of sight from inside).
  - **Overpasses** (260 to 420 m apart, so it cannot avoid them): from 70 m before one it climbs to 12.5 m above the road, over the deck and its parapets, and comes back down 16 m after it.
- **Code:** `game.gd` (`_heli_wait`, `_heli_clearance`), `heli.gd` (`lift`), `track.gd` (`tunnel_between`).
- **Tests:** the time-of-day test now checks the cycle (2 day, 1 sunset, 2 night, 1 dawn, and round again).
- **Checked:** screenshots of stage 6 by day, at night and at first light (32:9); the helicopter climbing as an overpass comes up (stage 7, staged with `--rc-heli`). Not seen in motion; the wait for a clear stretch is not seen in play.
- **Status:** Accepted
### D-518 — Turbo Run: no tunnel in the finish town or on the run-in to it
- **Date:** 2026-11-28
- **Report (director):** a tunnel appeared at the end of the snow stage, before the goal.
- **Cause:** tunnels (D-127) only kept 60 m clear of the checkpoints and the finish line, so one could stand inside the finish town (D-229). The race's road had one from 450 m to 148 m before the line: through the town's houses and crowd, coming out just before the goal.
- **Fix:** no tunnel in the finish town (the last 600 m and the village after the line), nor within 200 m before it. One that would reach in is cut short, or dropped if that leaves less than the shortest tunnel. The rest of the road is unchanged.
- **Test:** no tunnel in the finish town or within 200 m before it.
- **Status:** Accepted
### D-519 — Turbo Run: a second desert stage and a second fields stage (12 stages)
- **Date:** 2026-11-28
- **Decision (director):** add a desert 2 and a fields 2 stage.
- **Stages:** 1-2 beach, 3-4 forest, 5-6 desert, 7-8 city, 9-10 fields, 11-12 snow. The finish line and its town are at the end of stage 12 (was 10, D-221). Supersedes the order of D-225. The pursuit's loop (D-460) is those twelve, then the forest back to the beach (13 stages round).
- **What follows by itself:** the START STAGE screen goes up to 12; the race map has 12 stage marks; the helicopter's second visit is at the first city checkpoint, now the end of stage 7 (D-437); the day's cycle of 6 stages (D-517) turns exactly twice in a race.
- **Not changed:** the checkpoint bonuses and the clock. The race is 4.6 km longer (27.6 km); the bonus per checkpoint keeps falling to its floor as before, so the last stages are as tight as stages 9-10 were. The director to say if the clock needs retuning.
- **The new stages:** generated like the first of their kind (same scenery rules, another stretch of road); nothing new was drawn for them.
- **Tests:** the areas by stage, the city tests (now stage 7) and the pursuit loop were updated.
- **Checked:** 16-BIT screenshots at the start of stages 6 (desert), 10 (fields) and 12 (snow), with the 12-mark map.
- **Status:** Accepted
### D-520 — Turbo Run: a bumped police car stays slow for a while
- **Date:** 2026-11-28
- **Report (director):** in single player the police car does not slow down when hit; escaping is virtually impossible once it gets to you.
- **Cause:** the bump did cut its speed to 45 % (D-198, D-364), but it then accelerated at 40 m/s² back to the player's speed: at full speed again within a second, about 20 m behind. Escaping needs 120 m (D-200).
- **Fix:** after the player's bump the police car gains only 7 m/s² for 3 s (`STUN_TIME`, `STUN_ACCEL`); after it hits traffic, for 1.2 s. Measured at the normal car's top speed: one bump now leaves it about 95 m behind after 4 s (was 20 m), so one clean bump and a few seconds flat out, or a second bump, loses it.
- **Not changed:** what counts as the player's bump (running into it from behind, steering into its side while it isn't swerving in, or any backup car, D-364). A contact while the lead car is swerving in is still its ram on the player. The same code runs in two-player.
- **Test:** a bumped police car is still slow, and well behind, a second later.
- **Checked:** by simulation only (the gap over time, before and after). Not played.
- **Status:** Accepted, pending the director's play
### D-521 — Turbo Run: police roadblocks, traffic that never overlaps, and cat's eyes
- **Date:** 2026-11-28
- **Decision (director), roadblock:** when a player has 3 police cars after them, a roadblock appears: 2 police cars with flashing lights across the outer lanes and red and white wooden barriers with orange flashing lights in the middle lanes, which can be destroyed by driving through them. No traffic appears near it, before or after. Traffic that reaches it moves to the kerb with its emergency lights on and stops. Traffic cars must not clip through each other.
- **Roadblock (`sim.gd`):**
  - With 3 cars in the chase (`MAX_POLICE`), the road is closed 700 m ahead. It is moved on until the spot is clear of tunnels, overpasses, checkpoint gates (200 m), sharp bends and the finish town.
  - One at a time, shared by both players in a 2P race. The next comes at least 1,500 m further on, while 3 cars are still chasing.
  - A police car stands across each outer lane: driving into one is a crash (a knock at low speed), and a crash with the police close is a bust, as ever. A barrier closes each middle lane: driving through it breaks it (splinters, a jolt), costs 10 % of the speed and scores 3,000. A broken barrier stays open, also for the other player.
  - Going round on the verge is possible (the grass slows the car as usual). Proposal: the director to say if that should be closed too.
  - It is cleared away once every player is 150 m past it.
- **Traffic:** nothing appears within 350 m of it, either side. A car within 170 m on its way there pulls over to its own kerb, indicator flashing (the cars have no separate hazard lamps: the pull-over blinker of D-163), and stops 35 m short; the next stops behind it. It drives on when the roadblock is gone.
- **No overlapping (all traffic, always):** a pass over all pairs each step. Cars that only just touch sideways are pushed apart sideways; otherwise the one behind is held at the other's bumper at no more than its speed; two facing each other both stop.
- **Looks (`roadblock.gd`, `game.gd`):** the game's police model with its light bar flashing, across the lane, nose to the middle. The barrier: two striped planks (`assets/textures/racer/barrier.png`, `scripts/tools/gen_barrier.py`) on A-frame legs, two amber lamps flashing in turn. ROADBLOCK! on the TABLE and the DMD when it is called.
- **Decision (director), cat's eyes:** in the stages not lit by plenty of lamps (all but the city), reflective cat's eyes on the sides of the road that reflect the light of cars: simulated by making them bright where a car is driving.
- **Cat's eyes (`cat_eyes.gd`, `shaders/cat_eye.gdshader`):** a stud every 9 m on both edge lines, everywhere but the city, the finish town and the tunnels. Each is a small disc that faces the camera and is never smaller than about a pixel, so a row reads as points of light. They show only in the dark (night, or the low beams of rain) and only near a car: within 62 m of a spot 34 m ahead of the player's car, and within 30 m of a spot 14 m ahead of each other car (the other player, the police, the nearest traffic, up to 12 cars). 8-BIT and 16-BIT: hard square pixels, no glow.
- **Dev flag:** `--rc-roadblock=N` closes the road N m ahead at GO. `--rc-police --rc-backup=2` gives 3 police cars at once.
- **Tests:** two police cars: none; three: the road is closed ahead; no traffic appears near it; traffic reaching it pulls over, blinks and stops short, never overlapping; a barrier breaks and the car goes on; a police car is a crash; it is cleared once passed.
- **Checked:** screenshots of the roadblock by day (HD and 16-BIT, single screen) and at night (32:9), the splinters after a barrier (cabinet layout), cat's eyes at night in HD and 16-BIT. Not seen: the roadblock called by a real 3-car chase, traffic queuing at it, the police lights at night up close.
- **Status:** Accepted, pending the director's play
### D-522 — Turbo Run car select: a stat's name sits on its own bar; TIME is TIME EXTENSION
- **Date:** 2026-11-28
- **Decision (director):** the text in the stat boxes should be closer to the bar it describes than to the bar before it; TIME is renamed TIME EXTENSION.
- **How:** each stat (name and bar) is one group with the name right on its bar, and a 12 px gap above each group (`showroom.gd`: `STAT_NAME_GAP`, `STAT_GAP`). `RC_STAT_CLOCK` reads TIME EXTENSION.
- **Checked:** a screenshot of the car select (single screen).
- **Status:** Accepted
### D-523 — Turbo Run: the police car's ram sets it back too
- **Date:** 2026-11-28
- **Decision (director):** a contact while the lead police car is swerving in should slow it as well (after D-520 it did not).
- **How:** it is still its ram on the player (the hit counts, the player is slowed and shoved). The police car now keeps 75 % of the player's speed and is slow to recover for 1.5 s; if the player steered into it as it came, it is slowed as much as by the player's own bump (45 %, 3 s) and falls far enough back to clear its ram count (D-198).
- **Test:** the two-car position test no longer lets a ram happen while it measures.
- **Checked:** by the tests only. Not played.
- **Status:** Accepted, pending the director's play
### D-524 — Turbo Run pursuit: CHOOSE YOUR TARGET in the police lettering, the targets on WANTED posters
- **Date:** 2026-11-28
- **Decision (director):** CHOOSE YOUR TARGET uses the police letters; the EASY, NORMAL and HARD boxes in the pursuit mode look like WANTED signs with the cars spinning in the photo area.
- **How (`showroom.gd`):** the title uses the police title font (`cops_metal`, D-371). Each target has a poster of aged paper: WANTED across the top, a framed photo with the car turning in it, then the name and the stats printed in dark ink (the pips are ink boxes). The turntables are hidden in a pursuit. The paper and the photo's backdrop are drawn under the 3D view and the frame and print over it. Single screen: upright posters, the stats under the photo. Cabinet TABLE: wide posters, the stats beside the photo. The chosen poster is bright, the others dimmed, as the cards were.
- **Proposal:** the paper is a flat colour and the lettering is the UI font; the director may want a paper texture, a stencil or western font, or a reward line.
- **Checked:** screenshots of the pursuit car select, single screen and cabinet layout.
- **Status:** Accepted, pending the director's look
### D-525 — Turbo Run pursuit: traffic drives round the bust, never through it
- **Date:** 2026-11-28
- **Report (director):** when the police car busts someone it becomes invulnerable and cars clip through it. It should not; traffic should just drive around.
- **Cause:** during the arrest (D-466) the player's car was made immune to traffic so nothing could spoil the parking, and nothing told the traffic it was there: cars drove through it and through the wreck.
- **Fix:** a stopped wreck, and the police car parking in front of it, are one block in the road for the traffic. Cars coming either way move across to pass it with clearance and at reduced speed until they are clear of its far end; with no room they stop short. As a last guard, a car still in line with the block is held at its edge.
- **Kept:** the player's car cannot be crashed by traffic during the automatic parking (the player is not driving it). With traffic keeping clear this should no longer show.
- **Test:** a car coming up behind the bust never overlaps the police car or the wreck, and gets past or stops.
- **Checked:** by the tests only. Not played.
- **Status:** Accepted, pending the director's play
### D-526 — Turbo Run city: no building in the way of an overpass
- **Date:** 2026-11-28
- **Report (director):** overpasses in the city can't go directly into buildings.
- **Cause:** the deck runs straight out 150 m each way, but the buildings follow the road: where the road bends, blocks further along stood across the deck's line. Only the plots right at the crossing were kept clear (D-514).
- **Fix (`track.gd`, `_in_deck`):** every building plot is checked against the decks near it, in the deck's own direction: a plot that would touch the deck's strip stays empty, and a building already placed in the way when an overpass is decided is removed.
- **Test:** no building stands in the way of an overpass.
- **Checked:** by the test only. Not seen on screen.
- **Status:** Accepted
### D-527 — Turbo Run WANTED posters: the car stays inside the photo, printed in black and white
- **Date:** 2026-11-28
- **Decision (director):** the cars must render inside the photograph area of the WANTED sign (masked), and look as if printed by a black and white printer on the poster's paper.
- **Mask:** in a pursuit the whole 3D view is hidden; each poster shows it again cut to its photo frame, so nothing of a car reaches past the frame (D-524 drew the cars over the posters).
- **Print (`shaders/wanted_print.gdshader`):** the photo is a slanted screen of ink dots in the poster's ink on its paper: big dots where the car is dark, none where it is light. The grey is part brightness, part strongest colour channel, so the blue and the red car keep their shading and stripes (by brightness alone they printed as black shapes). The cars are no longer darkened one by one when not chosen: the whole poster is dimmed.
- **Checked:** screenshots of the pursuit car select at 32:9 and in the cabinet layout.
- **Status:** Accepted, pending the director's look
### D-528 — Turbo Run: no racing kerbs; cat's eyes red on the edges, white on the centre line
- **Date:** 2026-11-28
- **Decision (director):** the roads are not a race track: the red and white kerbs all along them go, the asphalt is a bit wider there instead. Cat's eyes are red on the sides and white on the median.
- **How:** the 1.2 m kerb strip (`RUMBLE`) is drawn as asphalt: a paved shoulder outside the edge line (`road.gdshader`). Nothing changes in the driving: the car is off the road past the same line as before. The city keeps its grey kerb stone and sidewalk. The studs take a colour each (`cat_eyes.gd`): red on both edge lines, white on the centre line (a third row, same 9 m spacing).
- **Checked:** screenshots by day (beach, HD) and at night (forest, HD at 32:9 and 16-BIT in the cabinet layout).
- **Status:** Accepted
### D-529 — Turbo Run: the houses are dark at night, with lit windows
- **Date:** 2026-11-28
- **Decision (director):** the houses (beach and snow) have lights in their windows at night; and they were extremely bright at night with no light source.
- **Cause of the brightness:** the sprites are pre-lit and only tinted at night (D-113); the houses' pale walls stayed far brighter than the land round them.
- **How:** the six house sprites (three beach houses, two chalets, the townhouse) take a darker night tint than the other sprites. Each has a window mask, `<name>_lights.png`, a greyscale texture of its own (not the sprite's alpha), made by `scripts/tools/gen_house_lights.py`: a box round each window's glass, of which only the glass-coloured pixels count, so frames and bars stay dark; plus the door lamps. The sprite shader lights the masked pixels warm as night falls (from night level 0.45), glowing in HD and as flat pixels in 8-BIT and 16-BIT. Not every window is lit. Every house of one kind has the same windows lit.
- **Checked:** screenshots of the beach at night (HD cabinet and 32:9, 16-BIT) and at dawn. The snow town's houses use the same code and masks; not seen in the game at night.
- **Status:** Accepted, pending the director's look
### D-530 — Turbo Run pursuit: traffic steers round, and the speeder swerves round a police car in front
- **Date:** 2026-11-28
- **Decision (director):** traffic avoiding the police car needs to turn, not slide. If the police car blocks the target by driving in front of it, the target does evasive manoeuvres to the sides instead of repeatedly bumping the police car in front.
- **Traffic:** a car driving round something (D-271, D-525) moves sideways no faster than 0.32 of its own speed, and its nose turns into the move (up to 0.3 rad). A car that is stopped no longer slides across.
- **Speeder:** the police car up to 16 m in front of it and in its way closes that lane for it like a car in the way: it picks a neighbouring lane with room at once and moves over at 1.6 times its usual sideways speed. With no free lane it stays, as before.
- **Test:** with the police car held in front of it, the speeder changes lane and is clear, with no bump.
- **Checked:** by the tests only. Not played.
- **Status:** Accepted, pending the director's play
### D-531 — Turbo Run pursuit: crashes cost the police car points
- **Date:** 2026-11-28
- **Decision (director):** the police car must lose points for crashing into traffic or scenery.
- **How (proposal for the amounts):** a crash (traffic or scenery) costs 5,000; knocking a traffic car without crashing costs 1,000 (a bust is 50,000). The score never goes below 0. The crash animation on the DMD shows the points lost. Races are unchanged.
- **Tests:** a crash in a pursuit takes 5,000 and the score stops at 0; a crash in a race takes nothing.
- **Checked:** by the tests only. The DMD line not seen.
- **Status:** Accepted, pending the director's play
### D-532 — Turbo Run roadblock: the police cars and barriers stand in random lanes
- **Date:** 2026-11-28
- **Decision (director):** in a roadblock the cars and barriers are placed at random, 2 and 2, over the 4 lanes (D-521 always had the cars on the outer lanes and the barriers in the middle).
- **How:** each roadblock draws its own lanes (`roadblock.cops`, `roadblock.barriers`): any of the 6 arrangements, two police cars side by side included. Both players see the same one. A police car standing across its lane reaches a little into the lanes beside it, so a barrier next to one is a narrower gap, as before.
- **Tests:** two cars and two barriers over the four lanes; the layouts differ.
- **Checked:** by the tests only (the screenshots taken were too far from the roadblock to show its layout).
- **Status:** Accepted
### D-533 — Turbo Run cat's eyes: dark once past the bonnet
- **Date:** 2026-11-28
- **Decision (director):** a cat's eye goes dark as soon as it passes the player car's bonnet, unless another car going the same way is behind.
- **How:** every car lights the studs in front of its own bonnet only (D-521 lit a round patch that reached about 28 m behind the player's car). The game passes each car's bonnet and facing to the shader (`fronts`). A car following behind lights the studs ahead of its own bonnet, so those beside and behind the player's car shine again in its lights; an oncoming car lights the studs on its side of the meeting.
- **Checked:** a screenshot at night (HD, 32:9).
- **Status:** Accepted
### D-534 — Turbo Run pursuit: damage never mends back across a threshold
- **Date:** 2026-11-28
- **Decision (director):** there are 4 damage thresholds: up to 25 %, up to 50 %, up to 75 % and 100 %. The damage that goes down over time (D-496) can never cross one: a wanted car at 55 % only mends down to 50 %.
- **How:** the mending stops at the threshold at or below the current damage (`DMG_STEP`). Under 25 % it still mends to nothing.
- **Not done:** nothing else is tied to the thresholds yet (the damage bar and the car's look are as they were). The director to say if the bar should show the four steps or the car should look different at each.
- **Test:** 55 % mends to 50 % and stays; 20 % mends to 0.
- **Status:** Accepted
### D-535 — Turbo Run pursuit: TARGET for SUSPECT, INTERCEPT! for ENGAGING!
- **Date:** 2026-11-28
- **Decision (director):** replace SUSPECT with TARGET and the ENGAGE call with INTERCEPT! (the director wrote INCERCEPT!; taken as a slip for INTERCEPT!).
- **How:** the texts only (`strings.csv`; the keys keep their names): the HUD label, TARGET LOST, TARGETS BUSTED, the two radio lines (IN SIGHT, and INTERCEPT THE TARGET AND STOP IT), and INTERCEPT! when the chase comes on.
- **Status:** Accepted
### D-536 — Turbo Run 8-BIT police title font: one baseline for all three rows
- **Date:** 2026-11-28
- **Report (director):** the text in `title_cops_8` has misaligned letters in the game; the director resized the second row in the PNG.
- **Found:** in the image A to P stood 1 px higher than the rest. After the director's resize, rows 1 and 2 (A to Z, 0 to 5) end on the same line, and row 3 (6 to 9, ! ? & . , - :) still ends 1 px lower.
- **Fix:** the styled-font data takes an optional `dy` per glyph (`styled_fonts.gd`); row 3 of `title_cops_8.json` has `dy` -1, so every glyph sits on one baseline. The image is the director's, untouched.
- **Left as drawn:** Q to Z are now 16 px tall and A to P 17 px (their tops differ by 1 px), and 6 to 9 are 18 px tall where 0 to 5 are 17. `gen_pixel_font.py --police` would overwrite the image and this data: not to be run on this font.
- **Checked:** a screenshot of the pursuit target select in 8-BIT.
- **Status:** Accepted, pending the director's look
### D-537 — Turbo Run 8-BIT police title font: glyph boxes re-read from the director's new image
- **Date:** 2026-11-28
- **Context:** the director updated `title_cops_8.png` again. Most glyphs are now 1 px wider than the boxes in `title_cops_8.json`, so their right-hand column was cut off in the game.
- **Fix:** the boxes' widths and advances are re-read from the image (each glyph's own run of columns in its row); positions, heights and the row 3 offset of D-536 are unchanged (the rows are where they were).
- **Checked:** a screenshot of the pursuit target select in 8-BIT.
- **Status:** Accepted
### D-538 — Turbo Run 8-BIT title font: glyph boxes re-read from the director's new image
- **Date:** 2026-11-28
- **Context:** the director updated `title_sunset_8.png` as well: the same shapes as the new police image (most glyphs 1 px wider), and the third row drawn 1 px lower than the boxes in `title_sunset_8.json` expected.
- **Fix:** widths and advances re-read from the image, as in D-537. The third row's boxes start 1 px lower (y 47), which puts 6 to 9 and the punctuation on the same baseline as the letters and keeps the comma's tail whole (it was cut by a pixel). No `dy` is needed here.
- **Left as drawn:** Q to Z are 16 px tall, A to P 17 px.
- **Checked:** a screenshot of the car select title in 8-BIT.
- **Status:** Accepted
### D-539 — Turbo Run 8-BIT title font: the director's upright sheet, on trial
- **Date:** 2026-11-28
- **Decision (director):** try `title_sunset_8_b.png` instead of the italic 8-BIT title font.
- **The file:** not a ready font image but a sheet (4640x928): upright pixel letters blown up 13.81 times on a 336-pixel-wide grid, rows A to N, O to Z, then 0 to 9 ! ? & . , ;
- **How:** `scripts/tools/gen_pixel_font_b.py` reads each art pixel back from the middle of its cell, snaps the colours to 3 (yellow, pink, the darker pink edge) and cuts the glyphs: `assets/fonts/title_sunset_8b.png` + `.json` (336x67, style `sunset_8b`; glyphs 19 px tall, 1 px between letters). ":" is two of the sheet's periods. The 8-BIT mode's title font is now `sunset_8b` (`PIXEL_FONTS` in `game.gd`). The italic `sunset_8` stays in the project: one word in `PIXEL_FONTS` switches back.
- **Open (director):** the sheet has no "-" (it falls back to the HD font's); the letters have no dark outline, so they stand out less on a bright sky than the italic ones; the police font in 8-BIT (`cops_8`) is still the italic one, so a blue and red version of this would be needed for a pursuit to match; the director's sheet lies in `assets/fonts/` (8.7 MB, it would go into the builds): proposal to move it to `assets/source/racer/`.
- **Checked:** screenshots in 8-BIT: car select, the HUD in a race, single screen and cabinet layout.
- **Status:** On trial, the director to decide
### D-540 — Turbo Run 8-BIT title font on trial: the director's own pixel image, used as it is
- **Date:** 2026-11-28
- **Context:** the director replaced the big sheet of D-539 with a finished pixel image under the same name, `assets/fonts/title_sunset_8_b.png` (336x67): slanted letters with a dark drop shadow, a "-" after Z, and 0 to 9 ! ? & . , ;
- **How:** the image is used directly, untouched. `scripts/tools/gen_pixel_font_b.py` (rewritten) only reads the glyph boxes from it into `title_sunset_8_b.json` (style `sunset_8_b`): every letter, digit and ! ? & is 19 px tall on one baseline. The 8-BIT title font is `sunset_8_b` (`PIXEL_FONTS`). The files made for D-539 (`title_sunset_8b.png/.json`) are removed. This supersedes the conversion of D-539.
- **Open (director):** the image has ";" but no ":" (a colon falls back to the HD font's); the police font in 8-BIT is still the older italic `cops_8`.
- **Checked:** screenshots in 8-BIT: car select and the HUD in a race.
- **Status:** On trial, the director to decide
### D-541 — Turbo Run 8-BIT police title font on trial: the director's `title_cops_8_b`
- **Date:** 2026-11-28
- **Context:** the director added `assets/fonts/title_cops_8_b.png` (336x67), in police blue over red.
- **How:** used directly, untouched; `gen_pixel_font_b.py` reads its glyph boxes into `title_cops_8_b.json` (each image has its own list of glyphs there). The 8-BIT police font is `cops_8_b` (`PIXEL_FONTS`); the italic `cops_8` stays in the project.
- **Found:** this image is a recolour of the upright conversion of D-539 (the first try), not of the director's later slanted image of D-540: upright letters, no drop shadow, no "-", a ":" at the end, and a few stray orange pixels left by that conversion. So in 8-BIT the police lettering and the race lettering are two different styles.
- **Proposal:** make the police image from `title_sunset_8_b.png` by recolouring it (yellow to blue, magenta to red, the shadow kept), as the older police fonts were made (D-384). The director to decide.
- **Checked:** screenshots in 8-BIT: the pursuit target select title.
- **Status:** On trial, the director to decide
### D-542 — Turbo Run WANTED posters: the print is plain ink lettering
- **Date:** 2026-11-28
- **Report (director, with a screenshot in 8-BIT):** the text on the posters is not legible.
- **Cause:** the UI lettering is made of dots, each with a dark rim baked in so that light text reads over a scene (D-232). Coloured in dark ink for the posters (D-524), the dots and their rims ran together into blobs, worst in 8-BIT and 16-BIT.
- **Fix (`showroom.gd`, `_ink_label`):** everything printed on a poster (WANTED, the name, the stat names and numbers) uses the plain pixel font (PinPixel), solid, in ink, with no rim. WANTED is set at 72 so it clears the photo frame.
- **Checked:** screenshots of the pursuit target select in 8-BIT, 16-BIT and HD at 32:9, and 8-BIT in the cabinet layout.
- **Status:** Accepted
### D-543 — Turbo Run 8-BIT logo: the director's full-size image, shown like logo.png
- **Date:** 2026-11-28
- **Decision (director):** `logo_8.png` is now the same size as `logo.png` (1200x488) and already pixelated; use it at that size without scaling it, the same as `logo.png`.
- **Before:** it was a small image (225x92) drawn through the low-resolution UI of the 8-BIT mode, which stretched its pixels unevenly (225 art pixels over about 292 UI pixels).
- **How (`_logo_rect`):** in 8-BIT the logo is drawn on the TABLE at full resolution, in the same place and at the same size as `logo.png` is in HD. A hidden rect keeps its place in the attract layout and the full-resolution one follows it (position, visibility, blinking). The 16-BIT logo (`logo_16.png`, small) is unchanged.
- **Checked:** screenshots of the attract screen in 8-BIT, cabinet layout and 32:9; gone once the race starts.
- **Status:** Accepted
### D-544 — Turbo Run: the race map is pixelated in 8-BIT and 16-BIT
- **Date:** 2026-11-28
- **Report (director):** the stage map is not pixelated in 16-BIT and 8-BIT.
- **Cause:** the map is drawn on the TABLE itself, outside the UI layer, to reach the screen's edge (D-509); only the UI layer is low-resolution in those modes.
- **Fix (`_pixel_layer`):** the map (1P, and the line between the halves in 2P) draws into a layer of its own at the UI's pixel density: the low resolution in 8-BIT and 16-BIT, shown with hard pixels, and full resolution in HD.
- **Checked:** screenshots in 8-BIT, 16-BIT and HD (cabinet layout), 8-BIT at 32:9, 16-BIT in 2P.
- **Status:** Accepted
### D-545 — Sky Striker: first playable slice (architecture, view, placeholder art)
- **Date:** 2026-11-28
- **Brief (director):** start the third game: a vertical shooter with fighter jets, helicopters, bombers, ground artillery, tanks and ships, inspired by the 19XX games and Aero Fighters; the jet fires by itself and only moves sideways; it lands on a carrier between stages; both flippers held, or a magna save, drops a bomb; main-gun power-ups and plane power-ups (shield, sidekicks); the ground scenery changes between stages; 3D models mixed with sprites, like the racer. Placeholders where needed, models made with Blender. Claude to decide what it can and list what needs confirming.
- **Architecture:** as Tilt Breaker (D-040): `games/shmup/sim.gd` is the rules with no nodes (field 9 x 16 units, events list, deterministic, tested headless with its own autopilot), and `games/shmup/game.gd` draws it in 3D.
- **The view:** a camera straight above the action with an off-centre frustum (`set_frustum`). The play plane maps exactly onto the sim's field, so hit boxes are where things are drawn; everything below it leans away from a point under the bottom of the screen, so the ground, ships and buildings show their sides and slide with real parallax. Ground things (tanks, guns, ships, the carrier, scenery) are drawn 5 units below the jets and scaled up by the same ratio, so they look their sim size. The sun casts real shadows: every aircraft drops one on the ground.
- **Ground:** one plane with a shader (`shaders/ground.gdshader`): sea, desert (dunes, a track) and jungle (canopy, a river), in chunky texels, with a noisy coast where land starts and ends. Scenery models ride on it in rows placed ahead of the view; buildings, rocks and most trees keep to the sides so they never hide or pass for a target. Low clouds drift under the jets.
- **Placeholder art (all to be replaced as the director supplies art):**
  - 20 low-poly, flat-coloured models made by `scripts/tools/gen_shmup_models.py` in Blender (D-038): player jet, enemy fighter, helicopter (spinning rotor), bomber, tank, artillery, gunboat, battleship, land fortress, flying wing, carrier, island, palm, tree, cactus, rock, bunker, hangar, medal, capsule. Turrets and rotors are child nodes the game turns. 367 KB in all. Regenerate with `blender -b --python scripts/tools/gen_shmup_models.py`.
  - Shots, bullets, explosions, rings and clouds are flat quads with shaders (the "sprites" of the brief, until there are painted ones).
  - Sounds are synthesized (D-050 style). There is no music yet.
- **Screens:** portrait play area; on a landscape single screen the DMD and BACKGLASS sit in boxes at the sides, as Tilt Breaker (D-265). Checked in the cabinet layout and at 32:9.
- **Dev options:** `--ss-skip-intro`, `--ss-stage=N`, `--ss-auto` (autopilot), `--ss-god`, `--ss-give=P,K,S,B`, `--ss-boss`, `--ss-clear-at=N`, `--ss-bomb-at=N`, `--ss-over-at=N`, `--ss-difficulty=`. Debug keys: U drops a power-up, C or S wins the stage, F calls the boss.
- **Still hidden** from the picker (D-184 stands) until the director has played it: `scripts\run.ps1 --game=shmup`.
- **Tests:** `test_shmup_sim` (a whole stage on autopilot, power-ups, medals, hits, bombs, landings, game over, difficulty, the loop).
- **Status:** Accepted as a base; everything visible is placeholder

### D-546 — Sky Striker controls: always auto-fire; bomb on both flippers or a magna save
- **Date:** 2026-11-28
- **Decision (director, the brief of D-545):** the jet fires by itself; holding both flippers, or a magna save, drops a bomb.
- **How:** fire is automatic on every cabinet. A magna save (either) drops a bomb at once. Holding both flippers charges one (a dial closes round the jet, a rising tone) and drops it when the dial is full; letting go early cancels at no cost; one hold drops one bomb. The jet can't move while both are held (the two cancel out), which is the price on a 2-button cabinet.
- **Supersedes in D-022:** manual fire on the magna saves (so `operator.cabinet_buttons` plays no part in this game), and the 3 s hold.
- **Claude's choice, to confirm:** the hold is **1.0 s**, not D-022's 3 s. Three seconds standing still under fire is longer than most bullet patterns leave; Tilt Breaker's charge is 0.68 s and Turbo Run's gear hold 0.5 s. One number (`Sim.BOMB_HOLD`).
- **LAUNCH:** still unassigned on a cabinet (D-025). On a single screen (a gamepad's Cross) it drops a bomb, as Tilt Breaker's charge does there (D-264).
- **Status:** Accepted (the magna bomb and auto-fire are the director's); the 1.0 s hold is proposed

### D-547 — Sky Striker rules of the first slice (proposal)
- **Date:** 2026-11-28
- **The jet:** one line near the bottom, sideways only, same feel as Tilt Breaker's ship (9.5 u/s top, quick to start and stop). Its hit box is much smaller than the model (0.34 x 0.44 units against bullets), as shooters do. 3 jets (the operator's balls per game); EASY +2 with slower, sparser bullets; HARD -1 with faster, denser ones (chosen after PRESS START, remembered, as D-182).
- **A hit** costs a jet, one gun level and the wingmen; bullets on screen are cleared, bombs are topped back up to 2, and the next jet is safe for 2.6 s. Extra jets at 50,000, 150,000 and 400,000.
- **Shots hit air and ground targets alike** (no separate ground bombs).
- **Main gun, 5 levels (P):** 2 shots; 3; 2 + 2 angled; 3 + 2 angled (heavier centre); 7 with a wide pair.
- **Plane power-ups:** **S** shield (takes one hit); **K** wingmen (two small jets off the wings that fire too); **B** a bomb (up to 5). A power-up already held scores 2,000 instead.
- **Where they come from:** a flight painted red drops one when all of it is shot down; every bomber drops one. They come in a fixed order (P P S P K B P S) and drift from side to side as they fall, so one that appears far away comes within reach.
- **Medals:** ground targets leave gold medals that fall straight down. Each one caught in a row is worth more (100 up to 10,000); one missed, or a lost jet, starts the chain again.
- **Bomb:** clears every bullet, 12 damage to everything on screen (45 to a boss), 2.2 s safe.
- **Enemies:** fighters (V formations, weaving lines, flights that dive and peel away), helicopters (come down, hover and strafe in bursts), bombers (slow, 30 hits, three-way fans), tanks and artillery (ride the ground, turrets follow the jet; artillery fires big slow shells), gunboats (18 hits, two turrets). Air enemies can be flown into; ground ones can't. Nothing fires from the lowest third of the screen.
- **Stages:** 3 so far, each about a minute of scripted waves and then a boss: **1 Open Sea** (battleship), **2 Desert Coast** (a land fortress on tracks), **3 Jungle River** (a giant flying wing). Bosses hold a line near the top, sway, and cycle three attacks (aimed fans, a wide slow fan, straight streams with gaps), faster below half health; their health shows as a bar at the top of the TABLE. After stage 3 the stages come round again with tougher, faster enemies. The scripts are tables in `sim.gd` (`STAGES`).
- **Status:** Proposal, playable; the director to play and steer

### D-548 — Sky Striker: take-off and landing on the carrier (proposal)
- **Date:** 2026-11-28
- **Decision (director):** the jet lands on a carrier between stages.
- **How:** every stage starts on the deck: the jet runs up, lifts off and the carrier falls away behind. When the boss is down the land ends in a coast and the carrier comes up the screen, off to one side. The player lines the jet up with the deck's centre line as it comes down (it shrinks towards the deck, its shadow closing in). Where it touches down is rated: **PERFECT** (10,000), **GOOD** (5,000), **ROUGH** (1,000), or **WAVED OFF** (off the deck: no bonus; the jet is brought round onto it, never lost). Each bomb left is worth 1,000. Then the next stage's take-off.
- **Why:** it makes the landing a small skill of its own for a jet that only moves sideways, like Turbo Run's perfect start, and never a way to lose a life.
- **Status:** Proposal, playable

### D-549 — Sky Striker: what each screen shows (proposal)
- **Date:** 2026-11-28
- **TABLE:** only what the player can't look away for: bombs (bottom left of the field), spare jets (bottom right), the boss's health (top). Every slot is always drawn, lit or dark (pillar 6). Big messages in the `squadron` title font (STAGE, WARNING, STAGE CLEAR, the landing's rating, GAME OVER). Pick-ups pop their name or points where they were caught.
- **DMD:** the score, and under it the spare jets, bombs, gun level and stage; flashes for power-ups, bombs, warnings and landings. In attract: title, extra-jet scores, top 5.
- **BACKGLASS:** a placeholder (the title and the stage) until there is art.
- **Attract:** the title and PRESS START over the scrolling sea; no demo play yet.
- **Status:** Proposal

### D-550 — Sky Striker back in the menu
- **Date:** 2026-11-28
- **Decision (director):** show Sky Striker in the menu now that there is a playable slice (D-545).
- **How:** "shmup" is out of `Registry.HIDDEN`, so it is back in the picker, the attract loop and the operator menu, between Tilt Breaker and Turbo Run. It has no logo or picker art yet: the picker shows its title in the `squadron` font.
- **Supersedes:** D-184.
- **Status:** Accepted

### D-551 — Sky Striker: a field wider than the screen, the jet higher up
- **Date:** 2026-11-28
- **Decision (director):** the screen shows a 9:16 slice of the play area; the play area is 25 % wider on each side, and the view shifts sideways when the jet nears an edge. The jet sits 10 % of the screen higher.
- **How:** the field is 13.5 x 16 units (`Sim.HALF_W` 6.75) and the screen shows 9 of them (`VIEW_HALF`). `sim.view_x` is the slice's middle: it holds still while the jet is within 2 units of it and follows beyond that, up to 2.25 either way. The jet flies out to ±6.25. Wave scripts are still written for a 9-wide field and spread by 1.5 (`XS`).
- **The camera doesn't move:** its frustum slides sideways (`_set_view`). The whole field is one fixed picture that the screen pans over, so ground targets stay exactly where their hit boxes are and nothing slides against the ground.
- **Fair play:** an enemy outside the slice on screen doesn't fire. Homing missiles only go for what is on screen.
- **The jet's line:** y 4.0 (was 5.6), 75 % of the way down the screen. The line nothing fires from below moved up with it.
- **Status:** Accepted

### D-552 — Sky Striker: boss arenas and landing zones that stay put
- **Date:** 2026-11-28
- **Decision (director):** a carrier limits the scenery. Instead: on reaching a boss the stage enters an area where one kind of scenery repeats seamlessly for as long as the fight lasts, matching the boss (sea, land or air). When the boss is down a landing zone is joined onto that scenery, breaking the loop: a carrier, which doesn't move and stays in place in the water, or a landing strip. The next stage is joined onto the landing zone.
- **Supersedes in D-548:** the coast and the carrier that came up the screen by itself after every boss. The rating of the landing stands.
- **Scenery:** the ground shader takes two terrains and the distance along the route where the second starts (`terrain_a`, `terrain_b`, `edge_d`), so any scenery can follow any other and each goes on for ever until the next edge is set. Sea against land gets a coast and a beach; two kinds of land run into each other in ragged patches.
- **Arenas:** each boss has an `arena`. A "sea" boss is fought over open water; "land" and "air" bosses over the stage's own scenery. At the WARNING the view sets that scenery ahead if it isn't there already (`sim.boss_scenery()`).
- **Zones:** `sim.zone` is `carrier` (the arena is sea) or `strip` (a new `airstrip` model: runway, apron, tower, hangars). The zone is a place on the ground: `zone_s` is the scroll distance at which its landing spot is under the jet. It appears 21 units ahead when the approach starts, and scenery is kept off it.
- **Speed is real now:** `sim.speed` is the jet's speed over the ground. It is 0 on the zone; the take-off run takes it to 7 u/s as the zone falls away behind, and it settles to the stage's cruise. After the boss it rises to 7 for the run home and brakes to a stop exactly on the landing spot.
- **The next stage** takes off from that same zone, from where the jet stopped, and its scenery starts 34 units up the route. So: stage 1 carrier, sea; stage 2 the same carrier, then the desert coast, ending on a desert strip; stage 3 from that strip into the jungle, ending on a jungle strip; then round again from there to the sea.
- **Status:** Accepted

### D-553 — Sky Striker: hit particles, stage speeds and the afterburner
- **Date:** 2026-11-28
- **Decision (director):** use the car crash particle system when planes and the player are hit, with pieces that dissolve in mid air. Stages may scroll at different speeds; a change of speed shows an afterburner flash on the jet.
- **Particles:** `games/shmup/hit_fx.gd` extends Turbo Run's `contact_fx.gd` (D-510): the same spark streaks (its shader), the same flat pieces of bodywork and the same pooled smoke puffs, placed at free points instead of along a road. Pieces take the colours of the model they came off, tumble away from the camera and shrink to nothing over the second half of their life (0.55 to 1 s); they never land.
- **When:** a shot that hits throws a few sparks and a piece (at most 8 times a second per target); anything destroyed throws sparks, pieces and smoke, more for bombers, gunboats and bosses; the player's jet does the same when lost, and sparks when the shield breaks.
- **Speeds:** each stage has a `speed` (sea 2.0, desert 2.6, jungle 2.2 u/s), and a `speed` entry in its waves changes it on the way (sea 2.7 at 31 s; desert 3.3 at 28 s and 2.4 before the boss; jungle 3.0 at 22 s and 2.2 at 48 s). Ground targets ride the ground at whatever it is.
- **Afterburner:** on every change of cruise (and the run home after a boss) the flames grow long and wide for about a second, a ring flashes off the tail, and there is a roar.
- **Status:** Accepted; the speeds themselves are Claude's first guesses

### D-554 — Sky Striker: faster enemy bullets, homing missiles
- **Date:** 2026-11-28
- **Decision (director):** enemy bullets a bit faster; a homing-missile plane power-up.
- **Bullets:** all of them 15 % faster (`BULLET_BOOST`), on every difficulty.
- **Missiles (H, purple capsule):** a pair leaves the wings every 0.85 s. Each picks the nearest target on screen, turns onto it as it gathers speed (7 rad/s, up to 19 u/s), does 4 damage and looks for another target if its own is gone. With nothing to chase it flies straight up. Kept until a jet is lost, like the wingmen; a second H scores 2,000. It is in the drop order after the fourth capsule (P P S P H K B P S).
- **Status:** Accepted; the numbers are Claude's first guesses

### D-555 — Sky Striker: nothing drawn outside the 9:16 slice
- **Date:** 2026-11-28
- **Decision (director):** don't render the game outside the 9:16 area.
- **How:** on a screen wider than the slice (a landscape single screen), the TABLE's HUD layer covers everything beside the slice in a flat dark colour, in every phase.  Everything written on the TABLE (titles, messages, the difficulty menu, GAME OVER) is laid out for the slice and scaled with it, so it stays inside too. The world, enemies and effects that lie beyond the slice (the rest of the wider field, D-551) are hidden until the view pans to them. The DMD and BACKGLASS boxes sit on those dark sides (D-265).
- **Status:** Accepted

### D-556 — Sky Striker: a radar on the TABLE
- **Date:** 2026-11-28
- **Decision (director):** a square, see-through radar at the top left that shows where the enemies are, with a darker line inside it for the camera's view.
- **How:** drawn by the TABLE's HUD at the top left of the slice, under the boss bar's line (210 px square on the 1080-wide slice, scaled with it). It maps the whole field (D-551): a faint green tint and grid, a red dot for each aircraft, an orange square for each ground target, a big red square for the boss, a blue arrow for the jet, and a dark frame round the slice of the field on screen, which slides as the view pans. Enemies still above the top of the field show on its top edge.
- **Status:** Accepted

### D-557 — Sky Striker: the jet 5 % lower, homing missiles a third as often
- **Date:** 2026-11-28
- **Decision (director):** move the jet 5 % of the screen down; homing missiles at a third of their frequency.
- **How:** the jet's line is y 4.8 (was 4.0 in D-551): 80 % of the way down the screen. Everything tied to it moves with it (the line nothing fires from below, where the swooping fighters turn away, the landing spot). A pair of missiles leaves every 2.55 s (was 0.85 s in D-554).
- **Status:** Accepted

### D-558 — Sky Striker: START is a barrel roll in play
- **Date:** 2026-11-28
- **Decision (director):** START is START everywhere except during play. In play it makes the jet do a barrel roll that can't be hurt while it lasts. The roll has a 5 s cooldown. A cyclone icon on the DMD shows when it is ready.
- **How:** outside play START does what it did (PRESS START, confirm the difficulty, skip GAME OVER). In play it rolls the jet: one full turn about its nose in 0.6 s (`ROLL_TIME`, Claude's choice), the way it was moving. For those 0.6 s bullets and aircraft pass through it; it still steers and fires. The next roll is ready 5 s after the last one started (`ROLL_COOLDOWN`); pressing sooner gives the "can't" sound, and a short chime says when it is ready again.
- **DMD:** a small cyclone (an eye with three spiral arms, drawn in dots by the game) in the top left corner, lit cyan when the roll is ready and dark while it recovers; it is always there (pillar 6).
- **Cabinets:** START is one of the cabinet's own buttons, so this is within D-007 as an extra: the game is still fully playable with the flippers alone.
- **Dev:** `--ss-roll-at=N`.
- **Status:** Accepted

### D-559 — Sky Striker: Circle rolls on a single-screen pad
- **Date:** 2026-11-28
- **Decision (director):** bind the barrel roll to Circle.
- **Why it isn't a binding:** on the single-screen pad Circle is BACK (D-260) and START has no button. Binding START to Circle as well would fire both in every menu of every game (cancel and confirm at once).
- **How:** in Sky Striker, during play on the single-screen layout, the BACK action rolls the jet (there is no menu to go back from in play, so the shell passes it to the game). Menus are untouched: Circle still goes back there. On a cabinet layout START is already Circle (D-019). Escape, the keyboard's BACK, rolls too on a single screen; Enter is still START.
- **Status:** Accepted

### D-560 — One gamepad layout for every screen layout
- **Date:** 2026-11-28
- **Decision (director):** every layout shares the same button configuration; where the buttons go is left to Claude.
- **Before:** two. Cabinet layouts (D-019): L1/R1 flippers, L2/R2 magna saves, Cross launch, Circle START, Square exit. Single screen (D-256, D-260): D-pad and stick flippers, L1/R1 magna saves, Cross launch, Circle BACK, the pad's Start button exit, and no START at all.
- **Now, everywhere:** D-pad or left stick = flippers; L1 / R1 = magna saves; Cross = LAUNCH; the pad's Start/Options = START; Circle = BACK; Triangle = EXIT; Share/Back = coin. It is the layout the director's own cabinet settings already had, plus the stick. Keyboard keys are unchanged.
- **Supersedes:** D-019's pad buttons; in D-257 / D-260 the button for EXIT (Triangle now, not the pad's Start; on a single screen it still asks before quitting). `SINGLE_PAD` is the pad's part of `DEFAULT_BINDINGS` (a test holds them together). A cabinet can still remap its own button board (setup, operator menu); those remaps still don't apply to the single-screen pad (D-256).
- **Sky Striker, the same on every layout:** LAUNCH (Cross) drops a bomb everywhere (D-025 kept it free on a cabinet; D-546 made it the bomb on a single screen only), and BACK (Circle) rolls in play everywhere (D-559), as START does.
- **Not changed:** Turbo Run still reads the right trigger itself for its analog accelerator, and Tilt Breaker's own single-screen rules (D-264).
- **Status:** Accepted

### D-561 — START held 3 s opens the game's menu
- **Date:** 2026-11-28
- **Decision (director):** hold START for 3 seconds for the actual start menu.
- **Why:** since D-560 the pad's Start button is the START action (Sky Striker's barrel roll in play, D-558), so it no longer opens the QUIT GAME? menu it used to on a single screen (D-260).
- **How:** in any game, on any layout, START held for 3 s (`START_MENU_SECONDS`) pauses the game and opens that menu (OK / CANCEL; flippers choose, LAUNCH picks, BACK or EXIT cancels). Once per hold. A tap still goes to the game at once, so in Sky Striker the jet rolls when the button goes down. Not while EXIT is held too: START + EXIT for 3 s is still the operator combo. Triangle (EXIT) still opens the same menu at once on a single screen.
- **Status:** Accepted

### D-562 — Sky Striker: the roll is safe for 0.9 s, and the jet blinks
- **Date:** 2026-11-28
- **Decision (director):** 1.5 times the invulnerable time; no blue effect; the jet blinks while it can't be hurt.
- **How:** `ROLL_TIME` 0.9 s (was 0.6 in D-558); the turn takes that long too. The blue ring at the start of a roll is gone. The jet blinks all through the roll, the same blink as after a respawn or a bomb.
- **Status:** Accepted

### D-563 — Sky Striker: a shield bar in place of spare jets
- **Date:** 2026-11-28
- **Decision (director):** no lives: the jet has a shield bar of 3 levels. A hit loses shield and the bar then recovers slowly, but a level lost completely doesn't come back (only pick-ups give it back). All 3 levels gone: the jet is lost. Enemy bullets and crashes take different amounts. Under 25 % of the whole bar the jet trails smoke and flames come from the wings. The jet and the screen shake at every hit.
- **Supersedes in D-547:** 3 jets (and the operator's balls per game for this game), the one-hit shield capsule, extra jets, and a hit costing a gun level and the wingmen.
- **Numbers (Claude's first guesses):** in levels: a ball 0.5, an artillery or boss shell 0.8, flying into an aircraft 1.2. EASY x0.7, HARD x1.3 (it was +2 / -1 jets); bullet speed and fire rate by difficulty as before. Recovery starts 2.5 s after the last hit, at 0.1 level a second. 0.5 s safe (blinking) after each hit.
- **Lost levels:** the bar recovers up to the top of the highest level that still holds something. So a ball on a full bar costs nothing lasting; a crash on a full bar loses the top level for good.
- **Getting one back:** an **S** capsule gives back one lost level, full (2,000 points if nothing is lost and the bar is full). The score bonuses at 50,000 / 150,000 / 400,000 do the same, where they gave a jet.
- **The jet is lost = game over.** There is one jet, so nothing respawns; guns, wingmen and missiles are now kept for the whole game.
- **Low (under 0.75 of 3 levels):** a flame on each wing with dark smoke trailing behind, and the bar turns red.
- **Hit:** screen shake (more for a harder hit), the jet shudders for half a second, sparks and a few pieces; when a level is lost, more pieces, a red ring and SHIELD LEVEL LOST on the DMD.
- **Shown:** TABLE bottom right, three boxes where the spare jets were; DMD bottom left, three bars. A lost level is a dark red empty box.
- **Dev:** `--ss-hurt=N` (N levels of damage 4 s into play).
- **Status:** Accepted

### D-564 — Sky Striker: wing fire and smoke are particles; smoke and turbulence at every hit
- **Date:** 2026-11-28
- **Decision (director):** use particles for the flames and the smoke. Every hit releases some smoke, and the jet turns a few degrees in +X then -X a couple of times quickly, like turbulence.
- **How:** each wing has two `CPUParticles3D` emitters (fire: yellow to red, 0.3 s; smoke: dark, growing, 1 s), in world space so they trail behind. They replace D-563's cone flames and puffs. A hit throws 5 puffs of grey smoke (9 when a level is lost). The jet pitches about its X axis (the wing line): 8 degrees, two swings in 0.5 s, dying away. This replaces D-563's random shudder; the screen shake stays.
- **Status:** Accepted

### D-565 — Sky Striker: the director's songs, with a title ticker
- **Date:** 2026-11-28
- **Decision (director):** two original songs by the director are the gameplay music: played in order from the start of play, Redline Intercept first, then Angels 20 Bandit. When a song starts its title scrolls across the bottom of the screen.
- **How:** each plays once; when it runs out the next starts, and after the last it is the first again (`Audio.music_playing()` is new, to see a song end). The music fades out at GAME OVER. The title screen and the difficulty menu stay silent.
- **Ticker:** NOW PLAYING: and the title, in yellow PinPixel, crossing the TABLE from right to left once, just above the bombs and the shield bar.
- **Files:** M4A to MP3 (beside the originals in the inbox) to OGG, as before.
- **Status:** Accepted

### D-566 — The shooter is called Redline Zero
- **Date:** 2026-11-28
- **Decision (director):** rename Sky Striker to Redline Zero.
- **How:** the title string (`GAME_SHMUP_TITLE`), the setup hints, the GDD, CLAUDE.md, the credits and the code comments. The game's id and folder stay `shmup`, its dev flags stay `--ss-...` and its string keys `SS_...`. Earlier entries in this log keep the old name.
- **Status:** Accepted

### D-567 — Redline Zero: the logo, attract music and a third song
- **Date:** 2026-11-28
- **Decision (director):** track 00 (Redline Zero) is for the attract mode, track 03 (Dark Clouds) joins the gameplay songs, and the game has a logo.
- **Music:** Redline Zero loops on the title screen and through the difficulty menu. In play: Redline Intercept, Angels 20 Bandit, Dark Clouds, round again (D-565).
- **Logo:** on the title screen (in place of the lettered title), on the placeholder backglass, and given to the shell (`logo` in `get_info`) for the picker and loading screen.
- **Not done:** there is no DMD version of the logo (the other games' came from a separate horizontal logo); the DMD still spells the name.
- **Status:** Accepted

### D-568 — Redline Zero: the turbulence after a hit is 30 degrees
- **Date:** 2026-11-28
- **Bug (director):** the X-axis turn when the jet is hit can't be seen.
- **Cause:** D-564's 8 degrees of pitch. The camera looks straight down, so a pitch of 8 degrees shortens the jet's outline by 1 %.
- **Change:** 30 degrees (13 % shorter at the peak, and the nose and tail visibly rise and sink), two swings in 0.7 s, dying away.
- **Status:** Accepted

### D-569 — Redline Zero: a DMD logo from the simple logo
- **Date:** 2026-11-28
- **Decision (director):** try `logo_simple` for the DMD.
- **How:** cropped to the lettering and scaled to the DMD's dots as `prepare_logos.py` does (D-063), with its black background made clear. Shown first in the title screen's DMD cycle and given to the shell (`dmd_logo`) for the picker.
- **Status:** Accepted, as a trial

### D-570 — Redline Zero: the playlist carries on; game over and mission complete music
- **Date:** 2026-11-28
- **Decision (director):** a new game doesn't restart the playlist: it continues from the last track that was playing. New tracks: 04 Flying High, 05 Firewall, a game over track and a mission complete track.
- **Playlist:** five songs now, in order. A new game starts on the song the last game was on, from that song's top (Claude's reading; remembered while the program runs, Redline Intercept after a restart).
- **Mission complete (11 s):** played when a boss goes down, over the flight home and the landing. The next stage then starts the next song in the list (Claude's choice, not resuming the one the boss fight cut off).
- **Game over (50 s):** starts as the jet is lost and is left playing when the game hands back to the shell, until other music starts.
- **Status:** Accepted

### D-571 — Redline Zero: GAME OVER stays until a button is pressed
- **Date:** 2026-11-28
- **Decision (director):** keep the game over screen until a button is pressed.
- **How:** it no longer ends by itself after 7 s. From 2.8 s in, any button (flippers, magna saves, LAUNCH, START, BACK) ends it; a blinking PRESS A BUTTON says so. EXIT leaves as always. The game over music (D-570) plays through meanwhile, once.
- **Note:** an unattended cabinet now stays on GAME OVER and doesn't return to the attract mode.
- **Status:** Accepted

### D-572 — Redline Zero: the director's jet models
- **Date:** 2026-11-28
- **Decision (director):** `hero.glb` is the player's jet; `bandit.glb` (the same model, another skin) is the basic enemy.
- **Preparation:** `scripts/tools/prepare_shmup_jets.py` (Blender, headless). The originals have the nose towards -X, 13,290 triangles and textures up to 4096; the game's copies are centred, nose forward, as long as the placeholders they replace (1.35 and 1.08 units), with 1024 textures, a few MB each, from 13 and 10 MB. The triangle count is kept. The originals stay in the asset inbox, not in the repo.
- **In the game:** `MODEL_OF` puts `hero` where `player` was (the jet and its wingmen) and `bandit` where `fighter` was. A red power-up flight keeps its skin, tinted red. Pieces that fly off a painted model take colours sampled from its skin. The placeholder `player.glb` and `fighter.glb` are still in the folder, unused.
- **Status:** Accepted

### D-573 — Redline Zero: wingmen can be shot down; the mission complete jingle waits for the landing
- **Date:** 2026-11-28
- **Decision (director):** the sidekicks copy the X angle of the hero's plane. If either is hit it is destroyed, each by itself. The music fades out before the mission success track, which started and ended too early.
- **Wingmen:** `sim.kicks` is left and right (`sidekicks` still means either). A bullet or an aircraft that touches one destroys it (the bullet is used up; the aircraft takes 3 damage); the other flies on and still fires. A K capsule brings back whichever is missing (2,000 points only with both there). They are safe while the jet rolls, as it is. They pitch with the jet (D-568's turbulence).
- **Music:** when the boss goes down the song fades out over 3 s. The jingle starts as the landing approach begins, 3.5 s later: its 11 s are the 6 s of the landing and the 5 s of the tally, and the next song starts with the take-off (supersedes D-570's start at the boss's end).
- **Status:** Accepted

### D-574 — Redline Zero: a loop on take-off; no steering on the deck
- **Date:** 2026-11-28
- **Bug (director):** the hero jet clips the carrier. **Cause:** D-572's model has its origin at its middle, 0.18 above its wheels; the placeholder's was at its belly. It stands 0.22 above the deck's surface now.
- **Decision (director):** the player can't move the jet while it is landed. On leaving the carrier the jet does a wide back flip before the player gets control: it rises very close to the camera (about half the screen at the peak) and flips over backwards down to its normal height. No enemies meanwhile.
- **How:** the take-off is 4.8 s (was 2.6): 22 % of it the run along the deck, the rest one full loop: nose up, over on its back at the top, and down again. At the top it is 27 units up, 5 times its size on screen (its wings span half the screen's width). No steering from touch-down to the end of the loop (it used to steer from half way up). Waves only run in play, so nothing spawns; the first wave comes as before, after the loop. The same at every stage and from a landing strip.
- **Status:** Accepted

### D-575 — Redline Zero: the take-off run goes far up the screen before the loop
- **Date:** 2026-11-28
- **Decision (director):** the flip is good, but the plane must move much further up the screen before it starts.
- **How:** during the run the jet goes 7 units up the screen (from three quarters of the way down to about a third), lifting off on the way; the loop starts there and brings it back to its line as it comes down. The take-off is 5.6 s (was 4.8), 1.8 s of it the run.
- **Status:** Accepted

### D-576 — Redline Zero: the take-off and its loop are one motion
- **Date:** 2026-11-28
- **Bug (director):** the plane slows down between the take-off and the loop.
- **Cause:** D-575 eased the run to a stop and D-574 eased the loop in from a standstill.
- **Change:** one flight path (`_takeoff_at`): the jet gathers speed along the deck and keeps that speed; then its nose comes up and round, and its place on the screen and its height are that speed along its nose, added up. So it leaves the deck at full speed and carries it straight into the climb. The run takes it 5.5 units up the screen, the climb further; the drift back to its line is spread over the loop.
- **Status:** Accepted

### D-577 — Redline Zero: the director's second jet models
- **Date:** 2026-11-28
- **Change (director):** a new `hero.glb` with a better texture, turned another way; `bandit.glb` was replaced too, turned the same way.
- **Preparation:** `prepare_shmup_jets.py` now takes each model's nose and top directions (both: nose +Z, top +Y as Blender imports them; D-572's were nose -X, top +Z). The new hero has 816,000 triangles, so the script thins any model over 20,000 to 16,000 (Blender's decimate). Sizes, textures and use in the game as D-572.
- **Status:** Accepted

### D-578 — Redline Zero: a red bandit for the power-up flights
- **Date:** 2026-11-28
- **Decision (director):** `red_bandit.glb` is for the red planes.
- **How:** prepared like the others (D-577). A red flight of fighters (the ones that drop a capsule when shot down whole) uses it in place of D-572's red tint; other kinds of enemy in a red flight are still tinted.
- **Status:** Accepted

### D-579 — Redline Zero: wingmen upright after a roll; the take-off loop is an oval
- **Date:** 2026-11-28
- **Bug (director):** the wingmen look turned 90 degrees. **Cause:** they bank at 0.8 of the jet's own angle, and after a barrel roll (D-558) that angle is a whole turn on, so they sat at 288 degrees. The angle is wrapped now, and during a roll they roll all the way round with the jet.
- **Decision (director):** the jet seems to slow down at the top of the take-off loop; an oval, not a circle.
- **How:** the higher the jet is, the further it travels over the screen (up to 2.6 times at the top), so it sweeps across the top of the loop, where it is biggest, and the nose comes round fastest there.
- **Status:** Accepted

### D-580 — Redline Zero: exhaust plumes; fighters that fly like fighters
- **Date:** 2026-11-28
- **Decision (director):** the jet's plume must come from the thruster (there was a gap), like a real afterburner plume; enemy planes need one too. Enemy movement must be more realistic: planes move the way they point and don't slide sideways without banking a lot; their attacks are more like a dogfight, not waving left and right; hard turns for a corkscrew path are fine.
- **Plumes:** `shaders/plume.gdshader` on a cone whose wide end sits on the nozzle (`NOZZLE`; D-579's cones were centred behind the tail, hence the gap): white-hot at the nozzle, pink to orange along its length, with an afterburner's beads running down it. It keeps its wide end on the nozzle at any length. Enemy fighters have two each.
- **Flying:** `_fly()`: an aircraft turns towards where it wants to go at a limited rate and moves along its nose. `e.turn` is that rate; the view banks a fighter by it (up to 75 degrees in a hard turn).
- **Attacks** (the `line` waves, which wove from side to side; now in turn):
  - **Hunters:** come in from one side, turn onto the jet at up to 1.9 rad/s (so they fly a pursuit curve, leading the jet a little), fire their guns along their own nose when it is within 0.3 rad of the jet, and at 3.6 units break hard away to their side (3.6 rad/s) and leave.
  - **Corkscrews:** straight in for a second, a full hard turn (4.4 rad/s), on again, a full turn the other way; they fire aimed shots as the weavers did.
  - The V flights (straight down) and the swoops (dive, then peel away) were already nose-first; the swoops now bank by their turn too.
- **Take-off loop (D-579):** the oval is 2.3 times as wide at the top as at the bottom and the run 4.6 units, so that the whole of it stays on screen.
- **Status:** Accepted; the turn rates are Claude's first guesses

### D-581 — Redline Zero: the director's attack helicopter, with rotor blades from the game
- **Date:** 2026-11-28
- **Decision (director):** `attack_heli.glb` is the basic helicopter. The model has no rotor blades: they are added separately so that they can be animated.
- **How:** prepared like the jets (nose -X and top +Z in the original; 1.7 long, the placeholder's length). The game adds the main rotor on the mast (`_rotor()`): four dark blades, 1.9 across, and a faint disc for their blur; it spins as the placeholder's rotor did (30 rad/s). No tail rotor (it would be a few pixels).
- **Status:** Accepted

### D-582 — Redline Zero: the director's small gunboat and a reusable turret
- **Date:** 2026-11-28
- **Decision (director):** `small_gunboat.glb` is the gunboat; `turret.glb` is a turret to reuse on boats and land artillery.
- **Preparation:** `prepare_shmup_jets.py` takes options per model: `base` (the origin at the bottom, plus a part of the height: the gunboat sits 12 % of its height in the water), `at` (the origin's place on an axis: the turret turns about its house, not about the middle of gun and house) and `tris`. Both originals have about 700,000 triangles; thinned to 16,000 and 6,000. The gunboat is 2.6 long like its placeholder; the turret 1.0 long, sized where it is mounted.
- **In the game:** `TURRETS` lists, per model, where turrets sit and how big; the gunboat has one on the foredeck (0.62) and one aft (0.5). The turret's mesh is named `turret`, so it is aimed at the jet like the placeholders' were.
- **Not done yet:** the land artillery and the battleship still have their placeholder turrets.
- **Status:** Accepted

### D-583 — Redline Zero: fighters that dive into the fight from above
- **Decision (director):** some enemies dive into the fight from high above, close to the camera, in the top area of the screen, with corkscrew manoeuvres to get onto their engagement path.
- **Date:** 2026-11-28
- **Who:** the hunters (D-580), every other `line` wave. The other flights still come in over the top edge.
- **How:** they appear over the top third of the screen, starting above the camera and coming down past it, so they are first seen very large and close. Each flies one full circle as it drops (2 s, banked hard, nose down), one after the other 0.35 s apart, and comes out of it into its pursuit curve. Until it is down it can't be shot, can't be flown into and doesn't fire (`entering`).
- **Status:** Accepted

### D-584 — Redline Zero: the director's backglass
- **Date:** 2026-11-28
- **Decision (director):** `backglass.png` is the game's backglass art.
- **How:** scaled to 1920x1080 and shown whole on the BACKGLASS in place of the blue placeholder; the logo is part of the art, so the separate logo is gone from it and the stage is lettered along the bottom. Given to the shell too (`backglass` in `get_info`, D-088). One picture, no lit version (the other games have an off/on pair).
- **Status:** Accepted

### D-585 — Redline Zero: blue energy bolts; small red fireballs
- **Date:** 2026-11-28
- **Decision (director):** the hero's bullets are blue energy (white core, blue border) at their present size, shaped like the director's reference: a rounded head and a long tail drawn out to a point. Enemy red bullets are smaller and a different shape (reference: a small fireball).
- **How:** `bullet.gdshader` gets a `shape`: round (as before; shells and missiles), bolt, fireball. Shots: the same 0.16 x 0.8 quad, blue. Enemy bullets: 0.3 x 0.42 (were 0.44 round), red, a round head with a short flickering tail, turned to fly nose first. The thin dark rim of D-545 stays on both, so they read over sea and sand.
- **Rules unchanged:** what a bullet hits is as before; only the picture is smaller.
- **Status:** Accepted

### D-586 — Redline Zero: water with waves, scattering, wakes and splashes
- **Date:** 2026-11-28
- **Decision (director):** a shader for more realistic water, with sub-surface scattering; boats leave a wake (reference photo: a churned white trail astern and a V of bow waves); pieces falling from planes splash the water.
- **Water** (`ground.gdshader`, `sea()`): no longer in chunky texels (the land still is). A moving surface of swell, chop and ripples gives a height and a slope; from them: dark deep water and turquoise shallows, the sky in the slopes, the sun's glitter, foam on breaking crests and along the shore. **Sub-surface scattering is approximated**: green-blue light added in the crests and sunward faces of waves (where a real wave is thin enough for sunlight to come through). It is not the renderer's own SSS, which is for solid things like skin.
- **Wakes:** the game tells the shader where the ships are (up to 8: gunboats, the battleship, the carrier). Each gets churned foam astern that widens and fades, the two arms of the bow wave, and foam along the hull; the foam streams astern.
- **Splashes:** wreckage no longer dissolves in mid air: it falls (faster: 9 u/s2) to the ground 5 units below. On the sea each piece makes a white ring on the water and a puff of spray. On land it just lands. Whether a place is sea goes by the scenery's edge without its ragged coast, so within a few units of a coast it can be wrong.
- **Status:** Accepted

### D-587 — Redline Zero: the dive-in is a wide oval
- **Date:** 2026-11-28
- **Decision (director):** the planes flying in from above take wider oval trajectories.
- **How:** D-583's circle (1.5 units in radius) is an oval 6.6 units wide and 3 high, across the top of the screen, flown in 2.6 s (was 2.0). The fighter still points along its path.
- **Status:** Accepted

### D-588 — Redline Zero: the dive-in is one full turn
- **Date:** 2026-11-28
- **Decision (director):** the bandits flying in from above do one 360 degree turn, not two, in the same space and time.
- **How:** the later fighters of a flight dive for longer (0.35 s each), and turned at the same rate as the first, so they went round more than once. Each now turns at the rate that makes exactly one turn of its own dive, round the same oval (D-587).
- **Status:** Accepted

### D-589 — Redline Zero: stage select
- **Date:** 2026-11-28
- **Decision (director):** add a stage select.
- **How:** a second page of the start menu, after the difficulty: STAGE 1, 2, 3 with each one's scenery under it, chosen with the flippers and LAUNCH like the difficulty (and on the DMD). It starts on stage 1, so LAUNCH twice starts a normal game. BACK returns to the title. All stages are open from the start; a game begun on a later stage starts from nothing (no score, no weapons carried in) and goes on to the next stages as usual.
- **Open (director):** whether later stages should have to be reached first, and whether scores from games begun on a later stage belong in the same high-score table.
- **Status:** Accepted

### D-590 — Redline Zero: three lives; enemies fire more and faster; the jet fires slower
- **Date:** 2026-11-28
- **Decision (director):** the player has three lives; enemy shots are more frequent and a bit faster; the hero's rate of fire is 10 % lower.
- **Lives:** three jets a game (supersedes D-563's one jet). Each has the three-level shield; when a jet is lost the next arrives with a whole shield (weapon one step down, wingmen and missiles gone, as a lost jet always did). The jets in reserve show as small jets above the shield bar. Score bonuses still give back a shield level, not a jet.
- **Enemy fire:** every enemy fires 1.4 times as often (`FIRE_BOOST`); the V flights and swoops, which fired once each, fire again every 3.2 s, and more of them fire (70 %, was 55 %). Bullets are 11 % faster (`BULLET_BOOST` 1.28, was 1.15).
- **Hero:** a shot every 0.122 s (was 0.11).
- **Status:** Accepted; the amounts are Claude's reading of "more" and "a bit"

### D-591 — Redline Zero: wakes and splashes are part of the water
- **Date:** 2026-11-28
- **Decision (director):** the water looks very good, but the wake and the debris impacts are not on its level; improve the water simulation for wakes and splashes.
- **What was wrong:** D-586's wake was flat white painted over the water, and a splash was a flat ring and a smoke sprite laid on top.
- **Now both move the surface** (`disturb()`), so the water's own light, glitter and scattering follow them:
  - **Wake:** the bow wave's arms are raised crests that hug the hull and then spread; waves fan out between them; the water astern is stirred up.
  - **Splash:** the game gives the shader up to 24 splashes (place, age, size). Each is a hollow that rebounds where the piece went in and rings of ripples spreading from it for 1.8 s. Pieces that land together make one bigger splash. The ring and smoke sprites are gone.
- **Foam** (`white_water()`, `lace()`): a texture of bright threads round dark holes. Thick foam is solid; as it thins only the threads are left, so a wake's trail breaks up into lace astern and a splash's patch dissolves. Foam is lit by the slope of the water under it, and the water round it is aerated turquoise.
- **Status:** Accepted

### D-592 — Redline Zero: a shield level for landing; wreckage lands on land too
- **Date:** 2026-11-28
- **Decision (director):** the player gets one shield stock after landing. Debris also impacts land, with effects that suit where it falls.
- **Shield:** on touching down on the carrier at the end of a stage, one lost shield level comes back, full (as an S capsule gives). With none lost, nothing.
- **Debris on land:** desert: a burst of sand and a lower drift of dust; jungle: a puff of earth and a few leaves and twigs thrown up. Sea: the splash (D-591). They stay with the ground as it goes by. The beach counts as its land's kind; which side of a coast a piece is on goes by the straight edge (D-586).
- **Status:** Accepted

### D-593 — Redline Zero: a wake is a trail laid over time
- **Date:** 2026-11-28
- **Decision (director):** the debris is right; the wakes look odd because they are a fixed shape on the water: they should fade over time and be animated. The boss's wake appears from nowhere when the boss arrives.
- **What was wrong:** D-586/D-591 drew a wake as a shape attached to the ship, whole from the first frame.
- **Now:** every 0.32 s a ship leaves a mark at its stern. A mark stays with the water as it goes by (a ship that the water itself carries, like a gunboat, leaves its marks astern at 1.7 u/s), ages, and is gone after 3 s. The shader draws the churned foam along the marks: thick and narrow where it is new, wider, thinned to lace and fading where it is old. So a wake grows out behind a ship that has just arrived (the boss, the carrier), follows the battleship's swaying as a curve, and stays on the water and fades after the ship is sunk.
- **Bow wave:** still attached to the ship (it is the ship that makes it), but it grows over the ship's first 1.5 s, its waves run outwards, and it goes when the ship is sunk.
- **Foam's texture:** rides with its foam, and boils (two patterns fading into each other).
- **Limits:** six ships at once, ten marks each. The stirred-up surface under the trail (D-591) is gone: the trail is foam, not relief; the bow waves and splashes still move the surface.
- **Status:** Accepted

### D-594 — Redline Zero: one line of shots to start; the top gun runs out; fire on the ground
- **Date:** 2026-11-28
- **Decision (director):** the hero starts with a single line of bullets and the first power-up makes it two. The highest level lasts only 10 seconds before it drops to the level below. Debris on sand and grass made no noticeable effect: it should leave patches of burnt debris with smoke; debris in the river should make waves. Land units destroyed leave a small burnt-out crater with smoke and cinders.
- **Gun levels** (still five): 1 one line; 2 two lines; 3 three; 4 three and two angled (the middle one double); 5 seven shots. The old four-shot level is gone to make room. Level 5 lasts `TOP_WEAPON_TIME` = 10 s (its DMD block is yellow and runs down), then POWER DOWN to level 4; a P at level 5 starts the 10 s again (and scores, as before); a P at level 4 gives level 5 back.
- **Debris on land:** a scorched patch on the ground (`scorch.gdshader`, in the land's texels) with charred bits on it and embers that die down, a burst of dust as it lands, then smoke for 3.5 s. Pieces that fall together burn as one patch. The patches stay and go by with the ground.
- **Debris in the jungle's river:** a splash, as at sea (the game works out where the river is as the shader does).
- **Destroyed land units** (tanks, artillery): a crater 1.5 across: burnt out in the middle, a rim of thrown-up earth, soot round it, charred bits, thick smoke for 7 s and cinders rising. Not on water, and not the bosses.
- **Limits:** 18 fires smoke at once; later ones burn without smoke.
- **Status:** Accepted

### D-595 — Redline Zero: ground marks burn in
- **Date:** 2026-11-28
- **Decision (director):** the ground marks should fade in instead of appearing at once.
- **How:** a scorched patch appears over 0.7 s and a crater over 1.1 s, spreading from the middle outwards. (A patch whose fire is renewed by another piece keeps what it has.)
- **Status:** Accepted

### D-596 — The quit menu gives the DMD back
- **Date:** 2026-11-28
- **Problem (director):** in Redline Zero, opening the quit menu and not quitting left QUIT GAME on the DMD for the rest of play.
- **Cause:** the quit menu writes its question on the DMD and never put back what was there. The other games rewrite their DMD as they play, so it did not show; Redline Zero sets its display once at the start of play.
- **Fix (shell):** `Dmd.snapshot()` / `Dmd.restore()`; the quit menu keeps what was showing and puts it back when it is closed without quitting. For every game.
- **Status:** Accepted

### D-597 — Redline Zero: wreckage stays where it lands
- **Date:** 2026-11-28
- **Problem (director):** part of what looked wrong is that the falling pieces vanish when they touch the ground.
- **Now:** on land a piece is not removed: it comes to rest flat where it fell, charred (its own colour, darkened), on its scorched patch (which burns in round it, D-595), and goes by with the ground. The stand-in charred bits of D-594 are gone from debris patches (craters keep theirs). On water a piece still goes under, into its splash.
- **Status:** Accepted

### D-598 — Redline Zero: aircraft go down; bullets leave from the guns; the roll's engine
- **Date:** 2026-11-28
- **Decision (director):** the barrel roll plays the take-off engine sound. Enemy bullets come out of gun tips, not enemy centres. Bombers crash-land, leaving a trail of smoke, with the noise of an engine falling; the same for the hero when defeated: it crashes into the ground with a trail of smoke and flame.
- **Roll:** `ss_takeoff` with the roll's whoosh.
- **Guns** (sim): fighters fire from the nose; helicopters from the chin gun, towards the jet; tanks and artillery from the end of the barrel; the gunboat from its two turrets (where the view mounts them); bombers from a gun in each wing and one in the nose. The bosses already fired from their guns.
- **Going down** (view, `_wreck_fall`): the aircraft's own model, after the explosion that kills it, falls to the ground 5 units below (about 1.2 s), rolling and nosing over, trailing dark smoke and flame; a falling whine (`ss_fall`) plays. Where it comes down: explosions, sparks, wreckage (which lands in its turn), the screen shakes, and a crater on land (D-594) or a great splash on water (D-591). Bombers and the hero's jet; the hero's is a copy of the jet's model, so the next jet arrives as before.
- **Status:** Accepted

### D-599 — Redline Zero: the next jet waits for the crash; a dive siren
- **Date:** 2026-11-28
- **Decision (director):** don't bring in the second jet until the first has crashed completely. The crash sound of the bomber and the hero should be more realistic: like the take-off sound but three times as long and higher, the falling "Stuka" shriek of film aircraft.
- **Sound** (`ss_fall`): the take-off's make-up (a filtered saw and wind noise) at 6.6 s (take-off: 2.2 s): a short rise to 2,300 Hz, then a long fall to 520 Hz with a siren's waver, and a thinner voice a fifth above.
- **Fall:** an aircraft takes `CRASH_TIME` = 3.0 s to reach the ground (was about 1.3), so that the siren is heard falling; it stops with the crash. So 3 s of the 6.6 s are heard.
- **Next jet:** `RESPAWN_DELAY` = crash + 0.6 s = 3.6 s (was 1.3). GAME OVER waits the same.
- **Cockpit alarms (director, added the same day):** while the hero's jet goes down a master alarm sounds with the siren (`ss_alarm`: fast two-tone beeps over a slow rising warning tone), and stops with the crash. The hero only, not the bombers.
- **Open (director):** a fall as long as the whole sound would be 6.6 s without a jet; 3 s is Claude's compromise.
- **Status:** Accepted

### D-600 — Redline Zero ground shader: the sea is drawn from one call site (web freeze)
- **Bug (director):** in the browser (Firefox and Edge) Redline Zero stuck on the loading screen at about 90%.
- **Cause:** the console showed the game started but the warm-up never finished. `ground.gdshader` called `sea()` from five places (`terrain()` branches, the jungle river), and `sea()` holds the wake, trail and splash loops. The browser's shader compiler unrolls them at every call site, so the compile took minutes and froze the page.
- **Fix:** `fragment()` now picks the one terrain the pixel is, and `sea()` is called once (the jungle river returns its depth instead of calling it). Same picture, a fraction of the compiled code.
- **Status:** Accepted

### D-601 — Redline Zero: the going-down sound is the director's jet recording
- **Decision (director):** the synthesized dive siren (D-599) is ridiculous. Use `jet.mp3`, cut its silence, raise its pitch, and vary it a little from drop to drop.
- **Sound:** `assets/audio/sfx/shmup/jet_fall.ogg`: silence cut from both ends, pitch up 4 semitones at the same length (3.1 s, about the 3 s fall). It replaces the synthesized `ss_fall`; it still stops with the crash. The cockpit alarm (D-599) is unchanged.
- **Variation:** each drop plays at a random pitch, 0.94 to 1.08 of that.
- **Code:** `Audio` sets a pool player's pitch back to 1 before each sound, so a varied pitch never leaks into the next sound.
- **Status:** Accepted

### D-602 — Redline Zero: the dive-in is a descending half turn; a dive sound
- **Bug (director):** the jets that dive in turn and slide like helicopters. Review and improve. Also: use the jet recording (D-601) at a lower pitch for jets diving in.
- **Cause:** the dive-in (D-583, D-587, D-588) moved the fighter round an oval at a set angle per second, so its speed changed all the way round (fast along the sides, slow and turning on the spot at the ends), it made a whole circle for no reason, and its speed jumped when the attack began.
- **Fix (supersedes the oval of D-587 and the full turn of D-588):** a diving fighter flies like the others: where its nose points, at its own constant speed (4.6). It comes up the screen high overhead, flying straight, then makes one steady half turn to its side (`DIVE_TURN_TIME` 2.0 s, about 5.9 units wide) while it comes down, and levels out nose down the screen, already at the speed and heading its attack starts with. The later fighters of a flight fly straight for longer (0.35 s each) and make the same turn. Height and nose-down pitch (the view) are as before.
- **Sound:** `ss_dive`: the same recording as `ss_fall`, at 0.64 to 0.74 of its pitch (lower and longer), once for a flight as it starts its dive.
- **Status:** Accepted

### D-603 — Redline Zero: explosions use the director's recording
- **Decision (director):** use `short_explosion.mp3` for explosions, with its pitch and length varied at random.
- **Sound:** the recording (5 s, most of it a quiet tail) is cut to five lengths with a fade-out: 0.8, 1.1 and 1.5 s for the small explosions, 2.2 and 3.0 s for the big ones (`assets/audio/sfx/shmup/boom_*.ogg`), mono and louder (it peaked at -10 dB).
- **Variation:** `_boom(big)` picks one of the cuts and plays it at a random pitch: 0.85 to 1.3 small, 0.7 to 0.95 big (which also stretches or shortens it). The synthesized `ss_boom` and `ss_boom_big` are gone.
- **Status:** Accepted

### D-604 — Redline Zero: the bomb is dropped from a climb, in the middle of the field
- **Decision (director):** the hero's jet climbs high quickly and drops the bomb in the middle of the gameplay area. `bomb.mp3` plays when the explosion starts expanding. `bomb_sprite.png` is the bomb's blast, complemented with shaders and a shock wave.
- **Sequence (sim):** on the bomb, the jet climbs for `BOMB_CLIMB` 0.45 s, the bomb falls for `BOMB_FALL` 0.6 s to the middle of what the screen shows (`view_x`, y -1), and goes off there: only then are the bullets cleared and everything hurt (as before, the whole field). The blast runs 1.0 s, and the jet comes back down during it. The jet can't be hurt from the press until `BOMB_SAFE` after the blast. One bomb at a time. Events: `bomb` (let go), `bomb_blast` (goes off).
- **View:** the jet goes up 19 units (of the camera's 34, so it grows on screen), nose up, afterburner lit; a small dark bomb falls from it to the spot. The blast is the director's 4x4 sprite sheet on a flat quad 30 units across, drawn additively (`bomb_blast.gdshader`: frames fade into each other, a white-hot flash at the start, flicker round the ring). `shockwave.gdshader` bends the picture in a ring that runs out past the screen's edges. Two blue rings of light (the old shader) and a screen shake go with it.
- **Sound:** `bomb.ogg` (the director's recording, silent tail cut) plays at `bomb_blast`; the climb has the afterburner's sound. The synthesized `ss_bomb` is gone.
- **Texture:** `prepare_bomb_sprite.py` multiplies the colour by the alpha onto black and drops the alpha (no data in PNG alpha).
- **Status:** Accepted

### D-605 — Redline Zero: the jet stays up over the bomb's blast until it has swept the screen
- **Decision (director):** the hero's jet must stay flying over the explosion until it sweeps the screen, then go down.
- **Change (amends D-604):** the jet began to come down 0.15 s after the bomb went off. It now holds its height for the whole `BOMB_BLAST` (1.0 s, the sweep), then comes down in `BOMB_DESCEND` 0.6 s. A bomb is 2.65 s in all (was 2.05), and the next can't be dropped before that. The jet can't be hurt until 1.2 s after it is back down.
- **Status:** Accepted

### D-606 — Redline Zero: the jet is drawn over the bomb's blast
- **Bug (director):** the bomb's effect covered the hero's jet; the jet must be on top of it.
- **Cause:** like the other effects, the blast, the shock wave and the rings were drawn without a depth test, over everything.
- **Fix:** the bomb's blast, shock wave and rings are depth tested, so the jet (high above them, D-605) hides them; they are drawn before the jet's flames. The rings use a depth-tested copy of the ring shader made in code.
- **Status:** Accepted

### D-607 — Redline Zero: the stick doesn't steer through the take-off loop either
- **Bug (director):** the player must not control the jet until it finishes the take-off backflip.
- **Cause:** D-574 held the flipper buttons off during take-off, but the analog steer (`axis`: a stick, or touch) was added afterwards and still moved the jet.
- **Fix:** the analog steer is held off wherever the buttons are (the take-off and its loop, standing on the deck). Control starts when the loop ends (`TAKEOFF_TIME`).
- **Also (D-606):** the jet doesn't blink while it is up dropping a bomb, so it is seen over the blast the whole time; it blinks again once it is down, for as long as it can't be hurt.
- **Status:** Accepted

### D-608 — Redline Zero: the director's bomber model
- **Decision (director):** `bomber.glb` is the model for the slower, bigger planes.
- **Change:** the bomber (the slow aircraft with 30 hit points) uses it, as `assets/models/shmup/heavy_bomber.glb` (2.1 long, 2.9 across, the placeholder's length; textures 1024). The generated placeholder `bomber.glb` stays, as for the other replaced models. `prepare_shmup_jets.py` has an `out` option for a model whose name is taken by a placeholder.
- **Not changed:** its hit box (2.3 x 1.6), speed, guns and score.
- **Status:** Accepted

### D-609 — Redline Zero: harder; boss spirals and beams; bomb flash and loop; landing lock; no S for a full shield
- **Decisions (director):** a screen flash when the bomb explodes. The hero's jet turns 360 degrees about its X axis while it rises, before the bomb drops. On landing, control is taken away before the jet is on the ground. No S pick-up when the shield is full: a P. The game is too easy (with four P most enemies are deleted as they spawn): more planes from the sides, more bullets, more enemies that take extra hits. Bosses shoot spirals, and beams after a charge with particles.
- **Bomb:** the TABLE flashes pale blue-white as it goes off (0.85, gone in about 0.3 s; under the HUD). The jet goes once round, nose over tail, during the climb, which is 0.6 s for it (was 0.45).
- **Landing:** steering stops at 80 % of the approach (`LAND_LOCK`, the last 1.2 s of 6), where the jet is about a quarter of its height up. Claude's figure; the landing's grade is still where it is at touch-down.
- **Pick-ups:** when the drop cycle says S and the shield is full (all three levels, charged), the capsule is a P.
- **Harder (Claude's figures, for the director to tune):**
  - Hit points: fighter 3 (was 1), helicopter 9 (5), tank 8 (5), artillery 14 (9), gunboat 26 (18), bomber 45 (30). The bomb's damage is 16 (12), so it still clears everything but bombers and gunboats.
  - From the sides: a "flank" wave, 3 fighters in trail (4 and 5 in later stages) that come in over a side edge and turn onto the jet like the hunters. One arrives every 6.5 s (0.8 s less each stage, never under 3.5), left and right in turn, between the scripted waves until the boss comes.
  - Bullets: every enemy fires 25 % more often (`FIRE_BOOST` 1.75, was 1.4); fighters fire every 2.4 s (3.2) and miss a turn less often; the bomber has five guns (three).
- **Bosses:** two attacks join the three (the cycle is now five). A spiral: two arms of balls (three under half health) laid from its guns as the angle turns 0.37 rad a shot, 44 shots. A beam: it charges for 1.5 s (sparks drawn in to the guns, a swelling light, a thin blinking line down the screen where it will be; a rising sound), then burns for 1.3 s straight down from the guns, 1.0 wide, moving with the boss as it sways; it costs 0.8 of a shield level each time it touches the jet (the usual half second of safety between). `beam.gdshader`; sounds `ss_boss_charge`, `ss_beam` (synthesized).
- **Status:** Accepted

### D-610 — Redline Zero: the director's carrier; landing strip and catapult apart; what stands on its lifts
- **Decision (director):** `carrier.glb` is the hero's carrier. Its landing strip and its magnetic catapults are apart: the jet takes off from a catapult at the bow, lands on the strip aft, then taxis to the catapult for the next stage. It has three lifts, one to port and two to starboard: a helicopter with still rotor blades on the port one, and a copy of the hero's jet on the starboard ones for each spare jet (two at most).
- **Model:** `assets/models/shmup/hero_carrier.glb` (13.8 long, the placeholder's length, about 5.9 wide; `prepare_shmup_jets.py`). Its origin is the foot of the **port** catapult (Claude's choice of the two: the landing strip runs towards it), on the waterline; the deck is 1.0 above it.
- **Sim:** `carrier_x` / `carrier_y` are now the zone's take-off spot. `ZONE_LAND` says where the landing spot is from there: on the carrier 0.55 to the right and 5.1 astern (on the angled strip, past the arrestor wires); on a land strip the same place. The landing is graded at the landing spot (`land_x()`). Once down, the jet taxis for 3.2 s (from 1.2 s to 4.4 s of the 5 s on deck): the deck slides back under it until it stands at the catapult. `deck_yaw`: on the approach the jet turns 17 degrees to line up with the angled strip; taxiing it points along its way, and ahead at the end.
- **View:** the helicopter (the attack helicopter's model, blades still, no blur disc) on the port lift; a hero jet on each starboard lift while there is a spare jet for it (aft lift first). The jet itself flies straight up the screen to land, as before; only its nose turns.
- **Not done:** the taxi is a straight line, not along the painted lines. The placeholder `carrier.glb` stays in the repo.
- **Status:** Accepted

### D-611 — Redline Zero: normal is easier (hard is the old normal); shells; bosses fire from their barrels; fewer attacks for the first boss
- **Decisions (director):** D-609's difficulty on normal is right for HARD but too much for normal. The orange round bullets become the normal bullet sprite at 125 % size, flashing red, orange and white. The stage 1 boss fires from the middle of its turret, not its tip. It has too many attacks: keep some for stage 2.
- **Difficulty:** hard is now D-609's normal in every figure. Two new figures per difficulty: `hp` (the enemies' hit points, not the bosses') and `flank` (how much longer between the flights from the sides). Normal: enemies fire 0.8 as often, bullets 0.9 as fast, 0.7 of the hit points (fighter 2, helicopter 6, tank 6, artillery 10, gunboat 18, bomber 32), a side flight every 9.1 s. Easy: 0.5, 0.75, 0.4, every 13 s, and hits cost 0.7. A hit costs the same on normal and hard (the old hard cost 1.3). Claude's figures.
- **Shells** (artillery, the bosses' slow fan): the fireball sprite, a quarter bigger, nose first, its colour stepping red, orange, white five times a second (`flash` in `bullet.gdshader`). Their hit size is unchanged.
- **Bosses' guns:** each boss has its main turret's place and its barrels' length (`gun`, `reach`; the side turrets `side`, `side_reach`), read off the models. Fans, spirals and the beam leave from the barrels' tips, wherever they point; the streams from the side turrets' tips. The turrets aim from where they stand, and point straight down the screen for the beam. All three bosses done (the battleship's main gun is its aft turret, the one nearest the jet).
- **Attacks** (`attacks` per boss; Claude's split): battleship: aimed fans, side streams, spiral. Fortress: aimed fans, wide slow fan, side streams, beam. Flying wing: all five.
- **Status:** Accepted

### D-612 — Redline Zero: the carrier's strips as the director marked them; half the spiral; side flights; the bomb's roll
- **Decisions (director, with a marked picture of the carrier):** the jet lands on the straight strip aft on the starboard side and takes off from the starboard catapult. The first boss's attacks are extremely difficult: half the spiral's bullets. The patrols of three fighters come and go too quickly: more space between them, and closer to the middle of the play area. Dropping a bomb, the jet does a barrel roll as it goes up, not a back flip.
- **Carrier (amends D-610):** the model's origin is the foot of the starboard catapult. The landing spot is 5.45 astern of it on the straight strip (0.12 to the left); the jet lands straight (no turn of the nose) and taxis straight ahead to the catapult. Lifts and wake moved to match.
- **Spiral:** a shot every 0.17 s (was 0.085), 22 shots (was 44): the same length, half the bullets.
- **Side flights:** 2.2 apart in trail (was 1.1), a little slower (4.4, was 5.0). New path `flank`: each flies to the middle of the field (`FLANK_TO_Y` -1.5) first, and hunts the jet from there.
- **Bomb:** one roll about the nose during the climb, nose up (D-609's loop is gone).
- **Status:** Accepted

### D-613 — Redline Zero: the director's stage 1 boss, with a turret on each red circle and an attack for each kind
- **Decision (director):** `boss1.glb` is the stage 1 boss. Its red circles are where turrets go: `turret.glb` on the small ones, `tri_turret.glb` on the big ones. The top triple turrets fire three big bullets each. The small turrets fire faster small bullets. The bottom triple turret fires long bursts of three bullets, and spins quickly for the spiral attack.
- **Models:** `battleship_boss.glb` (9.0 long, 2.0 wide, the placeholder's length) and `tri_turret.glb` (`prepare_shmup_jets.py`). The model has five circles: three big on the centre line (two at the bow, one aft) and two small, one on each side amidships. Triple turrets at size 1.4, small ones 0.6 (Claude's sizes; the two bow turrets stand 1.0 apart, so their barrels cross each other's houses when they point aft).
- **Sim:** a boss may have `mounts` (where each turret is, its barrels' length and spacing) and then `aims`, one per turret: each follows the jet from where it stands. Its attacks, in turn (replacing D-611's three): **5** a salvo, three shells from each bow turret, one from each barrel, slightly spread, three salvoes; **6** the small turrets, a fast aimed ball each every 0.16 s, 16 times; **7** the aft turret, three balls abreast every 0.11 s in bursts of six, three bursts; **3** the spiral: the aft turret spins at 5 rad/s (faster under half health) and fires one barrel every 0.085 s, 44 shots, so the bullets leave the way it points (the same number as D-612's halved spiral). Hit box, health and the rest are unchanged.
- **View:** `TURRETS` takes a model per mount; turrets of a boss with `aims` turn each on its own.
- **Not done:** the other two bosses keep their placeholder models and D-611's attacks.
- **Status:** Accepted

### D-614 — Redline Zero: the bomb's climb is a wide half circle; later stages harder; more and faster shells
- **Decisions (director):** the jet does a wide semicircle in the barrel roll's plane while it goes up to drop the bomb. Stage 3 is too easy at full P. More big bullets from artillery and cannons, and faster.
- **Bomb (view):** during the climb the jet swings out 3.2 to one side (the side of the screen with more room) and back, as it rises and rolls that way: half a circle seen from behind. It is over its own place again when the bomb drops. The sim's jet does not move (nothing can hurt it then).
- **Stages:** a stage has `tough` (its enemies' hit points, not its boss's) and `rate` (how often everything in it fires). Stage 2: 1.2 and 1.1. Stage 3: 1.6 and 1.3 (on normal: fighter 3, helicopter 10, tank 9, artillery 16, bomber 50). Claude's figures.
- **Shells:** 4.7 fast (were 3.3 to 3.4; `SHELL_SPEED`). Artillery fires two at a time every 1.9 s (was one every 2.8). Tanks and the gunboat's main gun fire shells (were small bullets). The bosses' salvoes and slow fan are as fast. A shell costs 0.8 of a shield level, a small bullet 0.5.
- **Status:** Accepted

### D-615 — Redline Zero: power-ups stay on screen, circling at the bottom
- **Decision (director):** power-ups stay on the screen by doing circles around the bottom area.
- **Change:** a power-up capsule (not a medal) that has drifted down to the bottom of the screen goes round an oval there (3.4 wide, 2.2 high, about the jet's row, a lap every 3.2 s, the way it was drifting) instead of falling off. After 12 s of that it falls away. Claude's figures.
- **Status:** Accepted

### D-616 — Redline Zero: a boss can't be hurt until it is in place
- **Bug (director):** bosses were taking up to 20 % of their health before they were active.
- **Fix:** while a boss is still coming in (`entering`), nothing hurts it: shots and missiles are still stopped by it, and a bomb does nothing to it. It can be hurt from the moment it is in place and starts to move and fire.
- **Status:** Accepted

### D-617 — Redline Zero: the stage 1 boss's bow turrets stand on raised platforms
- **Bug (director):** the turrets at the front of the stage 1 boss were blocked by the bridge. Put them on raised platforms.
- **Fix:** each bow turret stands on a round steel platform built in code: the second one 1.75 up (0.7 above its plinth), so its barrels pass over the bridge's front step (1.5 to 1.7 high); the foremost 2.3 up, so its barrels pass over the second turret. The jet is always astern of them, so the foremost is the higher. Claude's heights.
- **Status:** Accepted

### D-618 — Redline Zero: framed see-through bars; the bomb count is the director's panel
- **Decisions (director):** the energy bars (boss and hero) are to be like Turbo Run's pursuit bar: transparent, with a border and a fill. The bomb count in the corner is in the style of the director's picture, made of separate images cut from it, with its words in the metal blue font of Tilt Breaker.
- **Bars:** `Hud._bar()`: D-492's frame (three rims, 7 px: dark edge, bright steel, darker steel), nothing behind, the fill 0.68 solid. The shield keeps its three cells (blue; pure red when nearly out; a lost cell is dark red inside). The boss's bar goes from yellow to red as before.
- **Bomb panel:** `scripts/tools/prepare_bomb_hud.py` cuts the picture (kept in `scripts/tools/ref/`, which Godot ignores) into `bomb_panel.png` (frame and bomb, the words and pips painted out), `bomb_pip_on.png` and `bomb_pip_off.png`. Drawn bottom left at 0.66 of the picture's size (477 x 199 on the 1080 field), five pips. The words are a label in the `nano` font: BOMB and the count (`SS_BOMB_WORD`); the count is blue like the word, not the picture's orange (Claude's choice: one font was asked for).
- **Status:** Accepted

### D-619 — Redline Zero: the director's second bandit for the fast jets; the director's bomb, glowing blue
- **Decisions (director):** `bandit2.glb` is for faster enemy planes: the ones diving in, or alternated with the first. `bomb.glb` is the bomb pick-up and the bomb that is dropped, with a blue glow shader.
- **Bandit:** the fighters that dive in (D-602) and the flights from the sides (D-612) are `bandit2`; the rest stay the first bandit, and the power-up flights the red one. View only.
- **Bomb:** `energy_bomb.glb` (0.9 long). The B pick-up is the model, lying flat and turning slowly (no letter, no yellow capsule). The dropped bomb is the model too, pointing the way it falls. `bomb_glow.gdshader` is laid over both: additive blue, brightest round the edges, throbbing.
- **Status:** Accepted

### D-620 — Redline Zero: a simpler bomb counter (supersedes D-618's panel)
- **Decision (director, with a new picture):** simplify the bomb counter: the bomb in its frame and one framed plate of pips, no words and no number.
- **Change:** `prepare_bomb_hud.py` now cuts the new picture (it replaces the old one in `scripts/tools/ref/`) into the same three files: the panel with its pips painted out, a lit pip, a dark pip. The picture shows four pips; the game has five bombs, so five are drawn on the empty plate, 100 apart (the picture's are 128 apart). Drawn bottom left at half the picture's size (466 x 194 on the 1080 field). The label, its font and `SS_BOMB_WORD` are gone. D-618's bars stay.
- **Status:** Accepted

### D-621 — Redline Zero: the shield is a bar like the bombs', with the director's sphere as its icon
- **Decision (director, with a picture of a red sphere):** the shield indicator is a similar bar, with the shield pick-up as its icon and three stocks to the left of it, like the bombs in the other bar.
- **Change:** bottom right, mirroring the bomb counter: the bomb panel's plate without the bomb's frame, turned round (`stock_plate.png`), three stocks drawn on it in code (a stock fills from the left as before, since a shield level can be part full; blue, red when nearly out, dark red when lost), and the sphere (`shield_icon.png`, 210 px) over the plate's right end. The spare jets moved up above it. D-618's framed cells for the shield are gone; the boss's bar keeps that style.
- **Open:** the sphere is used as supplied: red, with a P on it. In the game the red P is the weapon pick-up and the shield pick-up is a blue S capsule. The director's call whether it is tinted blue or the pick-ups change to match.
- **Status:** Accepted

### D-622 — Redline Zero: the director's spheres for the P and S pick-ups; the shield bar's icon is the S sphere
- **Decision (director):** `powerup.glb` and `shieldup.glb` are the pick-ups.
- **Change:** the P and S pick-ups are the models (0.85 across, face and letter up, throbbing as before); the coloured capsule and its letter stay for the other kinds (K, H). The bomb is D-619's.
- **Shield bar's icon (closes D-621's open point):** D-621 asked for the shield pick-up as the icon, and that is now the blue S sphere, so the icon is a flat render of it, face on (Claude's reading). The red P picture is not used; it is still in `scripts/tools/ref/`.
- **Status:** Accepted

### D-623 — Redline Zero: the shield's icon is the director's S sphere picture, inside a frame; the homing missiles' pick-up model
- **Decisions (director, with a picture of the blue S sphere):** on the shield bar the pick-up's icon goes inside the frame, as the bomb does on its bar. `missile_pickup.glb` is the homing missiles' pick-up.
- **Shield bar (amends D-621, D-622):** the icon is the director's picture of the S sphere (not D-622's render of the model). It sits in a square frame at the bar's right end. The bomb's picture has no empty frame (the bomb covers it), so `icon_frame.png` is made from its one clean corner, mirrored both ways, with plain dark plate inside.
- **Pick-up:** the H pick-up is the model (0.9 long, its window up, turning slowly like the bomb). Only K keeps the coloured capsule.
- **Status:** Accepted

### D-624 — Redline Zero: smaller bomb and shield indicators; no steering during the bomb
- **Decisions (director):** the bomb and shield indicators are 20 % smaller. The player can't control the jet during the bomb's animation.
- **Change:** both bars are drawn at 0.4 of their pictures' size (was 0.5): the bomb's is 372 x 155 on the 1080 field. The stick does nothing from the moment a bomb is dropped until the jet is back down (`bomb_t` > 0, about 2.8 s); the jet can't be hurt then anyway.
- **Status:** Accepted

### D-625 — Redline Zero: floating pick-ups a quarter smaller
- **Decision (director):** the floating pick-ups are 25 % smaller.
- **Change:** every pick-up is drawn at 0.94 (was 1.25; `PICKUP_SIZE`), medals at 0.98 (was 1.3). What catches them is unchanged.
- **Status:** Accepted

### D-626 — Redline Zero: stage 2 harder; an orange glow on the missiles pick-up; P and S smaller; smaller shield stocks
- **Decisions (director):** stage 2 is too easy with the gun at full power. An orange glow on the homing missiles pick-up. The P and S pick-ups 10 % smaller. The shield bar is awful: smaller blue stocks, with space round them.
- **Stage 2:** `tough` 1.5 (was 1.2), `rate` 1.25 (was 1.1); stage 3 stays 1.6 and 1.3. Claude figures.
- **Pick-ups:** the bomb glow shader takes a tint; the H pick-up has it in orange. P and S are drawn at 0.85 (0.9 of the others).
- **Shield stocks:** 84 x 110 of the plate (were 118 x 164), 122 apart, in the middle of the plate with dark plate all round, clear of the frame and the icon.
- **Status:** Accepted

### D-627 — Redline Zero: bombers fly on ahead; bigger aircraft; parked jets the hero's size; orange missiles message; the metal blue font; the song's name along the top
- **Decisions (director):** bombers slowly fly forward. Every plane is 10 % bigger, the hero included, and bombers 10 % more on top. The jets parked on the carrier are exactly the hero jet's size. The missiles capsule is orange, so its message on the DMD is orange. The metallic blue font for all messages that use the retro font. The song's name scrolls at the top of the screen.
- **Bombers:** the model was the wrong way round (drawn nose up while it drifted down the screen, so it flew backwards). Its nose is fixed in `prepare_shmup_jets.py`, and it now flies the way we do: we catch it up (it comes down to `BOMBER_HOLD_Y` -2.2), then it flies on ahead at 0.45 u/s and leaves by the top (some 13 s later) if it is not shot down. Its guns still fire back at the jet.
- **Sizes (view only; hit boxes unchanged):** fighters and the hero's jet x1.1 (`PLANE_SIZE`), bombers x1.21. Helicopters and the flying wing boss are not changed. The spare jets on the lifts are scaled to what the hero's jet is when it stands on the deck.
- **Colour:** the H pick-up's colour (message, DMD, ring) is orange (was purple).
- **Font (amends D-062 for this game):** all the game writes on the TABLE with a styled font (stage, landing, warnings, attract, difficulty, game over) is in `nano` (`MSG_FONT`); `squadron` stays as its menu entry's font. The floating score and pick-up words over the field stay in PinPixel, coloured (Claude's reading of "messages").
- **Song:** the NOW PLAYING strip is at the very top of the screen, in `nano`.
- **Status:** Accepted

### D-628 — Redline Zero: the director's airfield for landings on land, with parked helicopters and spare jets at the hangars
- **Decision (director):** `airfield.glb` is the stage 2 landing zone. Find its strip. Some helicopters parked on the side, and a jet per life half out of the hangars' doors.
- **The model:** a runway along its long axis, off centre (a tenth of the model's width towards one long side), three hangars in a row on the wider side with their doors to the runway, and an apron with painted bays on the other. In the game it is 28 long (the runway is 2.9 wide, the 1.5 half width a landing is judged by), the runway up the screen, hangars on the left. Its origin (where the jet stands, lands and takes off) is on the centre line abreast of the first hangar, so the other two are ahead on the screen (5.6 and 12.4). It replaces the placeholder strip wherever the game lands on land (the sim's zone `strip`: every stage that is not over the sea).
- **Dressing:** a spare jet stands at each hangar's door, nose to the runway, half inside (nearest hangar first; one for each jet in reserve, as on the carrier, up to three), the hero's size. Two helicopters with still blades stand on the apron across the runway.
- **Status:** Accepted

### D-629 — Redline Zero: the toy jet is the 1UP pick-up and the lives' icon; the airfield fitted to the screen
- **Decision (director):** `toy.glb` stands for the 1UP pick-ups and for the lives on the screen: a three-quarter view for the life icons, nose pointing left and down.
- **Lives' icon:** `life_icon.png`, rendered from the model by `scripts/tools/render_life_icon.py`; one for each jet in reserve, above the shield bar (it replaces the drawn outline).
- **1UP pick-up (new; the game had none):** kind `L`, the model, turning slowly. Picking it up gives a jet back, never more than the three the game starts with. **Claude's rule, for the director to change:** a bomber that is shot down drops one (beside its usual capsule) if a jet has been lost, once a stage.
- **Airfield (amends D-628):** at 28 long its hangars' doors were off the left of the screen. It is now 24 long (the runway 2.5 wide), and on the airfield the view sits 1.0 left of the runway (`STRIP_VIEW`) from late in the approach until after take-off, so the hangars' doors (left) and the helicopters (right) are both on screen; it lands where that view is possible.
- **Status:** Accepted

### D-630 — Redline Zero: the director's sounds for the hero's guns, the missiles and the big guns
- **Decision (director):** `blaster.mp3` for the hero's shots; `shot.mp3` (in the inbox as `shot1.mp3`) for missile shots and big cannon shots.
- **Change:** `blaster.ogg` is `ss_shot` (still every third shot, pitch 0.96 to 1.05). `shot.ogg` is the missiles' launch (pitch 1.1 to 1.25) and every shell fired by an enemy (artillery, tanks, the gunboat's main gun, the bosses' salvoes; pitch 0.72 to 0.86, one sound for a salvo). Small enemy bullets keep their synth blip. Claude's pitches.
- **Status:** Accepted

### D-631 — Redline Zero: when a 1UP drops (supersedes D-629's rule)
- **Decision (director):** never a 1UP with three lives. Missing one life: a 1 in 10 chance. Missing two: 3 in 10.
- **Change:** every capsule the game drops (`_next_drop`: bombers, the power-up flights) may be a 1UP in place of what it would have been, at those odds (`ONEUP_CHANCE`). D-629's once-a-stage bomber rule is gone.
- **Status:** Accepted

### D-632 — Redline Zero: the enemies' blaster; quiet gun sounds; the hero's at one pitch
- **Decisions (director):** `blaster2.mp3` is for the enemies. These sounds play with slight variations in pitch, but not the hero's bullets. All bullet sounds play relatively low.
- **Change:** `blaster2.ogg` replaces the synth blip for the enemies' small bullets (pitch 0.9 to 1.12, at most one every 60 ms). The hero's blaster plays at its own pitch every time (D-630 varied it). Missiles and shells keep a slight variation. The three files are encoded to peak at about -14 dB (the explosions peak near 0).
- **Status:** Accepted

### D-633 — Redline Zero: the director start sound for menu confirmations
- **Decision (director):** `start.mp3` is for menu confirmations.
- **Change:** `confirm.ogg` (1.45 s) plays, in this game only, when the start screen is confirmed, when the difficulty is chosen and when the stage is chosen and play begins. Moving through a menu keeps the shell tick; the shell own menus are not changed.
- **Status:** Accepted

### D-634 — Redline Zero: the director sound for a weapon power down
- **Decision (director):** `powerdown.mp3` is for weapon power downs.
- **Change:** `powerdown.ogg` (1.8 s) plays with the POWER DOWN message when the weapon loses a level over time (the `weapon_down` event), in place of the synth buzz shared with NO BOMBS.
- **Power up (director, the same day):** the same recording played backwards (`powerup.ogg`) is the sound of picking up a P; the other pick-ups keep theirs.
- **Status:** Accepted

### D-635 — Redline Zero: the director alert, three times, is the boss warning
- **Decision (director):** `alert.mp3`, its silence cut, played three times with a short pause between, is the boss alert warning.
- **Change:** `boss_alert.ogg`: the recording has a second of silence in its middle; with that cut it is 0.9 s. Three of them with 0.22 s between (3.4 s in all) replace the synth siren at WARNING.
- **Status:** Accepted

### D-636 — Redline Zero: the director sound for a beam charging
- **Decision (director):** `powerup.mp3` is for charging lasers.
- **Change:** `beam_charge.ogg` (silences cut: 1.5 s, the length of the charge) replaces the synth sound while a boss charges its beam; under half health the charge is shorter and the sound plays that much faster. (The file is not named powerup: `powerup.ogg` is D-634 reversed power down.)
- **Status:** Accepted

### D-637 — Redline Zero: a voice says POWER UP
- **Decision (director):** `power up voice.mp3` plays when a power-up capsule is picked up.
- **Change:** `voice_power_up.ogg` (0.97 s; the recording starts with a second of silence, cut) plays for every P picked up, with D-634 sound, at full power too.
- **Status:** Accepted

### D-638 — Redline Zero: voices for the missiles and the shield
- **Decision (director):** `homing missiles voice.mp3` and `shields up voice.mp3`.
- **Change:** they play when an H and an S capsule are picked up, over the pick-up sound, like D-637 (`VOICES`). `shields up` has a quiet 0.3 s sound, then 0.75 s of silence, then the words; only the words are kept (0.94 s; they run to the very end of the recording). The missiles voice is 1.66 s.
- **Later the same day:** the director replaced `shields up voice.mp3`; the new one starts at once and ends cleanly. `voice_shields_up.ogg` is made from it whole (1.28 s, the silence after it cut).
- **Status:** Accepted

### D-639 — Redline Zero: its messages are in the director metallic blue font (`metal`), not `nano` (corrects D-627)
- **Bug (director):** the texts were still in the retro font, not the brick game font made from `metallic_blue_font.png`.
- **Cause:** D-627 used `nano`, the old pixel font Tilt Breaker had before D-354; `CLAUDE.md` still named it. Tilt Breaker font is `metal`.
- **Fix:** `MSG_FONT` is `metal`. It is a smaller font at the same scale (31 px a unit, 47 before), so the line under a big message is set at 46 px. `CLAUDE.md` corrected.
- **Status:** Accepted

### D-640 — Redline Zero: a voice for the bomb pick-up
- **Decision (director):** `plasma bomb voice.mp3` for the bomb pick-up.
- **Change:** `voice_plasma_bomb.ogg` (1.34 s) plays when a B is picked up, like D-637 and D-638.
- **Status:** Accepted

### D-641 — Turbo Run: a new police radio call
- **Decision (director):** `calling_all_units 2.mp3` replaces the police radio sound.
- **Change:** `calling_all_units.ogg` is made again from it (the same file and sound name, `rc_dispatch`; nothing else changes). It is 8.0 s long, where the first was 1.3 s, with speech all the way through, so nothing is cut.
- **Later the same day (director):** it starts where the voice starts: the first 1.84 s (radio static only) are cut; 6.16 s.
- **Status:** Accepted

### D-642 — Redline Zero: the metallic letters in red; the stage 1 boss's small turrets raised
- **Decisions (director):** change the metallic text's palette so the letters are red. The small turrets of the stage 1 boss can't be seen (are they inside the model?).
- **Font:** `gen_metal_font.py` takes a `hue` for a font: `metal_red` is the metallic sheet with every colour turned 212 degrees (its blues become reds, lifted in brightness, since red reads darker than blue). Redline Zero's `MSG_FONT` is `metal_red`; Tilt Breaker keeps the blue `metal`. Glyphs the sheet lacks fall back to `squadron` (orange), not the blue pixel font.
- **Turrets:** they were half inside the superstructure: their red circles lie in a recess, lower than what is round them. They are bigger (0.85, were 0.6) and stand on posts 0.42 above their circles, like the bow turrets (D-617). The sim's barrel length for them follows (0.6).
- **Status:** Accepted

### D-643 — Redline Zero: the song ticker in the DMD font with its track number; a hit is an explosion; parked rotors turned; one alarm
- **Decisions (director):** NOW PLAYING uses the DMD font and includes the track number. The sound when the player is hit is an explosion. The rotor blades of the landed helicopters are turned 45 degrees. Two alerts play when the hero goes down: the quick two-tone one goes, the alarm stays.
- **Change:** the ticker is a `UI.label` (the DMD's dot font, 36 px, the DMD's orange): "NOW PLAYING: 2 - NAME", the number being the song's place in `SONGS`. A hit the shield takes plays one of the small explosions (`_boom(false)`), not the synth zap. The still rotors of the carrier's and the airfield's helicopters are at 45 degrees (an X over the body). `ss_alarm` keeps only its slow rising siren.
- **Status:** Accepted

### D-644 — Redline Zero: a sign for the barrel roll; the score on the TABLE
- **Decisions (director):** `hurricane.png` shows that the barrel roll is ready: above the bombs' panel, level with the life icons and their size. The score is at the top right in the red metallic font, every figure the same width so it does not flicker.
- **Change:** `roll_icon.png` (the picture at 256 px) is drawn 100 px, at the left, at the jets' height: lit when the roll is ready, a dark shape while it is not (pillar 6). The score is a right-aligned `metal_red` label (scale 2, the font's tabular version) under the song's line and the boss's bar; it shows in play only. The DMD keeps its score.
- **Status:** Accepted

### D-645 — Redline Zero: a smaller roll sign, shaded life icons, red lightning on the roll
- **Decisions (director):** the roll sign looks too big next to the lives. The life icons look very flat: better shading. Red lightning (a shader) on the jet while it barrel rolls.
- **Change:** the roll sign is 74 px (was 100: its picture fills its square, the jets fill about two thirds of theirs). `render_life_icon.py` renders the toy jet lit (Workbench studio light, cavity and curvature shading, a dark outline) where it was unlit. `roll_lightning.gdshader` is laid over the jet's meshes (`material_overlay`) for the roll's 0.9 s: thin forked arcs that jump 14 times a second, with a red glow at the edges. Not during the bomb's own roll.
- **Status:** Accepted

### D-646 — Redline Zero: painted clouds
- **Decision (director):** the clouds are the director's sprites (`cloud1` to `cloud3`), not a new in-engine system (Claude's advice: they match the painted art, cost little and are safe in the browser).
- **Change:** `cloud.gdshader` draws a texture (it was D-545's noise placeholder). Each cloud is one of the three at 768 px, flipped or not, turned up to 0.6 rad either way, 4.5 to 8 wide and 60 to 88 % solid, below the jets as before, with a faint dark copy of itself on the ground as its shadow. One in five is a high one: above the jets (y 3), 9 to 13 wide, 13 to 20 % solid, sliding down 1.3 u/s faster than the ground.
- **Not done:** a tint by stage.
- **Status:** Accepted

### D-647 — Redline Zero: the P and S spheres show their letter
- **Bug (director):** the pick-ups have a letter that tells them apart, and it could not be seen.
- **Cause:** on the two spheres the letter is on the shoulder above the lens. With the lens straight up, the letter was on the far side of the curve, turned away from the camera (which looks from below the field).
- **Fix:** the P and S spheres lean back 0.95 rad (`PICKUP_LEAN`), so the letter faces up with the lens under it. The missiles canister already lies with its window and M up; the bomb has no letter. Dev flag `--ss-drop=P,S,H` floats pick-ups 6 s into play, for looking at them.
- **Status:** Accepted

### D-648 — Redline Zero: lettered pick-ups drawn unlit
- **Bug (director):** the scene's lighting makes the letter on the power-ups hard to see; draw them in albedo or cut the specular highlight.
- **Fix:** the P and S spheres and the missiles canister are drawn unshaded (`_flat_lit`: their own textures, no light and no shine). The canister keeps its orange glow. The bomb (no letter) and the 1UP jet stay lit.
- **Status:** Accepted

### D-649 — Redline Zero: the director's island and tank hull; a pipeline for the remaining models
- **Decisions (director):** better, textured models for all the remaining scenery and enemies (tanks, artillery, bosses), made with ComfyUI and Blender, from the racing game's sprites and the director's pictures. `island.glb` is the target quality for scenery and `tank.glb` (a hull without a turret) for enemy units; tanks use the existing turret.
- **Done:** `isle.glb` (the director's island, 3.4 across) replaces the placeholder island. `tank_hull.glb` (1.15 long) replaces the placeholder tank, with the director's turret on its ring (`TURRETS["tank"]`), aimed like the gunboat's.
- **Pipeline:** `scripts/tools/comfy_hunyuan3d.py <image> <out.glb>`: the shape from ComfyUI's own Hunyuan3D 2.1 nodes (background removed, on white), thinned in Blender (`thin_mesh.py`: voxel rebuild, then decimated to 40,000 faces), then painted by the texture half of the director's saved "Hunyuan3D 2.0 wrapper textured" workflow, turned into the API's format from `/object_info`. Both models are approved (D-035).
- **Why not the saved workflow whole:** its shape model no longer loads (a KeyError in its image encoder), and the 2.1 shape has about 600,000 faces that the workflow's own reducer does not thin: unwrapping that froze ComfyUI (2026-11-29).
- **Status:** Accepted (the generated models are not made yet)

### D-650 — Redline Zero: kamikaze drones and a raider
- **Decisions (director):** two quadcopter drones from one picture: a red one replaces the sidekicks' model; a blue one is a new enemy, small kamikaze units. A new mid-level enemy flies into the screen nose north and fires back from turrets on its body.
- **Rules:** `drone`: 2 hp, 150 points, no gun; a swarm of six from the top (`drones` wave), each turning onto the jet at 1.9 rad/s and 3.7 u/s; one that has passed the jet flies on off the bottom. `raider`: 34 hp, 1,500 points, two medals; it comes up from behind, clear of the jet (it can not be flown into while it passes), holds at y -2.6 for 9 s swaying, its two turrets firing bursts of four back at the jet, then flies on off the top. Drones are in all three stages, raiders in stages 2 and 3. Claude's numbers.
- **Models:** stand-ins (the second bandit, the heavy bomber) until theirs are made; the sidekicks keep their jets until the red drone is.
- **Status:** Accepted

### D-651 — Redline Zero: generated, textured models for the remaining enemies, bosses and scenery
- **Decisions (director):** the anti-aircraft gun, the quadcopter (red for our sidekicks, blue for the kamikaze drones), the stage 3 boss and the raider from his four pictures; everything else that was still a placeholder made to the standard of his island and tank hull. Work on them until satisfied; the director was away, so the choices below are Claude's.
- **Made with D-649's pipeline** (Hunyuan3D 2.1 shape, thinned, painted by the Hunyuan3D 2.0 texture nodes; seed 11 for all), then `prepare_shmup_jets.py` (turned, sized, thinned again, textures at 512 or 1024):
  - from the director's pictures: `turret_aa` (the whole gun turns, on its ring), `drone_red` and `drone_blue` (one model; the blue one has its texture's hues turned 240 degrees), `wing_boss`, `raider_jet`;
  - from the racing game's sprites: `palm_tree`, `tree_oak`, `pine_tree`, `cactus_tall`, `snow_pine`;
  - from Qwen-Image pictures (prompts in `assets/CREDITS.md`): `fortress_boss`, `rocks`, `bunker_post`, `hangar_shed`, `ruin_block`, `ruin_tower`, `ruin_wrecks`, `snow_crag`, `snow_cabin`.
- **Turrets:** the fortress and the wing no longer have turrets in their own mesh; the game mounts the director's turret on them (`TURRETS`): the wing's as before (middle and one on each wing), the fortress's on its tower and in its four corner pits. The fortress's guns in the sim moved to match (`gun` (0, 0), `side` (1.26, 1.26)).
- **Sidekicks:** the red drone, 1.2 size (they were small copies of the jet).
- **New options in the prepare script:** `tone` (lighter or darker), `sat` (greyer), `hue` (turned). The texture nodes return some models much darker than their picture (the fortress and the drone: lightened 1.7) and some too vivid (the rocks and ruins: greyed).
- **Corrected:** the tank hull went in back to front in D-649 (the 6-view helper drew the top view mirrored); its engine grilles are now at the back and the turret ring is where the turret stands.
- **Still placeholders:** the medal and the 1UP capsule.
- **Status:** Accepted (for the director to look at; any model can be made again with another seed or picture)

### D-652 — Redline Zero: painted ground, and three more stages (forest, ruined city, snowy mountains)
- **Decision (director):** a forest level, a city in ruins and a snowy mountains level, using what the racing game has.
- **Ground:** every land now has a tiling ground texture (Qwen-Image, seen from straight above; made to tile by `scripts/tools/prepare_shmup_ground.py`), laid at two sizes and angles so the repeat does not show, and shaded by the drawn features: dunes and the track (desert), the river and clearings (jungle), meadows and a dirt track (forest), an avenue with cross streets, broken up by rubble (city), drifts, blue hollows and bare rock (snow). The chunky texels are gone from the land (the sea is as it was). Sampled with `textureGrad`, the gradients taken outside the branches, so the browser's compiler accepts it (as D-600).
- **Stages 4 to 6:** DEEP FOREST, FALLEN CITY, FROZEN PEAKS: faster, tougher and busier each time (`speed` 2.4 to 2.6, `tough` 1.7 to 1.9, `rate` 1.35 to 1.45), with drones and raiders throughout. Their bosses: the fortress again (800 hp), the wing (950) and a last fortress (1,100), with their attacks in another order.
- **Scenery:** `LAND_PROPS` lists what stands on each land: oaks and pines in the forest (thick), ruined blocks, towers and burnt-out wrecks in the city, snowy pines (from the racing game's sprite), crags and cabins in the snow. A crash throws up grey dust in the city and white in the snow (`DUST`).
- **Not done:** the clouds are the same on every land; no falling snow; the airstrip the jet lands on is the same on every land.
- **Status:** Accepted (for the director to play)

### D-653 — Redline Zero: DMD scenes for the game's events
- **Decision (director):** DMD animations for every event of the game: low-resolution scenes of what is happening, with detailed elements.
- **Scenes** (`games/shmup/dmd_anims.gd`, 21 of them): take-off from the carrier or a runway (with that land's scenery), each pick-up (the capsule taken, then what it gives: three gun streams, the shield closing, missiles away, drones falling in, a bomb on the rack, a spare jet), a medal spinning with its points, the bomb's climb and its blast along the ground, an empty bomb rack, a hit, a shield level bursting, the jet going down in a spin, power down, shield up, the boss warning (its shape coming out of the dark between hazard stripes), the boss's beam, the boss's death (the battleship sinks, the fortress falls in, the wing spins down), a flight shot down, a wingman lost, a big enemy destroyed with its points, the approach, the landing as it was rated (the wire, a long roll, a bounce, a go-round), and game over (the wreck burning at night, a parachute).
- **Sprites:** the jet, carrier, bosses and enemies are dot sprites rendered from the game's own models (`scripts/tools/render_shmup_dmd.py`: Blender renders each 16 times too big, a second pass reduces it to dots, on or off, with dark paint lifted so it shows on a black DMD), in `assets/textures/shmup/dmd/`.
- **Priority** (`PRIORITY`): 0 a hit, a medal, a roll, a kill; 1 pick-ups and losses; 2 bombs, the beam, a shield level; 3 take-off, warning, deaths, landing; 4 game over. A scene cuts in on a lower one, and on an equal one unless both are 0. The status display is back as soon as a scene ends.
- **They replace** the DMD's flashed words for the same events (each scene carries its own words).
- **Dev:** `--ss-dmd=<scene>[:kind]` plays one over and over; `--ss-dmd=sheet` saves four moments of each to `user://dmd_sheet/`.
- **Status:** Accepted (for the director to look at)

## D-654: NEON MAW, the fourth game (a well shooter) — 2026-11-29
- **Context:** The director asked for a fourth game and left every choice to Claude: mechanics, look, scoring, modes. Same buttons, same screens. The name is a working title for the director to confirm.
- **Decision:** `games/well/` (id `well`): a rider on the rim of a neon well; things climb out of it.
- **Controls (2+1):** a flipper steps a lane round the rim (held: it keeps stepping); both flippers together FLIP to the lane opposite (a step made 0.12 s before is undone, so pressing both never drifts); LAUNCH is the DIVE. The gun fires by itself.
- **The dive** is the game's own idea: the rider goes down its lane and back (0.8 s), smashes all in it for double points, takes the cores lying there, and clears rim walkers a lane each side as it surfaces. It needs a full charge (5.5 s; each core gives a tenth).
- **Cores and the multiplier:** a thing shot leaves cores that sink; only a dive takes them. Each raises the multiplier (to x20); 7 s without one drops it by one; a death resets it. So shooting is safe and cheap, diving is where the score is.
- **Enemies** (original names and shapes): crawler, weaver (changes lane), spitter (stops, lines up, spits bolts up the lane), twin (splits into two kids), mine (its blast sets off its neighbours: a chain, each worth more), dart (a warning, then very fast), brute (5 hits). One that reaches the rim walks round it to the rider. Each kind first appears in its own well (`FIRST_WELL`).
- **Wells:** 16 shapes, closed and open, each its own colour; then round again, faster (`pace`). Every fifth has THE WARDEN: plates turn over the lanes, shots break a plate, a dive through the gap wounds the heart; it climbs, and strikes if it gets up.
- **Scoring:** deep shots x1.5, dive kills x2, clear bonus 1,000 x well (doubled if no rider was lost), extra riders at 50,000, 200,000, 500,000 and each 500,000.
- **Modes:** ARCADE (the operator's lives; the ranked table), RUSH (3 minutes, a death costs 6 s), IRON RIDER (one life). The last two keep their own best in the `well` config section and do not enter the high-score table.
- **Look:** a real tube in 3D seen from over its rim, all drawn as light (lines as thin boxes with a dark fill, glow, a lane shader with screen-width lines); things deep down are drawn larger so they stay readable. Painted starfield behind.
- **DMD:** 12 drawn scenes (`games/well/dmd_anims.gd`), with the same priority rule as D-653. **Sounds:** all built by `Synth`. **Music:** played from `assets/audio/music/well/` if the files are there (attract, play_1..3, boss, over); silent until the director makes them.
- **Sim/view:** `sim.gd` is pure rules with an autopilot (`auto_input`) that plays the attract demo and the tests.
- **Dev:** `--nm-skip-intro`, `--nm-auto`, `--nm-god`, `--nm-well=N`, `--nm-mode=`; dev runs save nothing.
- **Status:** Accepted (name, look and balance for the director to judge)

## D-655: Tilt Breaker: either player launches in 2P; three sounds replaced — 2026-11-29
- **Context:** The director: in 2P let any player start by shooting the ball; the ion cannon, the not-enough-energy notice and the enemy explosions need better sounds, maybe Redline Zero's.
- **Launch:** in 2P only the serving player's LAUNCH worked (D-285). Now either does; the one who presses becomes the server and the charge leaves from their own ship. The relaunch lock (D-344) and the alternating serve after a lost charge stay.
- **Ion cannon** (the ship's, the boss's, the ray): a new built burn (crack, heavy saw, hiss) with Redline Zero's big-gun recording (`shot.ogg`) played low over it.
- **Not enough energy:** Redline Zero's power-down recording (`powerdown.ogg`) replaces the two-tone beep.
- **Enemy destroyed:** Redline Zero's explosions (`boom_1..3.ogg`, one at random, pitch varied) replace the built one.
- **Status:** Accepted (for the director to hear)

## D-656: Redline Zero: stage 3 thinned — 2026-11-29
- **Context:** The director: stage 3 has too many planes at once, and with two or three bigger planes on top there is no room to move.
- **Decision:** stage 3's script goes from 33 groups in 60 s to 23 in 68 s. One air group at a time (the paired V, line and heli groups are single now), never two bombers or a bomber and a raider together, 3 to 5 s clear round each big plane, no SPEED pick-up runs through a crowd. Its fire rate drops from 1.3 to 1.15. Toughness and the boss are unchanged.
- **Status:** Accepted (for the director to play)

## D-657: Redline Zero: the bomb wipes the screen — 2026-11-29
- **Context:** The director: the bomb must clear everything on screen, bullets included, except bosses and the bigger planes.
- **Was:** 16 damage to everything (D-609). From stage 2 on, toughness left helicopters, artillery and tanks alive.
- **Decision:** the bomb kills every enemy on screen outright, whatever its hit points. Bosses take the boss damage as before; bombers, raiders and gunboats (`BOMB_SURVIVORS`) take the 16. Bullets were cleared already and still are. Enemies still high up in their dive (not yet in the fight) are untouched, as before.
- **Status:** Accepted

## D-658: Redline Zero: stages 4 to 6 thinned, small fast drones, tougher wingmen, a longer roll — 2026-11-29
- **Context:** The director: after stage 3 there must never be more than two big planes arriving close together (two of the same together is fine); enemy drones half the size and 20% faster; the sidekicks' hit box smaller, three hits before they break, smoke on the last one; the roll's invulnerability twice as long, two flips with the lightning.
- **Stages 4 to 6:** rewritten like stage 3 (D-656). A big plane (bomber, raider) comes alone or as a pair of the same kind at the same moment, one each side; the next big one is 9 s or more later (stage 3 keeps its own spacing, 11 s at least). Other groups are 2 s apart or more, the SPEED runs are out, the fire rate is 0.1 lower in each, and the stages run 72 to 74 s (were 58).
- **Drones:** hit box and model half the size (0.135), speed 4.44 (was 3.7).
- **Wingmen:** hit box half-size 0.16 (was 0.24); three hits (`KICK_HP`), 0.35 s apart at least; a hit throws a few pieces; on its last hit it trails dark smoke. A K capsule brings both back whole (2,000 points only if both were whole).
- **Roll:** 1.8 s (was 0.9), two full turns, the red lightning all through it. Its 5 s cooldown still counts from its start.
- **Status:** Accepted (for the director to play)

## D-659: Redline Zero: the roll throws bullets back; double spirals on hard — 2026-11-29
- **Context:** The director: the barrel roll should reflect enemy bullets towards the enemies; on hard, bosses double their spiral bullets.
- **Roll:** an enemy bullet or shell that comes within 0.75 of the rolling jet becomes one of the jet's own shots (3 damage), aimed at the nearest enemy open to fire, or straight back the way it came if there is none. Shots may now fly down the screen too (their hit test is swept both ways).
- **Hard:** a boss's spiral has twice the arms (2 to 4, 3 to 6 when enraged; the turret bosses' single arm gets a second, opposite). Easy and normal are unchanged.
- **Status:** Accepted (for the director to play)

## D-660: NEON MAW: the director's music — 2026-11-29
- **Decision:** the six songs the director made from the D-654 prompts (`maw/*.m4a`) are in `assets/audio/music/well/`: attract (menus), play_1 to play_3 (a new one every two wells), boss (every fifth well), over (once, and it plays on after the game leaves).
- **Status:** Accepted

## D-661: Redline Zero: 2 s safe after a hit; rolls held by difficulty — 2026-11-29
- **Context:** The director: 2 s of invulnerability after each hit; three cyclones (rolls) on hard, two on normal, one on easy.
- **Hit:** `HIT_SAFE` is 2.0 s (was 0.5): the jet blinks and nothing hurts it. A lost jet's respawn time is unchanged.
- **Rolls:** the jet holds up to 1, 2 or 3 rolls (easy, normal, hard), starting full. Each used one comes back after the 5 s cooldown, one at a time; a roll can't start while another is running. The TABLE shows a sign for each (lit or dark), the DMD a pip under its cyclone.
- **Status:** Accepted (for the director to play)

## D-662: NEON MAW: a boss every tenth well, one song between bosses — 2026-11-29
- **Context:** The director: the songs change far too quickly to enjoy; keep one until the first boss, double the wells before the boss, then the boss song, then play_2.
- **Decision:** THE WARDEN is in every tenth well (was every fifth). play_1 runs through wells 1 to 9, the boss song in well 10, play_2 through 11 to 19, boss, play_3, boss, then play_1 again. A boss well whose shape would be open is a ring instead.
- **Status:** Accepted

## D-663: Redline Zero: big planes wait for each other; drones have half the life — 2026-11-29
- **Context:** The director saw four big planes at once in stage 6 (two bombers, two raiders): the pairs of D-658 were 11 s apart, but bombers that are not shot down stay longer than that. And enemy drones should have half the life.
- **Decision:** the next bomber or raider in a stage's script does not come while one is still on screen: the script's clock stops until they are gone (20 s at most, so a stage can't stall). A pair written for the same moment still comes together. All stages. Drones: 1 hit point (was 2), before the stage's toughness.
- **Status:** Accepted

## D-664: Redline Zero: rolls come back slower on normal and hard — 2026-11-29
- **Context:** The director: with two and three rolls held (D-661), the 5 s cooldown is too short on normal and hard.
- **Decision:** a used roll comes back after 5 s on easy (as before), 8 s on normal, 10 s on hard. Still one at a time.
- **Status:** Accepted (the figures are Claude's; for the director to tune)

## D-665: Redline Zero: bosses drop a P at each third of their life — 2026-11-29
- **Context:** The director: bosses need to release a P for each third of their life lost.
- **Decision:** when a boss falls to two thirds and to one third of its hit points, a P capsule comes from it (kept inside the field). Two a boss: the last third is its end, and the stage is over.
- **Status:** Accepted

## D-666: Browser stalls: the warm-up now reaches Redline Zero and Neon Maw — 2026-11-29
- **Context:** The director: the web version stops constantly when something new is about to appear.
- **Measured** (`scripts/web_spikes.sh`, headless Edge, cold shader cache): Redline Zero compiled about 60 shader programs in its first two minutes of play (bullets, explosions, rings, scorch marks, pick-ups, sparks), each a stall, plus a 0.56 s stall in script when a new kind of enemy first came on.
- **Cause 1 (shell):** the loading screen's warm-up (D-178) puts its copies on the camera's axis. Redline Zero's camera has an off-centre view (`set_frustum` with an offset), so every copy was outside it and never drawn: nothing was compiled. `Camera3D.project_position` is no help: for a frustum camera it leaves out the offset and reads the size as an angle. The copies now go in a grid in the middle of the real view, worked out by hand for a frustum camera.
- **Cause 2 (shell):** a multimesh with no instances yet (bullets, smoke puffs) draws nothing as a copy. Its mesh and material are now also drawn as a plain mesh and as a one-instance multimesh; each loaded spatial shader gets a one-instance multimesh too (instanced draws have variants of their own under fog).
- **Cause 3 (games):** Redline Zero and Neon Maw had no `warmup_nodes()` hook, so what they build only when it happens was first drawn in play. Redline Zero's now makes, through the game's own functions, every enemy and boss (with the red and fast flights), every pick-up, the rolling jet, each land's scenery, and each effect (hit, kill, bomb, beam, scorch, score pop-up). That also fills the cache of each model's paint colours, which was the stall in script (a texture read back from the graphics card). Neon Maw's makes a burst of sparks and a score label.
- **Loading time:** a game may say it has no point or spot lights (`warmup_lights()` false: Redline Zero, Neon Maw); the warm-up then runs 8 frames, not 24, and compiles no light variants it will never use.
- **Result** (same run, after the loading screen): Redline Zero 170 s of play, no frame over 80 ms and one shader compiled (was dozens); Neon Maw none; Tilt Breaker none over 80 ms. Loading is as long as before (Redline Zero about 27 s on a cold cache in this test, almost all of it the browser compiling shaders; a second visit uses the browser's cache).
- **Not done:** Turbo Run still has three stalls in two minutes (2 s just after its loading screen, then 0.1 and 0.2 s): variants of its car shader and of things drawn instanced in fog. The package is 373 MB, which is the wait before the first screen.
- **Tools:** `--log-spikes` now times frames by the clock (the engine caps `delta`, so every stall read as 133 ms). `?no-setup` skips the first-run controls setup. `web_spikes.sh` turns off the browser's throttling of hidden pages (it ran at one frame a second) and uses the graphics card.
- **Status:** Accepted

## D-667: Tilt Breaker: a second song for levels 1–10 and a boss song — 2026-11-29
- **Context:** The director added `bgm2.m4a` (3:02), to play after the first song ends, and `boss.m4a` (3:13) for the boss levels, going back to the level music afterwards.
- **Decision:** levels 1–10 play the first song once through, then the second, then the first again, and so on (`PAIR`). Boss levels (every tenth) loop the boss song. The level after a boss goes back to its own music: after level 10 that is the levels 11–20 song (D-362), after level 20 the pair, starting with the one the boss cut off.
- **Files:** `assets/audio/music/breakout/tilt_breaker_3.ogg`, `tilt_breaker_boss.ogg` (M4A→MP3→OGG Vorbis q5).
- **Status:** Accepted (for the director to hear)

## D-668: Redline Zero: the wingmen's pick-up is the director's canister — 2026-11-29
- **Context:** The director made a model with Hyper3D (three files in the asset inbox: a PBR model, a model with its lighting painted in, an emissive texture) and asked whether it can be the wingmen's pick-up (K).
- **Checked:** a purple glass canister with a drone inside and a winged K on it; 1,974 triangles, 2048 textures. It stands on its end, so from above only its cap would show: it is laid on its back, window up, like the missile canister (D-623).
- **Decision:** K is `drone_pickup.glb`, from the PBR file, drawn in its own colours (D-648) with a faint purple glow (0.45). K's colour for its pop-up, ring and DMD scene is purple now (was green). The capsule with a letter is left for any kind without a model.
- **Not used:** the painted-light model (its picture is in the emission slot, which the flat drawing ignores) and the emissive texture (the PBR file does not use it; the glow does that job).
- **Status:** Accepted (for the director to see)

## D-669: Debug key I: one of each power-up — 2026-11-29
- **Decision (director):** debug key I spawns one of each power-up item.
- **How:** I emits `all_powerups`. Redline Zero drops P, S, K, B, H and L in a row above the jet (no medal: it is a score item). Tilt Breaker drops all eleven capsules in a row across the field, staggered in height. Neon Maw and Turbo Run have no power-up items.
- **Moved:** the input monitor (D-069) was on I; it is on M now. U (the next power-up, one at a time) stays.
- **Status:** Accepted

## D-670: Redline Zero: the drones' rotors turn; the drone pod turns too — 2026-11-29
- **Context:** The director: the new drone pick-up does not turn like the other pods; the drones' rotors (the wingmen's at least) do not move and need a rotor shader.
- **Pod:** K turns slowly and throbs like the bomb, the missiles and the 1UP.
- **Rotors:** `games/shmup/shaders/rotor.gdshader` draws two blades blurred into streaks over a faint disc round a dark hub. A flat quad with it sits over each of the four hubs of the quadcopter (`_drone_rotors`), for the wingmen and the enemy drones alike, the two diagonals turning opposite ways.
- **The model's own blades** were modelled still and showed through the discs. `scripts/tools/cut_drone_blades.py` takes them off `drone_red.glb` and `drone_blue.glb` in place (everything between motor and blade tip round each hub, but for the arm; loose scraps under 30 faces). Run it after `prepare_shmup_jets.py` remakes those two files.
- **Status:** Accepted (for the director to see)

## D-671: Redline Zero: canisters turn on two axes, tanks drive, tracks in the sand — 2026-11-29
- **Decision (director):** the capsule pick-ups rotate in two axes; the small tanks advance and make turns with their turrets on the plane; tanks, and bosses that touch the ground, leave tracks on the sand.
- **Pick-ups:** the canisters (H, K and L) roll about their length as well as turning flat. The bomb turns as before.
- **Tanks:** a tank drives the way its hull points at `TANK_SPEED` (0.7 u/s over the ground), steering up to `TANK_SWING` (0.75 rad) either side of straight down the screen, and away from the field's edge. The three of a group steer together (one `x0`), so they do not run into each other. The turret was already aimed apart from the hull.
- **Tracks:** `track.gdshader`, a strip with two ridged bands, laid behind the hull every 0.3 u on the scenery node, so it slides away and is cleared with it. Only on desert ground. For the tank and the fortress (the one boss on the ground; the battleship is on water).
- **Status:** Accepted (for the director to see)

## D-672: Redline Zero: the hovercraft boss of stage 6; the bomb leaves a crater — 2026-11-29
- **Decision (director):** `hovertank.glb` is the stage 6 boss: a gun in each of its four corner rings and the triple turret in the middle one. It hovers, so it leaves no tracks; a shader shows the snow blown out from under it. Where the hero's bomb goes off it leaves a big round crater with cinders, like the director's picture, animated, with smoke.
- **Boss:** a new kind, `hovertank` (the last of `BOSSES`; stages 2 and 4 keep the fortress). The fortress's strength and attacks, its own size (half 1.3 x 2.15) and turret places. `turret.glb` in the corners, `tri_turret.glb` amidships. Its name on the warning is HOVER FORTRESS: a working name, for the director to settle.
- **Snow:** `snow_spray.gdshader`, a quad under the hull: streaks of powder racing out from its edge. White does not show on snow, so the streaks are edged in the blue-grey of snow in shadow. It is added after the hull's meshes are listed, so it does not flash when the boss is hit (the drones' rotor discs likewise).
- **Crater:** the director's picture (`bomb_crater.png`, no alpha: the black round it is cut away in the shader), 7 across, on the scenery so it slides away. `bomb_crater.gdshader`: the red cracks pulse and cool over 14 s, smoke drifts over it; cinders and smoke puffs rise meanwhile (the burn system of D-594; the cinders are now `_cinders()`). None over sea or river.
- **Status:** Accepted (for the director to see)

## D-673: Redline Zero: a bigger crater; over water the bomb throws up a round wave — 2026-11-29
- **Decision (director):** the crater is 25% bigger (8.75 across; 7 in D-672). Where the bomb hits water it makes a round, tall wave.
- **Boss (director, same day):** the stage 6 hovercraft is 25% bigger too: 5.5 long (4.4 in D-672), with its turrets, their places, its hit box and its snow.
- **Wave:** `bomb_wave.gdshader`, a quad on the water that goes by with it: a foaming crest rolling outwards (17 across in 2.6 s), the dark of its steep face ahead of it and its shadow behind, churned water inside, a boil of foam in the middle at first. Tall at the start, sinking as it spreads. Sea and the jungle river.
- **Status:** Accepted (for the director to see)

## D-674: Redline Zero: 1UPs past three jets; the crater flattens trees — 2026-11-29
- **Context:** The director could not get past two jets in reserve whatever was picked up. That was the rule of D-629 (a 1UP gives a jet back, never more than the game started with).
- **Decision:** a 1UP now always adds a jet, up to `LIVES_MAX` (5: four in reserve on the HUD). Supersedes that part of D-629. The drop odds of D-631 are unchanged: with all three jets no 1UP drops, so in play the extra jets come only from 1UPs picked up while one is still on screen or from the debug key.
- **Decision (director):** the bomb's crater removes the trees it hits: trees, pines, palms and cacti within 0.8 of its radius. Rocks and buildings stay.
- **Status:** Accepted

## D-675: Redline Zero: stages half as long again, quiet before the boss, the airfield's edges — 2026-11-29
- **Context (director):** the levels need to be 50% longer; there should be a stretch without enemies before each boss; the landing strips end very abruptly, sometimes straight into a river.
- **Decision:** the scripts in `STAGES` stay as written; they are played through `Sim.stretched()`: the stretch from 30% to 80% of each script comes round a second time, mirrored left to right, and what followed it moves back, so the boss arrives 1.5 times later (87 to 111 s). A hand-written second half can replace this per stage later.
- **Decision:** the boss comes `BOSS_QUIET` (10 s) after the last wave, and the flights from the sides (D-609) stop for those 10 s too.
- **Decision:** round the airfield lies a ground quad (`strip_skirt.gdshader`): a ragged gravel border, and beyond each end of the runway an overrun of tarmac breaking up into the land.
- **Decision:** the jungle's river bends round the airfield (`strip_gap` in the ground shader, the same sum in `_in_river`): from 16 units before the strip to 16 after, it swings out past the strip's right side. When the strip is placed ahead for a landing the bend eases in over 1.5 s.
- **Status:** Accepted (for the director to see)

## D-676: Redline Zero: the hit flash at half strength — 2026-11-29
- **Decision (director):** the white flash on an enemy that is hit is half as bright (the overlay's alpha 0.3 to 0.15). Its length (0.05 s) is unchanged.
- **Status:** Accepted

## D-677: Redline Zero: a boss sinks as it blows up — 2026-11-29
- **Decision (director):** a boss shot down no longer vanishes at once. Over `SINK_TIME` (3 s), while its explosions go off, a ship or ground boss goes down through the surface, heeling over; one in the air falls away below, nose down. It smokes as it goes, then is removed. It stays where it died (it does not slide off with the ground during the run to the landing).
- **Status:** Accepted (for the director to see)

## D-678: Redline Zero: a slanting wave-off, wider fortress tracks, ground bosses steer — 2026-11-29
- **Decision (director):** a jet too far off the strip when it is committed (`LAND_LOCK`) is no longer put on the deck at the touch-down. Over the last of the approach it flies across to the deck's edge, nose slanted along its way (`WAVE_YAW` at most). It still counts as a missed landing.
- **Decision (director):** the land fortress's tracks are wider: 4.3 across (was 3.5), each band 24% of that (was 9%).
- **Decision (director):** a boss on the ground or the sea no longer slides sideways: its nose follows its way over the ground (its sway across, the scroll along), up to `BOSS_STEER` (0.45 rad). View only: the sim's hit box and gun positions stay square to the screen.
- **Status:** Accepted (for the director to see)

## D-679: Redline Zero: pick-ups carry their name — 2026-11-29
- **Decision (director):** each pick-up has its name under its icon (the `SS_PU_*` strings), in the pick-up's colour with a white edge, moving with it.
- **Status:** Accepted

## D-680: Redline Zero: thrown-back bullets, no medals — 2026-11-29
- **Decision (director):** a bullet thrown back by a roll goes straight back the way it came at twice its own speed, drawn as a solid red ball (`solid` in `bullet.gdshader`). Supersedes D-659's aim at the nearest enemy.
- **Decision (director):** the point pick-ups (medals) are gone: nothing drops them any more. The medal code and its chain stay in the sim, unused.
- **Status:** Accepted

## D-681: Redline Zero: harder enemies in other colours — 2026-11-29
- **Context (director):** use palette variations to make harder versions of normal enemies.
- **Decision (proposal, for the director):** fighters, helicopters, tanks, artillery, drones and gunboats can spawn as a harder kind, painted black and gold: twice the hit points, fires 1.5 times as often, twice the score. Odds per enemy: 0 in stage 1, +10% each stage after, +25% each time round, 60% at most. Red power-up flights are never elite. One tier only; the numbers and the colours are open.
- **Status:** Accepted (numbers and colours for the director to tune)

## D-682: Redline Zero: narrower spread — 2026-11-29
- **Decision (director):** the angled player shots fan out 10% less: 12 to 10.8 degrees (level 4), 10 to 9 and 22 to 19.8 (level 5).
- **Status:** Accepted

## D-683: Redline Zero: the jungle's and the forest's greens muted — 2026-11-29
- **Decision (director):** the jungle and forest ground keep 70% of their colour and 92% of their light (`GREEN_KEPT`, `GREEN_LIGHT` in `ground.gdshader`). The river and the trees standing on the ground are unchanged.
- **Status:** Accepted (the amount for the director to judge)

## D-684: Redline Zero: the bomb's explosion is red — 2026-11-29
- **Decision (director):** the bomb's blast is red: the director's blue sprite sheet is recoloured in `bomb_blast.gdshader` (its strongest channel to red, its white kept), its two rings of light are red, and the screen flash is warm white. The bomb itself, its pick-up and the HUD's bomb icons are still blue.
- **Status:** Accepted

## D-685: Redline Zero: the forest's pines brighter — 2026-11-29
- **Context (director):** the small trees in the forest stage are very dark.
- **Decision:** the pine model's materials are drawn 1.6 times brighter (`PROP_GAIN`, one shared brighter copy of each material). The oaks and the snow pines are unchanged.
- **Status:** Accepted (the amount for the director to judge)

## D-686: Redline Zero: a flying boss crashes and leaves a crater — 2026-11-29
- **Decision (director):** a flying boss shot down no longer just falls away (D-677): over `CRASH_FALL` (2.2 s) it comes down, rolling, onto the ground under it, blows up there and leaves the bomb's crater (D-672), or its wave on water (D-673). Ships and ground bosses still sink as in D-677.
- **Status:** Accepted (for the director to see)

## D-687: Redline Zero: the raider crashes too; the snow crag's pink patches — 2026-11-29
- **Decision (director):** the raider (the black jet that comes up from behind) goes down smoking and crashes when shot down, as the bomber does (D-598), instead of vanishing in its explosion.
- **Decision:** the snow stage's crag had pink patches in its texture (`snow_crag_snow_crag_Image_0.png`, 3712 pixels): they are now the grey of the rock round them. The fix is in the extracted PNG; if the model is prepared again from its source the patches come back and the fix must be redone.
- **Status:** Accepted

## D-688: Redline Zero: the bomb is red; the 1UP's label black — 2026-11-29
- **Decision (director):** the bomb's pictures are red, to go with its explosion (D-684): the HUD's bomb pips, the canister on the HUD's bomb panel (the panel's frame keeps its colours) and the bomb model's textures, all recoloured in place by `scripts/tools/redden_bomb.py` (blue pixels only; white and grey are kept). The glow on the bomb and on its pick-up is red, and the pick-up's label is red (it was yellow).
- **Decision (director):** the 1UP pick-up's label is black with the white edge (its own colour is nearly white).
- **Note:** if the HUD pictures or the bomb model are prepared again from their sources, `redden_bomb.py` must be run again.
- **Status:** Accepted

## D-689: Redline Zero: the bomber dives in nose first — 2026-11-29
- **Context (director):** the bomber, shot down, crashed backwards.
- **Decision:** its model sits tail first in its node, so the wreck's "forward" was its tail and its nose came up as it fell. A bomber's wreck now flies on the way its nose points and pitches nose down (`tail_first` in `_wreck_fall`). The raider and the player's jet are unchanged.
- **Status:** Accepted

## D-690: Shell: the game picker is a sliding row — 2026-11-29
- **Context (director):** the main menu has no room for four games.
- **Decision:** the games' logos are one row in a clipped strip, on every layout: the chosen game in the middle at full size, its neighbours smaller and dim to either side, the rest off the edges. The flippers slide the row one place (it goes round: after the last comes the first). Portrait keeps 700 x 540 for the chosen logo; landscape uses 580 x 410. Supersedes the stacked list (portrait) and the side-by-side row (D-255).
- **Status:** Accepted (for the director to see)

## D-691: Redline Zero: a thrown-back bullet is the bullet it was, colours changed over — 2026-11-29
- **Decision (director):** supersedes D-680's solid red ball. A bullet thrown back by a roll keeps its shape and size (the fireball, or the bigger flashing shell) with its colours changed over: a coloured heart with white round it (`invert` in `bullet.gdshader`). Every kind is thrown back, bosses' and shells included; a thrown-back shell does twice the damage, and a bullet is caught by its edge, not its middle (its radius is added to `ROLL_REFLECT`). Beams are not bullets and are not thrown back.
- **Status:** Accepted

## D-692: Redline Zero: the bomb a deep red — 2026-11-29
- **Context (director):** the red bomb (D-688) came out a washed-out pink/salmon.
- **Decision:** `redden_bomb.py` now makes a deep red (next to none of the green and blue kept), and the HUD's bomb pictures were cut again from the director's source (`prepare_bomb_hud.py`) and recoloured with it. The bomb model's own materials are painted red (`BOMB_PAINT`) and its glow is a deeper red and weaker, so the grey metal no longer shows pink through it. The pick-up's label is unchanged.
- **Status:** Accepted

## D-693: Redline Zero: red shots, light blue bullets — 2026-11-29
- **Decision (director):** the colours change sides. The jet's and the wingmen's shots are red (they were blue); the enemy's bullets are light blue (they were red); the flashing shells blink light blue and dark blue (they were red, orange and white). Thrown-back bullets (D-691) follow: a light blue heart with white round it. The missiles are unchanged.
- **Status:** Accepted

## D-694: Redline Zero: the bomb's blast a solid red — 2026-11-29
- **Context (director):** the red blast (D-684) still looked washed out: salmon and white over the sea.
- **Decision:** the blast is no longer added to the picture. It covers it (`blend_mix`): dark to bright red by the sheet's brightness, a yellow-white heart only where the sheet is white, its alpha from the sheet's brightness. The screen flash with it is weaker and red-tinted (0.6, was 0.85 and near white).
- **Status:** Accepted (for the director to see)

## D-695: Redline Zero: thrown-back bullets faster and red — 2026-11-29
- **Decision (director):** a thrown-back bullet flies at four times the bullet's own speed (was twice, D-680), and is red where the enemy's is blue: a red heart with white round it; a thrown-back shell blinks red and dark red.
- **Status:** Accepted

## D-696: Redline Zero: the bomb's blast is the director's sheet, in red — 2026-11-29
- **Context (director):** the solid red of D-694 lost the sheet's look; the director wants the sheet as painted, only red.
- **Decision:** the sheet's colours are turned, not replaced: its blue channel is the red, and the little red it has (which makes its light blue light and its white white) becomes the green and, less, the blue. Deep blue is deep red, light blue is orange-red, white a warm white, and every gradation of the painting is kept. It still covers the picture by its brightness (D-694) so a bright sea does not wash it out. Supersedes the flat red of D-694.
- **Status:** Accepted (for the director to see)

## D-697: Redline Zero: the stage 2 boss is the director's desert tank — 2026-11-29
- **Decision (director):** stage 2's boss is a new kind, `desert_tank`: the director's `desert_tank.glb` (3.8 long, 4.4 across), its main turret the director's `desert_turret.glb` on the middle ring, and a small turret on each of the four corner rings. The small turrets wear the turret's own skin in digital desert camouflage (`turret_desert_camo.png`, made by `scripts/tools/make_turret_camo.py`). The two smaller rings behind the main turret are left empty.
- **Decision:** the old fortress stays as stage 4's boss (the director named stage 2 only). The desert tank takes the fortress's attacks, tracks (D-671, D-678), steering and DMD pictures. Its name on screen, `SS_BOSS_DESERT_TANK` = "DESERT CRAWLER", is a placeholder for the director.
- **Note:** the turrets stand at the heights measured on the model (rings 0.94, the middle ring's floor 1.05). The camera looks from below the field, so anything placed too high leans up the screen off its ring.
- **Status:** Accepted (for the director to see)

## D-698: Redline Zero: the desert tank fires rockets — 2026-11-29
- **Decision (director):** the desert tank's main turret is not an energy weapon. It fires the director's rocket (`rocket.glb`): fired and forgotten, it flies straight with a trail of smoke, and it can be shot down.
- **Decision:** a rocket is an enemy kind (`rocket`: 2 hit points before the stage's toughness, 100 points), not a bullet, so the jet's shots, missiles and bomb destroy it and flying into it hurts like any collision. Because it is not a bullet, a barrel roll does not throw it back; the jet passes through it while rolling.
- **Decision:** the desert tank's attacks are now: rockets one at a time from each launcher pod in turn, aimed at where the jet is (8 of them); the corner turrets' streams; a salvo of six rockets fanned out, three times; the corner turrets' streams again. The beam and the main turret's energy fans are gone from this boss. The corner turrets still fire energy bullets.
- **Status:** Accepted (for the director to see)

## D-699: Redline Zero: the crater's smoke without straight edges — 2026-11-29
- **Context (director):** the smoke over the bomb's crater showed straight-edged, square patches.
- **Decision:** the fault was the noise's hash in `bomb_crater.gdshader`: with the seed added inside `sin()`, two neighbouring cells did not get the same value for the corner they share, so the noise jumped along cell edges. It is replaced by a hash without a sine. The smoke is also three layers of noise, each turned from the last and bent by a slow swirl, instead of two multiplied.
- **Note:** `bomb_wave.gdshader` has the same kind of hash; no fault has been seen there.
- **Status:** Accepted

## D-700: Redline Zero: the rocket turret turns; thrown-back bullets ease away; DRONES — 2026-11-29
- **Decision (director):** the desert tank's rocket turret turns to the jet (the view only turned meshes named `turret...`; `desert_turret` is now one of them).
- **Decision (director):** a thrown-back bullet's speed is a quarter less (3 times the bullet's own, was 4), and it starts very slowly beside the jet (5% of that) and reaches full speed in 0.45 s, quickening all the way.
- **Decision (director):** the wingmen's pick-up is called DRONES (`SS_PU_K`). The DMD's "WINGMAN LOST" is unchanged.
- **Status:** Accepted

## D-701: Redline Zero: up and down, for a game started with UP held — 2026-11-29
- **Decision (director):** if Redline Zero is started while UP is held on the controller, the jet moves up and down the screen as well as left and right.
- **Decision:** UP is read when the game is picked in the menu (the stick or the D-pad), through a new `CabinetInput.lift_axis()`; it is an extra, not an action, and nothing needs it (D-007). It holds until the game is left. The keyboard has no part in it.
- **Decision:** the jet's place down the screen is the sim's `player_y` (it was the constant `PLAYER_Y`, which is still its line otherwise). It goes from about the screen's middle to just above the HUD, at 7.5 u/s. Only in play: on the approach, on the deck, and for a new jet it goes back to its line. Enemies do not fire from closer than 2.2 below the jet's nose, so flying up does not put it at muzzles it cannot dodge.
- **Dev:** `--ss-vertical` turns it on, `--ss-lift=<-1..1>` holds the stick.
- **Status:** Accepted (limits and speed are proposals)

## D-702: Redline Zero: artillery turrets turn slowly; the gold helicopter keeps its rotor — 2026-11-29
- **Decision (director):** a land artillery turret cannot aim at the jet at once: its guns turn at 1.1 rad/s (about 63 degrees a second), and it fires where they point, not at where the jet is.
- **Fix:** the harder (gold) helicopter showed as a flat gold disc: the tint was put on the rotor's see-through disc too. The rotor is left out of the tint (for the red flights as well).
- **Status:** Accepted (the turning speed is a proposal)

## D-703: Redline Zero: the desert tank's shots leave from its muzzles — 2026-11-29
- **Context (director):** the second boss's rockets and bullets appeared well away from the rocket tubes and the turrets' tips.
- **Cause:** the sim placed them on the ground under the turrets. The view looks down a slope from below the field, so a turret 1 to 2 units up on the hull is seen up to a unit further up the screen than the ground under it. And the hull's steering (D-678) was the view's alone: the sim's muzzles did not turn with it.
- **Decision:** the sim's `_mount()` gives where a point of a ground boss is seen, from its place on the hull, its height, and the hull's steering. A boss's `gun_h` and `side_h` are those heights (desert tank: 1.82 for the pods, 1.14 for the corner turrets' barrels; measured from the models). The steering angle is now the sim's (`steer`); the view reads it. The main turret's aim is taken from the same point.
- **Note:** only the desert tank has heights; the other bosses' muzzles were set by eye and are unchanged.
- **Status:** Accepted

## D-704: Redline Zero: the city's boss: a robot on a tracked base — 2026-11-29
- **Decision (director):** the city stage (5) has its own boss: the director's tracked base (`tank_base_1.glb`), which drives up the stage steering left and right, with the director's robot (`mecha_top.glb`) standing in its ring: two vulcan cannons (quick, small bullets) and a blue laser on its shoulder. One attack is a quick sweep of bullets from left to right, a short pause, and a sweep back.
- **Decision:** it is the boss kind `mecha_tank` (950 hit points, on land; it replaces the second flying wing). Its attacks, in turn: the sweep (13 bullets over 0.85 rad each side of straight down, 0.55 s pause, 13 back; the cannons fire in turn and the robot swings with them); both vulcans at the jet in a burst of 12; the beam, from the shoulder laser, in blue (the other bosses' beams stay red).
- **Decision:** the robot takes time to turn (5 rad/s; `aim_rate`). An attack can hold a boss's aim (`aim_to`, `aim_t`). Its muzzles are placed with `_mount()` (D-703), from the models' measurements. The base's front is taken to be the end away from its radar.
- **Open (director):** its name (`SS_BOSS_MECHA_TANK`, now IRON SENTINEL, a placeholder); its DMD picture is the fortress's; the base's four small domes do nothing.
- **Status:** Accepted (for the director to see)

## D-705: Redline Zero: a voice for the drones' pick-up — 2026-11-29
- **Decision (director):** picking up the drones (K) plays the director's `drones_voice.mp3` (`voice_drones.ogg`), like the other pick-ups' voices (D-637, D-638).
- **Status:** Accepted

## D-706: Redline Zero: the city's boss is blown apart; its laser's charge — 2026-11-29
- **Decision (director):** the city's boss does not sink (D-677): it explodes into pieces and leaves a crater. Kinds listed in `BLOWN_APART` are freed at once, with five bursts of bodywork and sparks over the hull, smoke, and the bomb's crater under it.
- **Decision (director):** the charge of its laser is blue, smaller, and flows from in front of the cannon into its mouth: a second emitter (`_beam_em_blue`), small blue motes starting in a fan ahead of the muzzle and drawn in. The other bosses keep the ring of orange sparks.
- **Status:** Accepted

## D-707: Redline Zero: start at a stage's boss — 2026-11-29
- **Decision (director):** the stage select can start a game directly at the stage's boss.
- **Decision:** with only the flippers and LAUNCH (D-007) it is a third page of the menu, after the difficulty and the stage: FULL STAGE (first, so LAUNCH again plays as before) or BOSS FIGHT, with the boss's name under it. The jet takes off as usual; once it is in play the stage's script jumps to its boss (what `--ss-boss` did). The jet starts with what any new game has: no power-ups are given.
- **Status:** Accepted

## D-708: Redline Zero: a burst of energy where a shot strikes, not a flash — 2026-11-29
- **Decision (director):** enemies no longer flash when the jet's shots hit them. Instead an impact is drawn where the shot struck, after the director's picture: a white heart, a blue splash thrown out to the sides, a spike running back the way the shot came, and drops.
- **Decision:** it is a shader (`shot_impact.gdshader`) on a quad 2.8 across that lasts 0.3 s, each one seeded differently; it replaces the small explosion a hit had. It is drawn over the picture, not added to it (on bright ground the blue was lost). The sparks and pieces that fly off (D-553) and the hit sound stay.
- **Note:** the flash's code is still there (`rec.flash`), unused by shots.
- **Status:** Accepted (size, time and colours are proposals)

## D-709: Redline Zero: the shot's impact is red — 2026-11-29
- **Decision (director):** the burst where a shot strikes (D-708) is red, like the jet's shots: deep red at its edges, a lighter red in its thick, white at its heart.
- **Status:** Accepted

## D-710: Redline Zero: a boss holds its course for the first 5 s — 2026-11-29
- **Context (director):** the battleship came in straight and began to turn the moment the fight started, at once and at full rate, which looked odd.
- **Decision (director):** a boss starts to sway (and so to turn) 5 s into the fight (`BOSS_STRAIGHT`), and eases into it over 2.5 s. It applies to every boss, not only the battleship.
- **Status:** Accepted

## D-711: Redline Zero: a voice with the boss's warning — 2026-11-29
- **Decision (director):** the director's `warningx3.mp3` plays with a boss's warning, cut after its third "warning" (the recording says it four times). It plays together with the alert sound (D-635), which stays.
- **Status:** Accepted

## D-712: Redline Zero: the desert tank drives the way its tracks run — 2026-11-29
- **Context (director):** the desert tank's track wheels ran across the way it drove and across the marks it left on the sand: it was driving sideways.
- **Cause:** D-697 guessed the model's front; it was a quarter turn out.
- **Decision:** the model is prepared again with its tracks along its way (`prepare_shmup_jets.py`: front -X, 4.08 long, which keeps its size). Its rings were measured again: the main turret at its middle, the corner turrets at (+-1.2, +-1.22); its hit box is 1.77 x 2.04 (half sizes); its marks on the sand are 2.9 apart, under its tracks. Which end is its front is still a guess.
- **Status:** Accepted

## D-713: Redline Zero: "eject, eject" when the jet goes down — 2026-11-29
- **Decision (director):** the director's `eject_voice.mp3` plays twice in quick succession when the player's jet is crashing. The word is cut from its recording and put twice in one sound (`voice_eject.ogg`, 1.36 s), played when the jet is shot down.
- **Status:** Accepted

## D-714: Redline Zero: "eject" three times, with the alert — 2026-11-29
- **Decision (director):** when the jet is shot down "eject" is said three times (it was twice, D-713; `voice_eject.ogg` is now 2.04 s), and the alert of a boss's warning (`ss_warning`, D-635) plays with it.
- **Status:** Accepted
- **Addendum (same day):** the jet going down already had an alarm (D-599, a quiet synth tone). The boss warning's alert takes its place, so only one alarm plays; like the old one it stops when the wreck comes down.
- **Addendum 2 (same day, director):** the synth alarm (D-599) is back and the boss's alert is not used here: the jet going down has the synth alarm and "eject" three times.

## D-715: Redline Zero: the canister pick-ups are one plain capsule, by colour — 2026-11-29
- **Context (director):** the missiles', drones' and bomb's pick-ups were too detailed to recognise at the size they are drawn.
- **Decision (director):** all three use the director's `capsule.glb` (blue as made), its texture's hue turned to each pick-up's colour: orange for the missiles (H), purple for the drones (K), red for the bomb (B). The textures are made by `scripts/tools/make_capsule_hues.py`; grey metal is unchanged by it.
- **Decision:** the capsule lies flat with its emblem up and turns slowly; it no longer rolls about its length (the emblem would turn away) and has no glow laid over it. The old models (`missile_pickup`, `drone_pickup`) are unused but kept; the bomb's model is still the bomb that is dropped and the HUD's icon.
- **Status:** Accepted

## D-716: Redline Zero: the desert tank's marks lie under its tracks — 2026-11-29
- **Context (director):** after D-712 the marks on the sand were closer together than the tank's tracks.
- **Cause:** `TRACK_WIDTH` is the whole strip's width, from one mark's outer edge to the other's; D-712 gave it the distance between the tracks' middles.
- **Decision:** 3.85 (was 2.9): the tracks' outer edges, measured on the model.
- **Status:** Accepted

## D-717: Redline Zero: less time safe after a hit; the jet's missiles are the rocket, in white — 2026-11-29
- **Decision (director):** the jet is safe for a quarter less time after a hit: 1.5 s (`HIT_SAFE`, was 2). The time safe for a new jet and after a bomb is unchanged.
- **Decision (director):** the jet's homing missiles use the rocket's model (the desert tank's, D-698) with a white texture (`rocket_white.png`, made by `scripts/tools/make_rocket_white.py`: the model's texture with its colour taken out, lifted towards white), at 0.8 of the boss's size. They were flat drawn darts. Their smoke is unchanged.
- **Status:** Accepted

## D-718: Redline Zero: the DMD's scenes brought up to date — 2026-11-29
- **Context (director):** do any animations need updating? All of `dmd_anims.gd` was read against what has changed since D-653.
- **Changed:** the bomb's blast is red, and the bomb itself (D-684, D-688; they were blue); the jet's fire is red and white (D-693; it was yellow) in the power up, power down and flight-down scenes; a boss's beam is red, the robot's blue (D-704; all were blue); the desert tank, the robot on its base and the hovercraft have their own dot sprites (`render_shmup_dmd.py`, which can now stand one model on another and render only named sprites; the first two wore the fortress's, the hovercraft the battleship's, and it was drawn in the air); the robot's boss is blown apart in its last scene (D-706), not let down.
- **Left as they are:** the medal's scene (no longer played: D-680 took the point pick-ups out); "WINGMAN LOST" (for the director: DRONE LOST?); the pick-up's capsule (a disc with its letter).
- **Status:** Accepted

## D-719: Redline Zero: its own loading screen — 2026-11-29
- **Context (director):** the game needs a good loading screen (it had the plain one: a pinball bouncing).
- **Decision:** like Turbo Run's (D-240), a little scene in dots, on the DMD and as a big dot panel on the TABLE under the game's logo: the jet rides over the sea past drifting clouds; three bandits come in from the right one after the other, its red fire reaches each, and it blows up; then again (6 s). The jet and the bandits are the DMD's own sprites of the game's models (D-653). Progress is a flight home: a dashed route that lights up, a little jet flying along it, the carrier at its end.
- **Status:** Accepted (a proposal for the director to see)

## D-720: Redline Zero: the river comes in from the side — 2026-11-29
- **Context (director):** the jungle's river began right at the desert's edge, cut off.
- **Decision (director):** it starts off the screen and turns north. A little way into the jungle (7 units past its edge) the river comes in from off the left and curves round to its course; before the jungle ends it curves away off the right the same way. The curve is a hyperbola in the ground's shader (`river_span`: where the jungle begins and ends), its width measured across it; `_in_river()` in the game is the same curve, so wrecks and craters still know water from land.
- **Status:** Accepted

## D-721: Redline Zero: faster enemy bullets; a harder stage 4 boss — 2026-11-29
- **Decision (director):** every enemy bullet is 5 % faster, and 2 % faster again for each stage before the one being played (stage 1: x1.05; stage 6: x1.05 x 1.10). A game started at a later stage has that stage's speed.
- **Decision:** the stage 4 boss (the fortress) was too easy (director): 1000 hit points (was 800), and the spiral joins its attacks, twice a round. The numbers are a proposal.
- **Status:** Accepted

## D-722: Redline Zero on one screen: the DMD over the top of the play area, no BACKGLASS — 2026-11-29
- **Decision (director):** on a landscape single screen the DMD is drawn at the top of the play area, 70 % of its width, centred, 75 % solid; the BACKGLASS is not drawn at all. What the game shows at the top (the boss's bar, the radar, the score, the song's title) moves down clear of it.
- **Decision:** it is an option of the side-panel layout (`Screens.want_dmd_over_play(true)`; D-265), which only Redline Zero asks for: Tilt Breaker and the others keep the DMD and the BACKGLASS in the panels beside the play area. `Screens.dmd_over_px()` tells the game how much of its top is covered, in px of a 1080-wide play area. The spaces beside the play area are empty. A portrait single screen and the cabinet's three screens are unchanged.
- **Status:** Accepted

## D-723: the DMD over the play area is see-through — 2026-11-29
- **Context (director):** the DMD over Redline Zero's play area (D-722) was solid: its shader writes its own alpha, so the 75 % set on its box did nothing.
- **Decision:** `dmd_dots.gdshader` has `solid`: how solid the panel is where no dot is lit. Lit dots stay fully solid, so the figures do not fade with the panel. D-722's layout sets it to 0.75; everywhere else it is 1.
- **Status:** Accepted

## D-724: Redline Zero: the alarm sounds while the jet smokes — 2026-11-29
- **Decision (director):** while the jet's wings burn and smoke (its shield nearly gone, D-563), the cockpit's alarm (the crash's synth alarm, D-599) plays over and over, until it crashes or wins a shield back. It stops at once then; the crash starts its own alarm and the EJECT voice as before.
- **Status:** Accepted

## D-725: Redline Zero: brighter rocks — 2026-11-29
- **Context (director):** the group of three rocks (at sea, and in the desert, jungle and forest) was too dark, nearly black-brown.
- **Decision:** its colour is raised 1.9 times, the way the pines were (D-685). The figure is a proposal.
- **Status:** Accepted

## D-726: Redline Zero: brighter models; a destroyed boss is carried down the screen — 2026-11-29
- **Context (director):** many models are lit too dark (enemy jets, stealth bombers, helicopters, turrets). And a destroyed boss stopped moving but kept its place on the screen while the ground ran on under it.
- **Decision:** the scene's light is raised for everything lit: ambient 0.95 (was 0.6), the sun 1.05 (was 0.9). The rocks' own gain (D-725) comes down to 1.5 with it. Figures are a proposal.
- **Decision (director):** a destroyed boss moves down the screen with the ground from the moment it dies, while it sinks; one from the air comes down onto the ground as it runs by, and its crater is left there.
- **Status:** Accepted

## D-727: Redline Zero: a strip of lights marks the perfect landing — 2026-11-29
- **Decision (director):** a strip of lights on the deck (the carrier's and the airstrip's) shows where a perfect landing is; they light up one after the other.
- **Decision:** nine green lights along the line of the landing spot, from astern up to it, shown during the approach only; a run of light goes up them towards the spot, about one pass every 0.85 s. Count, spacing, colour and speed are a proposal.
- **Status:** Accepted

## D-728: Redline Zero: the bomber dives in from high up — 2026-11-30
- **Decision (director):** the stealth bomber is first seen half way up the screen, high above (big, nose down), and dives quickly (1.1 s) to its place three quarters of the way up the screen (`BOMBER_HOLD_Y` -4.0; was -2.2, coming down from the top edge). Out of the fight while it dives, like the diving fighters (D-583). Then it flies slowly on ahead as before (D-627).
- **Note:** "75 %" is read as three quarters up from the bottom; from the top it would be on the jet.
- **Status:** Accepted

## D-729: Redline Zero on one landscape screen: the whole field, no radar — 2026-11-30
- **Decision (director):** on a landscape single screen the play area covers the whole width of the field (13.5 x 16), not the 9-wide slice that follows the jet, and the radar is gone (everything is on screen). The sim's `view_half` is the field's half width then, so the view does not pan and enemies anywhere across it are "on screen" (they fire). The HUD keeps its size and goes to the wider field's corners; the DMD over it (D-722) is 70 % of this wider area.
- **Unchanged:** the cabinet and a portrait screen: the 9:16 slice and the radar.
- **Status:** Accepted

## D-730: Redline Zero on one screen: the DMD at the bottom, between the HUD's panels — 2026-11-30
- **Decision (director, from a marked-up picture):** on a landscape single screen the DMD lies at the bottom middle of the play area, between the bombs' panel and the shield's (38.5 % of the play area's width, a small gap to the bottom edge), and is more see-through: 40 % solid where no dot is lit (was 75 %). Supersedes D-722's place at the top; the boss's bar, the score and the song's title are back at the top.
- **Status:** Accepted

## D-731: Redline Zero: the stage 4 boss is the director's gunship — 2026-11-30
- **Context (director):** `heliboss.glb`, a helicopter with room for a small turret on each wing and no rotor (to be drawn by a shader), replaces one of the repeated bosses.
- **Decision:** it replaces the second fortress (stage 4, the forest): the last boss left from D-652's repeats, and the one the director found too easy. Kind `heli_boss`, an air boss over the forest, nose towards the jet (the other bosses travel our way): 1000 hit points and the fortress's attacks (D-721): its nose gun fires the fans and the beam, the small turret in the ring at each wing tip the streams. 5 units long. Shot down, it comes down and leaves a crater (D-686).
- **Rotor:** `rotor.gdshader` (the drones', D-670) with two new uniforms, `blades` (4) and `strength`, on a 5.4-wide disc over its mast.
- **Open (the director's):** its name ("STORM GUNSHIP" is a placeholder); whether it should be another stage's boss; its attacks are the fortress's, not its own yet. The fortress's model and code stay, unused.
- **Status:** Accepted

## D-732: Redline Zero: the helicopters' sound — 2026-11-30
- **Decision (director):** `helicopter.mp3` loops while the gunship is there; the other helicopters use it too, at low volume (-19 dB against -5 dB; one loop however many there are). It fades in and out.
- **Status:** Accepted

## D-733: Redline Zero: the gunship side-slips and keeps its nose on the jet — 2026-11-30
- **Decision (director):** the gunship makes sideways evasive moves while it targets the player. It does not sway like the other bosses: every 1 to 2 s (sooner when half shot) it slips quickly to a spot 2.2 to 4 units to one side of the jet, away from it when the jet is in line; it leans into the slip. Its nose turns to follow the jet (2.2 rad/s), and its nose gun and wing turrets fire where the nose points (the sim turns their mounts with it). It holds still, nose down the screen, while its beam is on. As for every boss, not for the first 5 s (D-710).
- **Status:** Accepted (the figures are a proposal)

## D-734: Redline Zero: the bomber comes in nose first from the top; the raider dives in from a bottom corner — 2026-12-03
- **Context (director):** the bomber (its nose points down the screen) was first seen half way up and climbed the screen to its place: flying backwards. The raider (the black jet) only rose in from under the bottom edge.
- **Decision (director):** the bomber is first seen at the top edge (`BOMBER_FROM_Y` -8.6), high up, and dives down the screen, nose first and nose down, to `BOMBER_HOLD_Y` in the same 1.1 s. Supersedes D-728's start half way up. Its model sits tail first (D-689), so its dive pitch has the other sign.
- **Decision (director):** the raider comes in high from the bottom corner on its side of the screen (`RAIDER_FROM_Y`, just past the view's edge) and over 1.3 s (`RAIDER_DIVE`) comes down and up the screen on a curve that ends heading straight up, at its old x near the bottom (`RAIDER_START_Y` 6.8). It is out of the fight while it dives, like the bomber; from there it runs past us as in D-650. Its nose follows its way in (it is no longer drawn always pointing up the screen). Curve, height and time are a proposal.
- **Unchanged:** the bomber still drifts slowly up the screen after it takes its place (D-627), nose to the bottom.
- **Status:** Accepted (for the director to see)

## D-735: Redline Zero: the bomber turns round; it never flies backwards — 2026-12-03
- **Context (director):** the bomber still went backwards: after its dive it drifted up the screen with its nose to the bottom (D-627). And it should start almost wholly off the screen.
- **Decision (director):** it starts all but off the top edge, high up (`BOMBER_FROM_Y` -11.0), and dives down the screen nose first, slowing evenly over 2 s (`BOMBER_DIVE`) to `BOMBER_SPEED`, to `BOMBER_HOLD_Y` -2.0, nearer the middle (was -4.0). There it makes a slow U-turn towards the middle of the view (half a turn in 4.5 s, `BOMBER_TURN`; at 1.1 u/s that is about 3.2 wide and takes it down to -0.4), leaning gently into it, then flies straight on up and off the top. Supersedes D-734's start and D-627's slow drift ahead.
- **Decision:** the sim's heading for the bomber is now the way it flies; the view adds half a turn because its model sits tail first (D-689). Speeds, turn time and lean are a proposal.
- **Status:** Accepted (for the director to see)

## D-736: Redline Zero: the bomber's U-turn goes outwards and keeps moving; the raider comes straight up from under the bottom edge — 2026-12-03
- **Context (director):** the bomber's U-turn (D-735) looked like turning in place: in a U-turn a plane still moves the way its nose points. In a pair the two turned into each other. The raider's shadow pointed a strange way before the model was on screen (it came in on a curve from the corner, D-734).
- **Decision (director):** the bomber's dive ends closer to the middle: at y -1.0 (`BOMBER_HOLD_Y`; was -2.0), no more than 1.2 from the middle of the view across (`BOMBER_MID_X`). Its U-turn goes outwards (away from the middle; one in the middle picks a side), so a pair turn away from each other.
- **Decision:** the U-turn is half an ellipse, 2.8 across and 2.6 deep (`BOMBER_TURN_R`), flown at 2.2 u/s (`BOMBER_SPEED`, which its dive now slows to) all the way round, its nose along its way; about 3 s. Then it flies on up and off the top, slowing to 1.3 u/s (`BOMBER_AWAY`). Supersedes D-735's slow circle. Figures are a proposal.
- **Decision (director):** the raider starts high up, nose up, just under the bottom edge (`RAIDER_FROM_Y` 11.0), and flies straight up the screen at its usual 3.4 u/s (`RAIDER_UP`), coming down as it goes, until it reaches its height three quarters of the way down the screen (y 4.0, `RAIDER_START_Y`, about 2 s). It flies on up past us as in D-650. Supersedes D-734's curve from the corner; the raider is again always drawn nose up the screen.
- **Status:** Accepted (for the director to see)

## D-737: Stereo 3D is opt-in: `--stereo=sr` turns it on — 2026-12-04
- **Report (director):** `scripts
un.ps1 --layout=single` ran in woven 3D with the Odyssey's 3D off.
- **Cause:** the default was `auto` (D-418, D-419), and the SR service reports an active SR display whenever the Odyssey 3D is on the Windows desktop, whatever its 3D setting.
- **Decision (director):** stereo is off unless asked for. `--stereo=sr` weaves for the SR display; `--stereo=auto` keeps the old detection; `sbs` and `anaglyph` are unchanged. Supersedes the default in D-418 and the run command in D-419.
- **Status:** Accepted

## D-738: Redline Zero: the flying wing: dark turrets, engine exhaust, banking, a finer beam charge — 2026-12-04
- **Report (director):** its turrets were lighter than its hull; its engines (the two notches in the trailing edge) showed nothing; it didn't bank as it swayed, as the other planes do; the sparks drawn in before its beam were too big.
- **Decision:** its turrets' skins are multiplied by 0.5 (`WING_GUN_SHADE`). Each engine (`WING_NOZZLE`, measured on the model: x ±0.58, 1.22 back) streams small hot sparks down the screen (`_exhaust_emitter`, CPU particles, colours over 1 so they glow). It banks into its sway, up to 0.35 rad at the sway's top speed (`WING_BANK`), the same sign as the hero. Its charge: 220 small sparks from a ring 2.2 out, aimed inwards, each timed (start speed and pull) to reach the beam's start point just as it fades.
- **Status:** Accepted (for the director to see)

## D-739: Redline Zero: the boss beam redrawn after the director's sketch — 2026-12-04
- **Decision (director):** a beam like the director's painted mock-up: an orb at the gun, a thick glowing core with a bright line down its middle, and thin arcs twisting round it.
- **Change:** `beam.gdshader` now works in field units (`size`, `start`) on a quad 2.9 wide that starts 0.6 behind the gun: a glow; the core (half width 0.42 against the sim's 0.5, pulsing in waves running down it, a darker line inside its edge, white sparks racing along it); two strands of a helix (0.95 out, about 6 units a turn), drawn as bright lines with dark outlines, broken where they cross the core, their back halves behind it; and a bumpy orb at the gun with a turning ring inside. Mixed, not added, so the outlines can be dark. Every boss's beam uses it, in that boss's colour. The charge line is unchanged.
- **Status:** Accepted (for the director to see)

## D-740: Redline Zero: the flying wing's spiral comes from a wing turret, spinning, alternating sides — 2026-12-04
- **Decision (director):** the spiral attack comes from one of the small wing turrets, which turns as it fires; the next time it is the other one.
- **Change:** the wing's definition has `spiral_side`. Its spiral is the battleship's kind (D-613): one ball at a time from the barrel's tip as the turret spins (`SPIRAL_SPIN`, faster in a rage; every 0.085 s, 0.06 on hard), 44 shots. The turret starts its spin from where it points (at the jet), spins one way on the right and the other on the left, and `spin_side` flips when the attack ends. The view turns that turret's mesh to the sim's angle (`spinning`). Dev: `--ss-attack=N` makes the boss use only attack N.
- **Status:** Accepted (for the director to see)

## D-741: Redline Zero: the flying wing's beam and charge are blue — 2026-12-04
- **Decision (director):** the wing's beam and its charge sparks are blue, like the robot's laser (D-704). Its charge keeps its own fine sparks (D-738), now blue; the robot keeps its fan of motes.
- **Status:** Accepted

## D-742: Redline Zero: the hero's jet goes down well alight — 2026-12-04
- **Report (director, with a painted reference):** the fire from the jet as it crashes should be much more visible, much more like flames, with more smoke.
- **Change:** the falling jet (D-598) carries its own particles (`_set_ablaze`), left in the world so they stream out behind it and the scroll carries them down the screen: from each wing and the engines, tongues of flame streaming back (colours over 1, so they glow) and a thick trail of dark smoke (160 a second each, 2.6 s); embers fly off all round. The other wrecks keep D-598's puffs.
- **Status:** Accepted (for the director to see)

## D-743: Redline Zero: a boss's beam hurts three times as much as a bullet — 2026-12-04
- **Decision (director):** `DMG_BEAM` is 3 × `DMG_BULLET` (1.5 of a level; it was a shell's 0.8), each time it catches the jet.
- **Status:** Accepted

## D-744: Redline Zero: the flying wing's beam burns twice as long — 2026-12-04
- **Decision (director):** 2.6 s (`beam_long` 2.0 on its definition). Its sound plays again when it runs out while the beam burns.
- **Status:** Accepted

## D-745: Redline Zero: every boss turret points where it fires — 2026-12-04
- **Decision (director):** turrets look where they are shooting, all the time.
- **Change:** a boss's main turret points down the screen for its wide fan and along the spiral as it lays it, and comes round (`BOSS_TURRET_TURN` 5 rad/s, the default `aim_rate`) instead of snapping, also to point down for the beam. The side turrets have their own angles in the sim (`side_aims`, [+x, −x]): at the jet from where each stands, down the screen for their streams (which now leave along the barrels), spinning for the wing's spiral (D-740). The view turns them to those; turrets that never fire (the rear corners) watch the jet. The hovercraft's triple turret was never turned (its mesh name was not in the list): it turns now. The battleship (`mounts`) and the ordinary enemies already aimed where they fired.
- **Status:** Accepted (for the director to see)

## D-746: Redline Zero: a pair of bombers comes in further apart — 2026-12-04
- **Report (director):** stage 4's two bombers came in too close together.
- **Cause:** every bomber is held within `BOMBER_MID_X` (1.2) of the middle (D-736), so a pair at ±1.6 came in 2.4 apart, each 2.3 wide.
- **Change:** a wave entry can say `{"pair": true}`: it is held within `BOMBER_PAIR_X` (2.0) instead. The pairs in stages 4, 5 and 6 are at ±2.0: 4.0 apart. Further out, their outward U-turns would leave the view.
- **Status:** Accepted

## D-747: Redline Zero: the raider's engines stream sparks too — 2026-12-04
- **Decision (director):** the flying wing's exhaust (D-738) on the raider as well, from its two nozzles (measured on the model: x ±0.18, 1.27 back), at 0.65 of the size.
- **Status:** Accepted

## D-748: Redline Zero: the gunship fires a dense stream of bullets instead of the beam — 2026-12-04
- **Decision (director):** stage 4's boss shoots a dense stream of bullets instead of a laser beam.
- **Change:** a new boss attack (12) in the gunship's list where the beam (4) was: 28 balls, 0.06 s apart, at 6 u/s, from its nose gun along where its nose points (it keeps turning to the jet, D-733, so the stream follows it), ±0.03 rad loose.
- **Status:** Accepted

## D-749: Debug key N: the next song (Redline Zero) — 2026-12-04
- **Decision (director):** a debug key to skip songs in Redline Zero. `N` (DebugTools, debug builds only) sends `next_song`; Redline Zero plays the next track while a song is playing.
- **Status:** Accepted

## D-750: Redline Zero: every fire is the hero's crash fire — 2026-12-04
- **Decision (director):** the hero's crash flames (D-742) are the base for every other flame.
- **Change:** they are built in one place: `_flame_emitter`, `_smoke_trail_emitter`, `_ember_emitter` (sized by `k`, thinned by `rate`, `back` the way the model's tail points), and `_set_ablaze` puts all three at points on a model. The jet's wings when its shield is nearly gone (D-563) burn with them, smaller and thinner (it is only starting); the bomber and the raider going down (D-598, D-687) burn as the hero does, from their wings and engines (`ABLAZE_OF`; the bomber's tail is its −Z). The small flame puffs on the wrecks are gone. (A boss going down only smokes, as before.)
- **Status:** Accepted (for the director to see)

## D-751: Redline Zero: the robot's and the hovercraft's lasers follow the jet while they charge — 2026-12-04
- **Decision (director):** the stage 5 boss aims its laser at the jet while it charges and stops following it just before it fires; the same for stage 6's.
- **Change:** a boss with `beam_track` turns its gun to the jet while the beam charges (at its turning speed), holds still from `BEAM_LOCK` (0.35 s) before it fires until the beam is out, and burns along that line (it hurts what is within `BEAM_HALF` of the line, ahead of the gun). The view draws the beam, the charge line and the robot's fan of motes along it (`sim.beam_dir()`). The others' beams still burn straight down the screen.
- **Status:** Accepted (for the director to see)

## D-752: Redline Zero: the gunship's spiral from its wing turrets; the hovercraft's one stream, two turns — 2026-12-04
- **Decision (director):** stage 4's spiral also comes from its side turrets, spinning, the other one each time (D-740's, `spiral_side`). Stage 6's spiral comes only from where its turret points, for two whole turns.
- **Change:** the hovercraft (`spiral_main`): from its first shot its triple turret spins at `SPIRAL_SPIN` (faster in a rage) and fires one ball at a time along its barrels (every 0.08 s, 0.06 on hard); after `SPIRAL_TURNS` (2) whole turns the attack ends. (It had laid two or three arms at once from the turret, whatever it pointed at.)
- **Status:** Accepted (for the director to see)

## D-753: Redline Zero: a tracking laser goes through the jet's middle — 2026-12-04
- **Report (director):** the lasers seemed to track the top left of the jet, not its middle.
- **Cause:** the gun was turned to the jet from the turret's middle, but the beam leaves from the muzzle, ahead of it and (the robot's shoulder laser) 0.59 to one side, so the beam ran beside the line to the jet. And after the lock the boss kept swaying with its angle held, so the beam slid sideways.
- **Change:** the gun is turned so the line from its muzzle runs through the jet (`_aim_through`, which settles on it in four steps, since the muzzle moves as the gun turns). The lock holds the point (`beam_at`, where the jet was), not the angle: as the boss sways the beam pivots on it. A test checks the robot's beam passes within 0.15 of a jet off to its side.
- **Status:** Accepted

## D-754: Redline Zero: the hovercraft's spiral is faster and turns three times — 2026-12-04
- **Decision (director):** 1.5 × as fast (`SPIRAL_MAIN_PACE`), 3 turns (was 2). It fires 1.5 × as often too, so the stream stays as dense.
- **Status:** Accepted

## D-755: Redline Zero: a boss on the ground crushes the trees in its way — 2026-12-04
- **Decision (director):** bosses that run over scenery (trees) break it apart, in smoke, with a light sound.
- **Change:** each frame, what the bomb's crater flattens (`BLASTED`: trees, pines, palms, cacti, snowy pines) under a ground boss's hull (90 % of its half size, turned with it) breaks apart: pieces in its own colours, carried with the ground, and a puff of smoke (snow on snow), then it is gone. The sound is a synth crack and rustle (`ss_crush`), at most one every 0.12 s, a little different each time. Rocks, bunkers and buildings stay.
- **Status:** Accepted (for the director to see)

## D-756: Redline Zero: the hovercraft's spiral is twice as dense — 2026-12-04
- **Decision (director):** more density. It fires twice as often (`SPIRAL_MAIN_DENSE`): every 0.027 s on normal, 0.02 on hard, before the difficulty's fire rate. Same speed and three turns (D-754).
- **Status:** Accepted

## D-757: Redline Zero: the boss beam redrawn after the director's second reference — 2026-12-04
- **Decision (director):** what a turret laser should feel like (a painted reference): a burst of particles at the cannon's tip, a powerful blast with a white core, rays of light sparking round it, plasma blasting towards the target.
- **Change:** `beam.gdshader` (still in field units, D-739): at the muzzle a white-hot flare in a halo, with rays bursting out of it all round (longer forward) that flicker; a core with a thin white heart in the boss's colour and a stronger glow; three bolts of lightning crackling along it, in pieces, drawn anew 18 times a second; streaks of plasma racing down it (about 26 u/s) with bright heads and fading tails, fanning out as they go. The helix arcs (D-739) are gone. The quad is 4.0 wide and starts 1.4 behind the gun. While it burns, sparks burst from the muzzle along it and out to the sides (`_beam_sparks`, in the beam's colour, over 1 so they glow). Every boss's beam, in its own colour.
- **Status:** Accepted (for the director to see)

## D-758: Redline Zero: muzzle flashes on every cannon shot; the hovercraft's laser is cyan; no ring round a laser's gun — 2026-12-04
- **Decision (director):** a muzzle flash (blue) on every cannon shot; the stage 6 boss's laser cyan; no wide circle round the cannon in laser shots.
- **Change:** every enemy shot but a rocket leaves in a blue-white flash where it starts (glowing, 0.09 s, bigger for a shell) from a pool of 32, and a few sparks the way it goes (at most a burst every 0.05 s, as a stream is dense). The shot's event now carries its velocity. The hovercraft's beam, its charge (the fine sparks, D-738, coloured by the beam) and its muzzle sparks are cyan (`BEAM_CYAN`). The charge-and-fire ring round the gun (D-609's `_beam_glow`) is no longer shown; the beam's own muzzle flare (D-757) is there.
- **Status:** Accepted (for the director to see)

## D-759: run.ps1 never starts with a test run's override.cfg
- **Report (director):** the game ran like a test run, and the gameplay did not render.
- **Cause:** `scripts/dev_run.sh` writes a temporary `override.cfg` in the project (the window off the desktop, without focus) and deletes it when its run ends. Godot reads it for every run from the project, so a game the director started while a test run was going (several at once, here) took those settings.
- **Change:** the file says it was written by `dev_run.sh`, and `scripts/run.ps1` removes such a file before it starts the game. (A test run going at that moment may then show its window on the main monitor.)
- **Status:** Accepted

## D-760: Redline Zero: the muzzle flash starts at the tip and points the way the cannon does; the hovercraft's laser is blue — 2026-12-04
- **Decision (director):** the muzzle flash must start at the cannon's tip and point the way the cannon points; the stage 6 boss's laser is blue, not cyan.
- **Change:** the flash (D-758) is a flat quad on the field from the shot's start out along its way (`muzzle_flash.gdshader`): a white-hot heart at the tip, a tongue of flame narrowing ahead, two short spikes to the sides, a soft glow; 0.6 × 1.1 (a shell's 1.4 times), 0.09 s. The hovercraft's beam, charge and sparks are the robot's blue (`BEAM_STAGE6`).
- **Status:** Accepted (for the director to see)

## D-761: Redline Zero: shots and beams leave from the barrels the view shows; trees are crushed as a boss comes in — 2026-12-04
- **Report (director):** at least the stage 6 boss's laser and bullets started far from its cannons' tips; trees under a boss coming in (when it can't be hurt yet) went through it and only broke once the fight began.
- **Cause:** the hovercraft's sim had its main gun's barrels 1.3 long (they are 0.92) and no height for its guns, so shots left from the ground under them; the view looks up the field from below, so what stands high is seen further up the screen. The battleship's turrets (`mounts`) left from their places on the ground too, and did not turn with the hull as it steers. The crushing (D-755) skipped a boss still coming in.
- **Change:** measured on the turret models (barrels along −Z: the triple turret's 0.74 out and 0.23 up, the small one's 0.70 and 0.21), at each boss's mounts and sizes: the hovercraft fires from 0.92 out and 1.29 up (its corner guns 0.7 and 0.99); the battleship's mounts have their muzzles' heights (2.62, 2.07, 1.05, 1.8), and `_tip` goes through `_mount` (turned with the hull, seen at its height), as do its turrets' aims; the wing's barrels are 0.88 and 0.6 (were 0.95 and 0.69), the gunship's side barrels 0.43 (were 0.5). The desert tank and the robot were measured before. Trees are crushed from the moment a boss is there. The barrel test checks the tip as it is seen.
- **Status:** Accepted (for the director to see)

## D-762: Redline Zero: a triple gun fires from all three barrels — 2026-12-04
- **Decision (director):** a triple cannon firing several shots shows three muzzles; check every gun's flashes (the stage 5 robot seemed to flash on one side only).
- **Change:** the hovercraft's triple turret (`barrels`: 0.156 apart, measured on `tri_turret.glb` at its size) fires its aimed fan one shot per barrel, its wide fan three per barrel, and its spiral from each barrel in turn (`_barrel_of`). The battleship's salvos already left from three barrels, but each shot turned towards the far side and crossed the others: now each goes out the way its barrel stands. The robot's double burst flashes on both vulcans (screenshots); its sweep fires them one at a time, by design (D-704). One flash per shot already (D-758), so every muzzle a shot leaves from flashes. Also: D-761's comment had swallowed the wing's attack list; restored.
- **Status:** Accepted (for the director to see)

## D-763: Redline Zero: bombers come in high and big, drop to their place and turn inwards; a pair nests its turns — 2026-12-04
- **Decision (director, with a sketch):** a bomber shows up high in the top of the view, twice its size, drops quickly to its place, then turns as the arrow (inwards, towards the middle). Two at once stop at different heights and their turns never cross; timed, one path wider.
- **Change:** it shows up at y -6.0 (in view; was above the top edge), drawn half as far from the camera (`BOMBER_HIGH`, twice its size; was near three times), and dives in 1.2 s (was 2.0) to -2.9 (was -1.0), no further than 1.9 from the middle (was 1.2), then U-turns inwards (D-736: outwards), 1.65 wide and 2.4 deep each side. A pair (`BOMBER_PAIR`) both turn the same way (picked at random): the outer one comes in at 2.6 from the middle, shows up at -6.6, stops at -3.6 and turns 2.6 wide and 4.0 deep; the inner one at 0.8, -2.9, stops at -1.6, 0.8 wide and 1.4 deep. They land at once; the inner one is round and gone up before the outer passes beneath (tested: never within 2.0). Dev: `--ss-wave=kind[:pair]` spawns that wave 3 s in.
- **Supersedes:** D-736's outward turn and D-746's pair spacing.
- **Status:** Accepted (for the director to see)

## D-764: Redline Zero: the hovercraft's rear guns fire — 2026-12-04
- **Report (director):** the stage 6 boss's back turrets never fired.
- **Change:** a boss with `rear` (the hovercraft's rear corners) aims those two at the jet in the sim (`rear_aims`, the view turns them so) and, through every attack but the beam, they take turns at an aimed shot every 0.9 s (`_rear_guns`). Tested.
- **Status:** Accepted (for the director to see)

## D-765: Redline Zero DMD: the takeoff flame leaves from the jet's tail, angled with it — 2026-12-04
- **Report (director):** the DMD takeoff's flame was not where it should be, nor angled right.
- **Change:** it starts at the sprite's nozzle (its (1, 5)) and, once the jet climbs (drawn turned), turns with it and goes straight out behind it (`_flame` takes the angle); it no longer jumps 2 dots up at 1.4 s.
- **Status:** Accepted

## D-766: Redline Zero: every gun firing in the same frame gets its muzzle sparks — 2026-12-04
- **Report (director):** the stage 5 robot's double burst still showed its muzzle burst on one vulcan only.
- **Cause:** the flash's sparks (D-758) were held to one burst every 0.05 s so a dense stream stays light; two guns firing in the same frame got one burst between them, so only the first gun sparked.
- **Change:** shots in the same frame as the last burst get theirs too; the 0.05 s gap still holds from frame to frame. Screenshots: both vulcans spark.
- **Status:** Accepted

## D-767: Redline Zero: bombers come in high, noses first from the top edge; a pair together — 2026-12-04
- **Decision (director):** bombers show up high (drawn big) and high on the screen: at first only the nose shows, as they come down into the play area. The director did not see pairs any more.
- **Change:** a bomber shows up at y -9.4 (D-763: -6.0): drawn twice its size it is about 4 long, so only its nose is in from the top edge; it comes down in 1.2 s to its place, shrinking to its size. A pair: both at once from the top edge (D-763 had one of them pop up mid-screen at -2.9): the outer one 2.6 out from the middle on the side they turn from, stopping at -3.6 and turning 2.6 wide and 4.6 deep; the inner one 0.2 past the middle, stopping at -1.6, turning 1.0 wide and 1.4 deep. A new test runs stage 4's script and checks its bombers come in as two at once (the stages' pairs had kept spawning: the script was not changed).
- **Supersedes:** D-763's places where they show up, and its pair layout.
- **Status:** Accepted (for the director to see)

## D-768: Redline Zero: in up-down mode the jet goes all the way up the screen — 2026-12-04
- **Decision (director):** with up-down-left-right control, don't limit how far up the screen the hero goes.
- **Change:** `LIFT_TOP` is the top edge, less the jet's own length (-HALF_H + 1.0; D-701: about the middle of the screen).
- **Status:** Accepted

## D-769: Redline Zero: a second jet, the RZ-6 Lance, and a hangar screen to choose on — 2026-12-04
- **Decision (director):** a second hero plane to choose: a 6th-generation fighter, faster but weaker, with a focused gun that grows in power, with little spread and a lower rate of fire; three shields, but it takes more from each hit. A selection screen: both jets side by side on a carrier, noses to the camera, the deck behind; on every new game, before the take-off.
- **Change (sim):** `JETS`: the Talon (`eagle`, the jet so far) and the Lance (`lance`): 1.25 times the speed across and up the screen, 1.4 times the damage from every hit, a shot every 0.183 s (1.5 times the gap). Its gun is one narrow line (`LANCE_SHOTS`): 2, 3, 2+3, 4+4, then three of 4 per volley: 11, 16, 27, 44 and 66 damage a second, all straight ahead (the Talon: 8, 16, 25, 49, 82, most of the last two to the sides). `sim.jet` is set before `setup`.
- **Change (view):** the jet is mounted apart from the rest of the player (`_mount_jet`), so the chosen one is the one flown, the wreck that falls, and the spares on the lifts and at the hangars (`_apply_jet`). The Lance's shots are blue, longer, and wider the harder they hit. The hangar (`_enter_hangar`): after the difficulty and stage menus; a set far above the field with the carrier, both jets on its deck, its own camera ahead of them looking aft, and a sky; the jet not chosen is in shade (brightness only, pillar 6); name, one line, and four bars (speed, armour, power, spread). Flippers choose, launch starts; the choice is remembered (`shmup/jet`). Scripted runs skip it (`--press`), `--ss-jet=lance` names one, `--ss-hangar` shows the screen.
- **Open:** the Lance flies the Talon's model until its own is made.
- **Status:** Accepted (for the director to see)

## D-770: Redline Zero: stage 7, the metropolis, and its boss, the Sky Citadel; three new boss attacks — 2026-12-04
- **Decision (director):** a city stage after stage 6 (a reference picture of an arcade city seen from above: streets, crossings, rooftops), ended by a new final boss.
- **Change (ground):** a seventh land, `metro` (terrain 6): the ground shader draws paved blocks between streets: a boulevard down the middle (3.0 half wide: the ground units' place), a cross street every 14 along the route, a side street 8.9 out each side, pavements with kerbs, lanes, a double yellow line, zebra crossings, manhole covers. Its paving is a Qwen-Image texture (`ground/metro.png`, seed 7110).
- **Change (buildings):** built in code on the blocks (`_spawn_metro`): two columns of lots each side, two or three buildings to a block: a box with rows of windows drawn by `metro_wall.gdshader` (per building: wall and glass colours, which windows are lit) and one of six painted roofs (`textures/shmup/metro/roof_1..6.png`, Qwen-Image, seeds 7101 to 7106: air-conditioning units, a helipad, solar panels, a skylight, water tanks, a factory roof), 0.9 to 3.1 high, a tower now and then. They cast shadows; nothing stands on the boulevard.
- **Change (sim):** `STAGES` has a seventh script (speed 2.7, tough 2.1, rate 1.45; its tanks and guns within 2.2 of the middle), `BOSSES` a seventh boss, `citadel` (air, 1400 hit points): a triple turret amidships, a gun at each corner (the rear two fire as the hovercraft's, D-764). Three new attacks, for any boss: 13 a ring of 22 balls all round with a gap to fly through (4 rings); 16 a curtain of 11 shells with a gap of two that walks from one curtain to the next (5); 17 a double helix: both front guns swinging in and out, mirrored (44 shots each). The Citadel's turn: fans, helix, rings, streams, curtain, beam (it tracks), spiral, rings.
- **Open:** the Citadel flies the hovercraft's model until its own is made; its DMD pictures are the hovercraft's too.
- **Status:** Accepted (for the director to see)

## D-771: Redline Zero: more variety in the bosses' attacks — 2026-12-04
- **Decision (director):** review the bosses' attack patterns for more variety and excitement.
- **Change:** two more attacks: 14 sniper volleys (three quick shots at 7.4 u/s at the jet from one side gun, then the other; 9 shots) and 15 a pincer (a fan of five from each side gun in turn, crossing below; 6 fans). With D-770's ring (13), curtain (16) and helix (17), the bosses' turns are now: battleship: salvos, small guns, bursts, spiral, **ring**; desert tank: rockets, streams, salvo, **pincer**, **curtain** (was a second run of streams); wing: fans, wide fan, **helix** (was streams), spiral, beam, **sniper volleys**; gunship: streams, fans, spiral, stream, **curtain** (was the wide fan), **sniper volleys**, spiral; robot: sweep, burst, beam, **ring**, burst; hovercraft: fans, spiral, **helix** (was streams), beam, wide fan, **pincer**, **ring**; Citadel: fans, helix, ring, sniper volleys, curtain, beam, spiral, pincer, ring.
- **Test:** every boss is run through its whole turn, and every attack in it must fire.
- **Status:** Accepted (for the director to see)

## D-772: Redline Zero: harder all round; new kinds of the ordinary enemies; six new waves on every stage — 2026-12-05
- **Decision (director):** review the enemies' flight patterns, where they come from, how many there are and how many hits they take, on every difficulty; make new enemies of the existing ones in other colours. Asked which way the balance should go: harder overall.
- **Change (difficulty):** enemies' hit points 0.5 / 0.85 / 1.15 of the table's on easy / normal / hard (were 0.4 / 0.7 / 1.0); how often they fire 0.6 / 0.95 / 1.15 (0.5 / 0.8 / 1.0); their bullets' speed 0.8 / 0.95 / 1.05 (0.75 / 0.9 / 1.0); the flights from the sides every 1.8 / 1.2 / 0.85 of the stage's gap (2.0 / 1.4 / 1.0). On normal a plain fighter in stage 1 takes 3 hits (was 2), a helicopter 8 (6), a tank 7 (6), a bomber 38 (32).
- **Change (kinds, `SKINS`):** an **ace** fighter (violet): twice the hit points, faster (6.2), three shots at a time; a **heavy gunship** (dark green helicopter): 2.5 times, a fan of five to end each burst; a **heavy tank** (dark green): 2.5 times, two shells at a time, more often; a **stinger drone** (orange): 3 times, it does not ram: it hovers and shoots. Worth 3, 3, 3 and 2 times the plain one's score. They are never also the gold elite kind (D-681).
- **Change (waves):** `aces` (three, swooping), `gunships` (one heavy helicopter), `heavies` (two heavy tanks), `stingers` (five in a shallow V), `cross` (two corkscrew lines at once, one from each side), `wall` (a row of seven drones straight down with a gap of two). `EXTRA_WAVES` adds 2 of them to stage 1 (wall, cross), 4 to stage 2, 5 to stage 3, 6 to stage 4, 7 to stage 5, 8 to stage 6 and 12 to the metropolis, merged into each stage's script by time.
- **Status:** Accepted (for the director to play)

## D-773: Redline Zero: explosions with fire, embers, smoke and burning pieces; sparks where shots hit — 2026-12-05
- **Decision (director):** review the particle systems; make them more realistic and more epic.
- **Change:** every explosion now has a **fireball** (a burst of soft additive blobs, white-hot to yellow, orange and dark red, sized to the explosion; the delayed ones of a big kill each get theirs as they go off) and **embers** (small glowing bits that arc up and out and fall, 12 / 34 / 60 for a small / big / boss kill). A kill leaves a short **column of dark smoke** (3 puffs, 7 for the big ones; kept thin so it does not hide bullets). Bombers, gunboats and bosses also throw 5 (boss: 9) **burning pieces** that trail flame and smoke until they land, and a shock ring. The jet's shots strike **sparks** off what they hit (at most one burst every 70 ms).
- **Cost:** all of it is CPU particles of 10 to 60 quads living under 2 s, or puffs in the existing 256-puff pool.
- **Status:** Accepted (for the director to see)

## D-774: Redline Zero: its models' textures GPU-compressed; a third less video memory — 2026-12-05
- **Decision (director):** optimise the game: assets, loading, streaming.
- **Measured first** (desktop, windowed dev run, `--log-perf --log-spikes`): a steady 58 to 60 fps in stage 1 and in the metropolis (25 to 280 draw calls, 33 to 230 k primitives), no stall in play, a stall of 0.68 s as the game appears, and **862 MB of video memory**. The cause of the last: the 89 textures of the 31 painted models (22 of them with three 1024 px maps each) were imported lossless.
- **Change:** those 89 textures (`assets/models/shmup/*.png.import`) are now GPU-compressed at high quality, as Turbo Run's HD textures are (BPTC on desktop, ASTC on mobile). Side-by-side screenshots show no difference. The ground and roof textures and all sprites stay lossless. The fire and embers of D-773 are in the shader warm-up.
- **Result:** 571 MB of video memory (was 862); the stall at the start 0.57 s (0.68); frame rate unchanged. Loading was already threaded and warmed up (D-666), and everything a stage needs is in memory before it starts, so nothing is streamed in play.
- **Looked at and left:** the metropolis draws each building as its own box (up to 280 draw calls); it holds 58 fps, so it is not batched.
- **Status:** Accepted

## D-775: Redline Zero: eight generated models: the Lance, the Citadel, an interceptor, a patrol boat, a missile truck, city cars — 2026-12-05
- **Decision (director):** new land, sea and air enemies made with TRELLIS and StableGen through ComfyUI, none worse than the Meshy models; the second jet and the last boss get their own models; a model that is not good enough is dropped (the boss: a stronger existing one in other colours instead).
- **Made:** eight models, judged in renders beside the Meshy ones and then in the game. **None was dropped**, and the Citadel needed no stand-in. Two were second attempts (the patrol boat, the missile truck). They are plainer than the Meshy models in one way: base colour only, no normal or roughness maps. **For the director to judge.**
- **How:** concept by Qwen-Image 2.1, mesh by TRELLIS.2, and the texture by Qwen-Image 2.1 colouring clay renders of the mesh, baked in Blender. StableGen's own SDXL texturing was tried on the Lance first and rejected (washed out, seams, black patches). Seeds and prompts: `assets/CREDITS.md` and `assets/source/shmup/gen/models_2026-12-05_provenance.txt`. Qwen-Image 2.1 is the non-commercial model: these are regenerated if the game goes commercial.
- **Where they are used:**
  - `lance`: the RZ-6 Lance (D-769), in the hangar and in play; the DMD's scenes show the jet being flown (`lance`, `lance_top` sprites; its take-off flame at its own nozzle).
  - `citadel`: the Sky Citadel (D-770). The triple turret stands in the hull's ring nearest us, a gun on each of the four engine pods; the sim's guns moved to those places (gun (0, 1.0), side (2.0, 2.0), rear (2.3, -0.3)), its hit box to 2.6 x 3.1, its sway 1.4. Its own DMD sprite.
  - `interceptor`: the ace fighters of D-772 fly it (still tinted violet).
  - `patrol_boat`: a new sea enemy, `patrol`: 12 hit points, 800 points; they come two abreast, run with us at 1.0 u/s against the scroll, weaving, and fire fans of three. Three pairs in stage 1.
  - `sam_truck`: a new land enemy, `sam`: 10 hit points, 700 points; it stands and fires a rocket at the jet every 3.4 s (the rocket can be shot down, D-698). Two in stages 2 and 3, three in 4 to 6, five in the metropolis.
  - `city_car_a`, `city_car_b`, `city_bus`: left standing in the metropolis's streets: along the boulevard's kerbs, in the side streets and on the cross streets.
- **Also:** the new models' textures are GPU-compressed as D-774's.
- **Status:** Accepted (for the director to see)

## D-776: Redline Zero: seven more scenery props — 2026-12-05
- **Decision (director):** more scenery, for variety between the stages.
- **Made** (the route of D-775; none dropped, four first attempts replaced): an oil platform and a rock with a lighthouse for the ocean (one island in three is one of them); a pumpjack, a fuel depot and a radar dish in the desert; a temple ruin and a watchtower in the jungle; watchtowers and a fuel depot in the forest; a fuel depot in the ruined city; radar dishes and a fuel depot in the snow. They are buildings: kept to the sides of the route, never scaled past their own size.
- **Known flaws, for the director to judge:** the pumpjack, fuel depot and radar dish are squashed in height (to 0.53, 0.80 and 0.88) to fit; the oil platform has no derrick; the radar dish's slab is plain; base colour only, as D-775's.
- **Status:** Accepted (for the director to see)

## D-777: Redline Zero for two players — 2026-12-05
- **Decision (director):** two players at once; no DMD then; only with four directions; a simpler HUD with smaller elements; the second player's jet and shots in other colours.
- **Where:** on one landscape screen (D-284) with two pads connected: each player needs a stick, the only control with four directions (D-701). PRESS START then asks 1 PLAYER / 2 PLAYERS first. Both jets always fly up and down as well.
- **Rules (proposals):** each player has a jet of their own choice (the hangar asks player 1, then player 2), three jets, a shield, a gun level, bombs, rolls and wingmen of their own. The score is one, shared (as Tilt Breaker's, D-285). A player out of jets is out; the game is over when both are. A 1UP caught while the other is out brings them back with one jet. A pick-up is for whoever catches it. One bomb at a time. Each enemy goes for the nearest jet. A lost shield level comes back to both at each score mark and each landing. The second jet stands, takes off and lands 1.3 astern of the first; the better landing of the two is the one that counts.
- **Controls, the same for both:** the stick flies, LAUNCH (Cross) drops a bomb, a magna save (L1 / R1) rolls. START and BACK roll for one player only: with two they belong to no one pad.
- **Colours:** player 2's jet is tinted a muted navy (director) and its shots are green (player 1: the jet's own colours, red shots, the Lance's blue).
- **Screen:** the DMD is hidden and its scenes are not played. Each player has a small plain panel in a bottom corner, edged in their colour (red, green): shield, gun level, bombs, rolls, spare jets; dimmed when they are out. One player's HUD is unchanged.
- **How:** the sim keeps what belongs to one jet in a `Pilot`; its old names (`player_x`, `shield`...) are properties of `cur`, the pilot being worked on, so one-player code and tests are untouched. The view does the same with its jet's nodes (`_use`).
- **Dev:** `--ss-two` (two players whatever is plugged in; player 2 on the keyboard: A D, W, Q E), `--ss-jet2=lance`, `--ss-auto2`.
- **Status:** Accepted (rules, colours and panel are proposals)

## D-778: Redline Zero: the director's HUD panel, for one player and two — 2026-12-05
- **Decision (director):** a picture of the two-player panel as it should look, and its icons used for one player too.
- **The panel (director, on seeing it):** the metal frame used before, not a plain coloured line, and its ground half see-through. So: the old shield plate's frame (D-621), closed (its left end and its mirror image, `panel_frame.png`), its glass at 50 %, a faint grid on it; for two players a short bar in the player's colour inside its left end. Top row: three shield cells (framed glass, cyan light as full as the level is; red when nearly out; a lost level's frame dark red) and the gun's level as five rising steps, in flames up to it (the top one runs down with its time, D-594). Under it: five bombs (an outline for one not held), the hurricane for each roll in hand (a dark dot otherwise), the spare jets (black where one is gone).
- **Icons:** cut from the picture (`scripts/tools/prepare_hud_panel.py`); the grid and the colour bar are drawn by the game. The hurricane and the jet are the ones already in the game.
- **One player:** the same panel, once, bottom left. It replaces the bomb panel, the shield plate and the signs above them (D-618 to D-645), whose slots the new icons do not fit; it also shows the gun's level, which the HUD did not. Sizes: 1.5 times its 430 x 104 on the cabinet, 1.3 for two players, 1.0 for one player on a wide screen so that it stays left of the see-through DMD (D-729). Place and sizes are a proposal.
- **Supersedes:** D-777's plain panel; the one-player HUD of D-618, D-620, D-621, D-623, D-644 (their pictures stay in the repo, unused).
- **Status:** Accepted

## D-779: Redline Zero: the jet select screen is the director's picture — 2026-12-05
- **Decision (director):** replace the fighter select screen with 2D artwork: a picture of the carrier's deck with two jets parked on it.
- **Change:** the 3D set of D-769 (carrier, two models, its own camera and sky) is gone. The picture (`assets/textures/shmup/hangar.png`, 944 x 1115) fills the field: as high as the TABLE, its sides cut to what the screen shows of the field (it is almost exactly the wide single-screen field's shape). The title, the jet's name, words, bars and hint are as before, over a dark band across the lower deck.
- **Which is which (proposal):** the dark jet on the left is the Talon (first in the list), the white delta on the right the Lance.
- **The choice:** four corner marks round the chosen jet (yellow; the player's colour for two) and a soft shade over the other. Nothing moves (pillar 6).
- **Supersedes:** the set and camera of D-769's hangar.
- **Status:** Accepted

## D-780: Redline Zero: jet select: the deck and the jets as separate pictures — 2026-12-05
- **Decision (director):** the carrier and the planes in separate files, so that the plane not chosen can be darkened properly; better, drained of colour and darkened a bit.
- **Change:** `hangar.png` is now the empty deck. Each jet is a picture of its own, laid on the deck where it stood (`hangar_jet_0.png` the Talon, `hangar_jet_1.png` the Lance; `scripts/tools/prepare_hangar.py` cuts them from the director's picture on white, at twice the deck's size, and turns their shadows into dark see-through patches). The jet not chosen is drawn through `hangar_jet.gdshader`: 90 % grey and 30 % darker. The corner marks stay. Supersedes D-779's soft shade.
- **Status:** Accepted

## D-781: Redline Zero: the HUD panel level with the DMD — 2026-12-05
- **Decision (director):** align the bombs and shield panel vertically with the DMD.
- **Change:** on one screen with one player, where the see-through DMD lies over the bottom of the field (D-729), the panel's frame is centred on the DMD's height (`Screens.dmd_low_mid()`) instead of standing in the corner. Elsewhere (cabinet, two players: no DMD there) it stays in its corner.
- **Status:** Accepted

## D-782: Redline Zero: the HUD panel laid out again, the shield first — 2026-12-05
- **Decision (director):** the panel's room was not used well (empty beside the gun's level), the spare jets were too small and it was not clear what they were. Lay it out again on the same idea, everything shown clearly, the shield being the main thing.
- **Change (a proposal):** same frame and size. Top row: the three shield cells, 86 x 50 each (they were 60 x 35), then a jet 60 across with the number in reserve written beside it ("x2"; red at x0) in place of a row of small jets and silhouettes. Bottom row, spread over the whole width: the five bombs (an empty place is the bomb's dark shape with its outline), the gun's five steps, the rolls.
- **Supersedes:** the arrangement of D-778.
- **Status:** Accepted

## D-783: Redline Zero: jet select: the director's brighter jets — 2026-12-05
- **Decision (director):** use the picture of the jets with the exposure raised (the Talon reads as dark blue, not black).
- **Change:** the jets are now cut from `scripts/tools/ref/hangar_jets_reference.png` (944 x 1115, already see-through round them, no shadows), by their own outlines; D-780's picture on white and its shadow patches are gone. `prepare_hangar.py` is the simpler for it.
- **Status:** Accepted

## D-784: quitting a game goes to its PRESS START screen — 2026-12-05
- **Decision (director):** when quitting a game, do not go to the game selection menu: go to the game's own press start screen.
- **Change (all games):** EXIT in a game in progress (after QUIT GAME? on a single screen, D-260) starts the game's module again at its PRESS START screen, the way a finished game does (D-277, with its credit rule: no credit left, the game menu). EXIT on the PRESS START screen itself still leaves for the game menu, or there would be no way out. A module says where it is with `at_title()`; the game's own menus still step back one at a time first (D-388). EXIT while a game is loading still goes to the game menu (D-247).
- **Status:** Accepted

## D-785: Redline Zero: two players' scores apart; CONTINUE? — 2026-12-05
- **Decision (director):** in a two-player game the scores are separate: player 1's top left, player 2's in green top right, both on the game over screen. A continue option with a count from 10.
- **Scores:** each pilot has a score (`Pilot.score`); the sim's `score` is still everyone's together (it is what gives the shield levels back, D-563). A kill's points go to whoever's shot, missile, wingman or bomb it was, a pick-up's to whoever caught it; each who lands gets the landing's bonus and the bonus for their own bombs. Supersedes D-777's one shared score. The green letters are the red font with red and green changed over in a small shader.
- **Game over:** for two, PLAYER 1 and PLAYER 2 with their scores, each in its colour. The high score table is offered the better of the two.
- **Continue (a proposal, for one player too):** when there is a credit (or free play), GAME OVER shows CONTINUE? and counts 10 to 0, one a second; LAUNCH or START goes on with the game where it stopped, for a credit: every player back with a full set of jets, a whole shield and at least the starting bombs. A flipper takes a second off the count. At nothing the game ends as before. The points start again from nothing on a continue, as in the arcades, so that a table score cannot be bought; the best score of the game (before or after) is what goes to the table. With no credit there is no count: PRESS A BUTTON, as before.
- **Status:** Accepted

## D-786: Redline Zero: jet select: shadows under the jets — 2026-12-05
- **Decision (director):** drop shadows under the planes on the selection screen.
- **Change:** each jet's own shape, dark, half see-through and flattened to a third of its height, lies under it on the deck. The shadow is not touched by the grey of the jet not chosen.
- **Status:** Accepted

## D-787: Redline Zero: ships sink as they blow up — 2026-12-05
- **Decision (director):** all ships sink while they explode, before they are gone.
- **Change:** a gunboat or a patrol boat shot down no longer vanishes at once: it stays 2.2 s, heeling over and going down 1.5 under the surface, with small explosions and smoke as it goes, carried down the screen with the water (the bosses' way, D-677, in small). The battleship already did.
- **Status:** Accepted

## D-788: Redline Zero: two jets part in the take-off loop — 2026-12-05
- **Decision (director):** with two players, player 1 does the take-off flip moving diagonally left and player 2 right, so that they do not seem to fly into each other.
- **Change:** through the first part of the loop (from leaving the deck to a little past its top) each jet moves 1.4 aside, the first left, the second right, and they stay there when play begins: 2.8 apart, the second still astern.
- **Status:** Accepted

## D-789: Redline Zero: roof guns, bomber pairs, the raider's rush in, the citadel, round two, flashing bullets — 2026-12-05
- **Decision (director):** turrets on the tops of the buildings in stage 7; two bombers coming at once in stage 7 turned towards the middle and flew through each other (check the other pairs); raiders fly in much faster and slow down as they reach their place; the stage 7 boss needs more life; on the second time round, enemy bullets 1.5x as fast and enemies 1.5x the life; enemy bullets' cores flash white and yellow, to be followed on small screens.
- **Roof guns (a proposal):** a new enemy, `roof`: the AA gun (`turret_aa`, at 0.8 of its size) on a roof. A `roofs` wave puts one on the first row of buildings each side of the boulevard, its side first and the other 3.0 further up the route; five such waves in stage 7 (10.5, 26, 42.5, 57.5, 67 s, and the stretch's mirrored copies). 10 hit points, 600 points, a medal; it fires two balls at a time where its barrels point, which come round as the artillery's do. The sim knows where its building stands on the ground and how high the roof is (`g`, `roof_h`) and shows it where that roof is seen: further out and sliding by faster than the street. The view stands it on the nearest building of that row, at the roof's boulevard edge, and gives the sim that building's place and height (`place_roof`); with none near in the city a building is put up under it; outside the city it stands on the ground.
- **Bomber pairs (cause):** the first of a pair picked the way both turn, and "the first" was the one on the left. A stage's replayed stretch (D-675) is mirrored, so there the right-hand one came first and turned the way the last pair had, while its partner picked again: half the time they turned towards each other. Stages 4 to 7 all had it. Now the first to come picks, whichever side it is on. Tested: every pair of every stage as played, both ways of turning, never closer than 2.6.
- **Raider:** it shows up under the bottom edge as before and reaches its place 1.6 s later (`RAIDER_IN`, was about 4 s), at 17 u/s at first (was 3.4 all the way), slowing evenly to a stop. Supersedes D-736's steady 3.4 u/s.
- **Citadel:** 2100 hit points (was 1400).
- **Round two:** enemies already had half as many hit points again each time round (bosses too), so that stays. Bullets were 10 % faster each time round; now 1.5x from the second time round (then 10 % more each further time).
- **Bullets:** the enemy's balls and shells have their white heart turn yellow and back six times a second (`core_flash` in `bullet.gdshader`); the player's and the thrown-back ones are not changed.
- **Status:** Accepted

## D-790: Redline Zero: the two jets part further in the take-off loop — 2026-12-05
- **Decision (director):** the two jets still touched in the take-off loop; move them further apart.
- **Change:** each moves 3.0 aside through the loop (`TAKEOFF_PART`, was 1.4): 6.0 apart, where at the top of the loop, close to the camera, a jet is seen about 4.4 across. They stay that far apart when play begins. Supersedes D-788's 1.4.
- **Status:** Accepted

## D-791: Redline Zero: with two players, a boss's beams take turns — 2026-12-05
- **Decision (director):** in two-player mode the boss lasers must not always go for player 1.
- **Cause:** everything aims at the nearest jet (D-777), and player 2 flies astern of player 1, so the boss nearly always had player 1 nearest.
- **Change:** each beam is given a jet when it starts charging: the one the last beam did not go for (the first, either at random), skipping a jet that is down or out of the game. While it charges and burns, the boss follows that jet (the bosses whose beams track: the robot, the hovercraft, the citadel); the others' beams go straight down as before. One player alone gets them all. Its other attacks still go for the nearest jet.
- **Status:** Accepted

## D-792: Redline Zero: after the take-off loop the second jet comes up level with the first — 2026-12-05
- **Decision (director):** after the take-off flip player 2's jet should be nearer the middle of the screen; it stayed under the HUD.
- **Change:** on the deck the second jet still stands, takes off and lands 1.3 astern of the first (`TANDEM`, D-777); through the take-off loop it comes up to the first's line (`PLAYER_Y`), and in play that is the line either jet goes back to when not flown up or down, a new jet too. They fly level, 6.0 apart (D-790). For the approach and landing it drops back astern again.
- **Status:** Accepted

## D-793: Redline Zero: in the hangar only the player choosing moves the pick — 2026-12-05
- **Decision (director):** with two players, both players' buttons moved and confirmed the jet pick for each other.
- **Change:** the hangar still takes turns (player 1, then player 2, D-777), but on each turn it ignores the other player's buttons. Player 2's magna buttons now move the pick too. `start`, the cabinet's one shared button, confirms for whoever is choosing.
- **Status:** Accepted

## D-794: no flags = one screen and a gamepad; `--cabinet` = the pinball cabinet — 2026-12-06
- **Decision (director):** make the normal controller options the default when the game runs without flags; a flag starts it in pinball cabinet mode, with 3 screens and limited buttons.
- **Layout:** without flags `Config.layout()` is `single` (one screen, the full gamepad of D-560), whatever `display.layout` is saved. `--cabinet` (or the project setting `pingames/cabinet`) is the cabinet: the saved `display.layout` if it is `2screen` or `3screen`, else `3screen` (the director's saved `windowed` is a desk layout, so it no longer applies by itself). `--layout=...` still overrides both, for dev runs (`--layout=windowed` keeps the cabinet rules on one monitor). The default of `display.layout` is now `3screen`. The operator menu's LAYOUT row offers only 2 SCREENS / 3 SCREENS, and only in cabinet mode. Supersedes D-013's default.
- **Cabinet mode:** unchanged: every game playable with the flippers and LAUNCH (D-007), the cabinet's own button rules (D-022, D-189, D-546 ...).
- **Gamepad (one screen), the director's mapping; menus as before (Cross accepts, Circle goes back):**
  - **All games:** START in play opens QUIT GAME? at once (it was a 3 s hold, D-561, which still works); START again, Circle or Triangle closes it. Modules say when they are in play with `in_play()`.
  - **Redline Zero:** the jet always flies up and down as well (D-701's UP held is for the cabinet only). Cross is the roll (the tornado), Circle the bomb; L1 / R1 still drop a bomb (D-546). Supersedes D-560's Cross bomb and Circle roll on a pad, and D-558's START roll there. Two players the same (supersedes D-777's controls): each pad's Circle is its player's bomb, through a new per-player BACK (`p2_back`; keyboard S); in menus only player 1's Circle goes back.
  - **Tilt Breaker:** Cross is the weapon (the charge shot, D-264, as before); START no longer serves the ball in play (Cross does).
  - **Turbo Run** (one screen with a pad connected, not the touch overlay): no automatic throttle; R2 accelerates and revs on the grid (the stick and D-pad no longer rev, so steering on the grid does nothing to the needle, and nothing is locked at GO, D-131); L2 brakes (L1 too, D-256); Cross shifts (R1 too). The 4-button controls (D-189) are on from the start. Sim: `pedal`. Keyboard-only play on one screen keeps the old automatic throttle, as it has no accelerator; `--rc-autopilot` too.
- **Test:** no flags gives `single`, `--cabinet` a cabinet layout, `--cabinet --layout=windowed` windowed; with the pedal, steering doesn't rev, no throttle without R2, R2 accelerates.
- **Status:** Accepted (Circle as player 2's bomb, the operator row and the keyboard fallback are proposals)

## D-795: the mode is an operator setting; a keyboard accelerator for Turbo Run; two players as one — 2026-12-06
- **Decision (director):** two players use the same mapping as one player; the operator menu switches between one screen with the full gamepad and cabinet mode; racing on a keyboard gets an acceleration key, in the settings and the game.
- **Two players:** confirms D-794's proposal: in Redline Zero each player's Cross rolls and Circle (or L1 / R1) drops a bomb, as for one player.
- **Mode:** a new setting, `display.cabinet` (false by default: one screen, full gamepad). DISPLAY SETUP's first row is MODE: ONE SCREEN - GAMEPAD / PINBALL CABINET, applied with the other display rows (APPLY, kept after the 15 s confirm, D-029). CABINET LAYOUT (2 / 3 SCREENS, D-794) is next, used in cabinet mode only. Applying rebinds the pad (its mapping depends on the mode, D-256). `--cabinet` / `--cabinet=false` override the setting for one run; `--layout=...` still overrides both. Supersedes D-794's "only in cabinet mode" for the layout row.
- **Accelerator key:** a new action, `gas` (ACCELERATE (TURBO RUN) on the CONTROLS page, remappable), Up arrow by default; a pad's R2 is still read as an axis, so the action has no pad button. On one screen it is player 1's full accelerator, so keyboard play now uses D-794's controls too: no automatic throttle, Up accelerates and revs on the grid, Left Ctrl (left magna save) brakes, Space (LAUNCH) or Right Ctrl shifts. Supersedes D-794's keyboard fallback to the automatic throttle. Player 2 on the keyboard in a 2-player race has no accelerator key and keeps the automatic throttle. Cabinet mode doesn't use it. Not asked for in the first-run setup (D-379).
- **Test:** a saved cabinet mode uses the saved cabinet layout; `--cabinet=false` gives one screen; the accelerator's default key.
- **Status:** Accepted

## D-796: Redline Zero: player 1's score on the left; player 2 joins in mid-game — 2026-12-06
- **Decision (director):** in a one-player game of the shooter, player 1's score on the left; PRESS START blinking in blue where player 2's HUD goes; player 2 can join in mid-gameplay.
- **Score:** on one screen (the gamepad mode, D-794) player 1's score is at the field's top left, as in a game for two (D-785). Cabinet layouts keep it top right.
- **PRESS START:** in the title font, its red turned blue (red and blue change places, as player 2's green, D-785), where player 2's score goes (top right), blinking (0.6 s of each second, with `modulate.a`, D-096). Only while player 2 can join: in play, one player, one landscape screen and two pads connected (each player needs a stick, D-777). Proposal: not shown with one pad, where the pad's START is QUIT GAME? (D-794).
- **Joining:** START on another pad than player 1's, in play (the sim's PLAY: not on the deck, in the take-off or the landing). `CabinetInput` now notes which pad pressed each action (`press_pad`) and which last pressed one of a player's actions (`play_pad`, player 1's); the shell asks the game first (`start_in_play()`), and player 1's own START still opens QUIT GAME?. Player 2's pad is then theirs and player 1 keeps their own (`set_two_player(on, p1_pad, p2_pad)`).
- **The new jet (proposals):** the jet player 1 did not choose, in player 2's colours; three jets, a whole shield, the starting bombs and a full set of rolls, beside player 1 (3.0 to the side), safe for 2.6 s as after a respawn; PLAYER 2 / HAS JOINED! and the extra-life sound. Then everything is as in a game for two (D-777, D-785): two panels, two scores, no DMD. The score so far stays player 1's.
- **Dev:** `--ss-join-at=N`: player 2 joins N s into play, on the keyboard (A D, W, Q E, S); it also shows PRESS START before then.
- **Test:** no joining on the deck or in the take-off; the joined pilot's jet, jets, safety and place; only one can join; the game goes on with two.
- **Status:** Accepted

## D-797: Redline Zero: the jets hold their fire through the boss's WARNING — 2026-12-06
- **Decision (director):** the hero jets stop firing between the WARNING and the boss becoming active.
- **Change:** from the boss's arrival (`boss_warning`) until it is in place (`boss_ready`, the end of its `entering`), no jet fires: guns, wingmen and missiles. The top gun level's time (D-594) waits too. A boss already couldn't be hurt then (D-616). Firing starts again as soon as it is in place.
- **Test:** no shots while it comes in; shots once it is in place.
- **Status:** Accepted

## D-798: Redline Zero: the take-off engine on a roll can be heard — 2026-12-06
- **Decision (director):** play the take-off engine noise when a tornado (the roll) is used.
- **Cause:** the roll already played it (D-598), through the shared pool of 8 sound players; in a fight every one is busy with guns and hits, so the 2.2 s engine was cut off almost at once by the next sound. At the take-off nothing is firing, which is why it is heard there.
- **Change:** the roll's engine plays on a player of its own (`_roll_engine`), so nothing cuts it. A new roll starts it again.
- **Status:** Accepted

## D-799: Redline Zero: player 2's pad stays out until they play; a continue each, counted — 2026-12-06
- **Decision (director):** player 2 should not control player 1 or the menus while not in play; player 2 should be able to use a continue; continues in free play: 5 on easy, 3 on normal, 1 on hard, per player.
- **Player 1's pad:** with two or more pads, the pad that starts the game (from PRESS START) is player 1's alone, through the menus and the game: the others don't fly their jet or work the menus (`CabinetInput.set_solo_pad`; every pad's binding is given that device). Another pad's START is reported apart (`guest_start`) and brings player 2 in (D-796). In a game for two each pad has its player as before, player 1 keeping their pad. Back to any pad at the title screen. A game started from the keyboard locks nothing.
- **Continues, per player:** each player has their own. In free play: 5 on easy, 3 on normal, 1 on hard (`FREE_CONTINUES`), counted from the start of the game; with coins each continue costs a credit and there is no count. Supersedes D-785's one continue for everyone:
  - **Mid-game:** a player out of jets while the other flies on sees PRESS START blinking blue under their score; START from their pad brings them back.
  - **GAME OVER:** CONTINUE? counts down as before (while anyone can continue); whoever presses (LAUNCH or START) comes back and the game goes on; the other, if out, can come back later with START as above.
  - **A continue:** three jets, a whole shield, at least the starting bombs and a roll, safe for a moment; that player's points start again from nothing (their best is kept for the table, D-785). The GAME OVER screen shows each player's CONTINUES LEFT in free play.
  - Player 2's first join (D-796) is not a continue.
- **Test:** only a pilot out of jets can continue; a mid-game continue; after GAME OVER only the one who continues is back; the free play counts.
- **Status:** Accepted

## D-800: Redline Zero: an easier normal — 2026-12-06
- **Decision (director):** easy is good; the current normal is closer to what hard should be. Adjust normal.
- **Change:** normal is now halfway between easy and D-772's normal: damage taken 0.85 (was 1.0), enemy bullet speed 0.88 (0.95), enemy fire rate 0.78 (0.95), enemy hit points 0.68 (0.85), side flights 1.5x as far apart (1.2), a roll back every 6.5 s (8.0); two rolls held as before. Easy and hard are unchanged.
- **Status:** Accepted (the values are a proposal, for the director to play)

## D-801: Redline Zero: PRESS START in the panel's place; a jet chosen on joining or continuing — 2026-12-06
- **Decision (director):** PRESS START (to join or to continue) is shown at the bottom where the HUD is, not at the score. When a player joins or continues they choose one jet or the other, with a picture of each and its name.
- **PRESS START:** in the middle of that player's panel (player 2's place mirrors player 1's before they join; over the dimmed panel of a player out of jets), smaller (46 px) so that it fits inside the frame. Supersedes D-796's and D-799's places at the score. `Hud.slot_rect(i)` gives the place.
- **Choosing the jet:** START (or, after GAME OVER, LAUNCH / START) opens a box above that player's panel: PLAYER N in their colour, the two jets' pictures (the hangar's, D-783) with their names, the chosen one framed in the player's colour, the other greyed as in the hangar (D-780). Their flippers (D-pad, stick) or magna saves choose, LAUNCH (Cross) or START flies; after 10 s (`PICK_SECONDS`, counted down in the hint) it flies by itself. The game goes on meanwhile; after GAME OVER the countdown waits. A join chosen on a deck or in a landing flies in once play goes on. The first choice offered: for a join, the jet player 1 doesn't fly; for a continue, the player's last jet. Supersedes D-796's automatic choice.
- **While player 2 chooses on joining,** their pad already drives player 2's actions only; player 1's jet answers player 1's pad alone (stick included).
- **Status:** Accepted (the box's look and the 10 s are proposals)

## D-802: Redline Zero: explosions 15 % quieter — 2026-12-06
- **Decision (director):** make the explosions in Redline Zero 15 % quieter.
- **Change:** every explosion (the director's recordings, small and big, D-603) plays at 0.85 of its amplitude (`BOOM_DB` = -1.41 dB). The bomb's own blast sound (`ss_bomb`) is unchanged.
- **Also:** the shared sound players now reset their volume for each sound, as they already reset their pitch (D-601), so a quieter explosion doesn't make the next sound on that player quieter too.
- **Status:** Accepted

## D-803: Redline Zero: explosions another 15 % quieter — 2026-12-06
- **Decision (director):** make the explosions another 15 % quieter.
- **Change:** 0.85 of D-802's level: 0.72 of the recordings' amplitude (`BOOM_DB` = -2.82 dB). The bomb's blast is still unchanged. Supersedes D-802's level.
- **Status:** Accepted

## D-804: Redline Zero: the bomber's engines stream sparks — 2026-12-06
- **Decision (director):** jet streams from the bomber's engines, in the same style as the other bigger planes.
- **Change:** the flying wing's and the raider's exhaust (D-738, D-747) from the heavy bomber's two jet nacelles, at 0.8 of its size. Measured on the model (a top and a rear view rendered in Blender): their back ends at x ±0.49, 0.1 up, 0.31 back (`BOMBER_NOZZLE`). The model sits tail first (D-689), so the streams are turned to blow the other way.
- **Status:** Accepted

## D-805: Redline Zero: the director's paintings beside the field — 2026-12-06
- **Decision (director):** use wall1 and wall2 (`PinGamesAssets/shooter`) to fill the black areas around the play area.
- **Change:** on a screen wider than the field (one landscape screen), the plain dark sides (D-555) are the director's paintings: `wall1.jpg` on the left, `wall2.jpg` on the right. Each fills its side and is cut to its shape from its middle (on 32:9 a band across the picture, on 16:9 a strip down it). Proposals: at 0.85 brightness so the field stands out, and a soft dark shadow, about 40 px, along the field's edge. Cabinet layouts have no sides and are unchanged.
- **Status:** Accepted

## D-806: Tilt Breaker on one screen: the play area on the left, the BACKGLASS and DMD on the right; thinner frames — 2026-12-06
- **Decision (director):** in Tilt Breaker put the backglass and the DMD on the right and the gameplay area on the left; the frames round them 50 % thinner.
- **Layout (landscape single screen, side panels, D-265):** the play area starts a small gap (2.5 % of the width) from the left edge. Everything right of it is one column: the BACKGLASS above the DMD, both the same width, as wide as the column allows while the two fit in 92 % of the height, centred in it. `Screens.want_play_left()`; `Screens.play_center()` says where the play area's middle is.
- **How:** the game's camera moves right by as much (`h_offset`), so the whole 3D scene, the earth under the field included, sits further left. On 32:9 the earth now ends under the panels (it never covered a 32:9 screen's whole width; the stars show beyond it as before).
- **Frames:** the circuit frames round the BACKGLASS and the DMD are half as thick in this layout (1.3 % of the height, at least 4 px; were 2.6 %, D-276).
- **Unchanged:** other games' side panels (Redline Zero, the well), cabinet layouts.
- **Status:** Accepted

## D-807: New logos for Tilt Breaker and Turbo Run — 2026-12-06
- **Decision (director):** `tilt_breaker_logo2.png` and `turbo_run2.png` are the games' new logos, everywhere, the DMD included.
- **Logos:** each becomes the game's `logo.png` (trimmed, 1200 px wide; `prepare_logos.py`), so the picker, attract pages and game screens that show it all change. Originals in `assets/source/<game>/`.
- **DMD (proposal):** both logos shrunk to 32 dots were unreadable (the picture swallows the words), so each DMD logo is the title redrawn as dot lettering, two words one over the other, coloured as the logo has them (Tilt Breaker: TILT orange to gold, BREAKER teal to violet, a dark teal outline; Turbo Run: magenta to orange to yellow, a chrome outline). `scripts/tools/make_dmd_wordmark.py`.
- **Not changed (yet):** the logo painted into each game's BACKGLASS art; Turbo Run's 8-BIT and 16-BIT pixel logos (`logo_8.png`, `logo_16.png`, D-390, finished by hand) still show the old logo.
- **Status:** Accepted

## D-808: Redline Zero: a simpler panel for two players on a narrow screen — 2026-12-06
- **Decision (director):** on a screen narrow enough to show the radar (D-729: a 9-wide slice of the field), the bottom HUD has no room for two players' panels; it needs a simplified one.
- **Change (proposal):** there, each player's panel is a smaller one (300 x 104 units at 1.55, against 430 x 104 at 1.3): on top the shield's three cells and the spare jets (jet x N); under them a bomb and "xN", the gun's steps (smaller), and the hurricane and "xN" for the rolls. Counts instead of a place for each bomb and roll; a red count at none. Same frame, grid and player colour bar. The PRESS START place (D-801) follows the same size. Wide screens and one player unchanged.
- **Status:** Accepted

## D-809: Redline Zero: two players on a narrow screen keep inside it — 2026-12-06
- **Decision (director):** when the screen is narrow (the radar's slice) and two are playing, neither player may leave the visible area.
- **Change:** with two jets in play and the view a slice of the field, each jet stops 0.7 units inside the slice's edges (`Sim.VIEW_EDGE`). The view still follows the middle between the two (D-777), so one jet can only take the view along as far as the other lets it. One player alone, or a wide screen (the whole field), is unchanged.
- **Status:** Accepted

## D-810: The director's updated VPin Games logo — 2026-12-06
- **Decision (director):** import the updated `vpingames.png`.
- **Change:** `scripts/tools/prepare_shell_logo.py` run again on it: the title screens' `textures/shell/logo.png` (1280 px wide) and the app icons (`app_icon_512/180/144.png`, the logo on a dark rounded tile) are made from the new logo; the original is kept in `assets/source/shell/`. No code changes.
- **Status:** Accepted

## D-811: Turbo Run: each player picks their own car — 2026-12-06
- **Decision (director):** in the two-player car selection, both controllers decided for both players; each must choose only their own.
- **Change:** the pad that confirms 2 PLAYERS becomes player 1's, the other pad player 2's (as Redline Zero's join, D-799: `set_two_player(true, play_pad)`). While player 1 chooses, player 2's buttons do nothing (as before); while player 2 chooses, player 1's buttons do nothing, except BACK (Circle), which still returns to player 1's choice. The radio is still tuned by either.
- **Status:** Accepted

## D-812: Redline Zero: the radar in the middle; joining on a narrow screen — 2026-12-06
- **Decision (director):** put the radar in the horizontal centre of the screen, so it doesn't touch the scores. It must be possible to join on a narrow screen (until now the window had to be widened to join, then narrowed again). Turbo Run may stay one player on narrow screens.
- **Change:** the radar (D-556) is centred across the field, at the same height. Redline Zero offers two players (at the start, and P2 joining mid-game) on any one-screen layout with two pads, narrow or portrait windows included: there the two share the slice (D-809) with the simpler panels (D-808). `CabinetInput.two_player_possible()` (landscape only) is unchanged for the other games.
- **Status:** Accepted
- **Also (D-812):** one player on a narrow screen: the blinking PRESS START (D-801) sits in the room right of player 1's panel (player 2's panel place would lie over player 1's there).

## D-813: Turbo Run 2P: the race position in the corner beside the DMD — 2026-12-06
- **Decision (director):** move the 1ST / 2ND to the corner of each player's half right of its DMD (the director's marked box).
- **Change:** in each half, 1ST / 2ND (the title font at 3, against 5) is centred in the space between the DMD's right edge and the half's right edge (40 in from it, clear of the split line's flag), as tall as the DMD. The big one under the DMD keeps its place, unseen, so STAGE and SCORE don't move. Landscape halves (32:9), where the position already sits in the left column beside STAGE and SCORE, are unchanged.
- **Status:** Accepted

## D-814: Turbo Run 2P: STAGE and SCORE under the position, all 20 % smaller — 2026-12-06
- **Decision (director):** move the stage and score text under the position (D-813); make all that text 20 % smaller.
- **Change:** in the corner column beside each half's DMD: the position (level with the DMD), then STAGE, SCORE and the score (and the drift points), centred in the column. Their font sizes are 0.8 of what they were (`CORNER_TEXT`). Landscape halves (32:9) keep D-401's layout and sizes; going back there puts everything back.
- **Status:** Accepted

## D-815: Redline Zero: two on a narrow screen: an edge takes the view along — 2026-12-06
- **Decision (director):** with the view at the right, P2 in the middle and P1 flying left, P1 must be able to take the view left until P2 reaches the right edge (it stopped: the view only followed the middle between the two, D-777, which stayed inside its lead).
- **Change:** while a jet flies against the shared slice's edge (D-809), the view moves that way as far as keeps the other jet inside the far edge (0.7 in, `VIEW_EDGE`); otherwise it follows the middle as before. Never past the field's edges.
- **Status:** Accepted

## D-816: Turbo Run 2P: the corner text mirrored about the split line — 2026-12-06
- **Decision (director):** align the position, stage and score right for P1 and left for P2, symmetrically.
- **Change:** player 1's corner column (D-813, D-814) stays right of its DMD, its text right-aligned; player 2's moves left of their DMD, its text left-aligned: both against the split line (40 in from it), mirror images.
- **Status:** Accepted

## D-817: Redline Zero: the shared view moves smoothly, before the edge — 2026-12-06
- **Decision (director):** the view following a jet pushing the edge (D-815) stuttered; start moving it when the jet comes near the edge, without waiting for it to touch it.
- **Change:** in play, two sharing a narrow screen: a jet flying towards its edge within a band 1.5 wide inside the edge limit (`VIEW_SOFT`) carries the view with it, keeping itself at the band's inner line: the view moves at the jet's own pace (it no longer catches up from behind, which stopped the jet at the edge every frame). As before, only as far as keeps the other jet inside the far edge, and never past the field's edges; two pulling opposite ways leave it where the middle puts it. Replaces D-815's push at the edge.
- **Status:** Accepted

## D-818: The menu remembers the last game between runs — 2026-12-06
- **Decision (director):** remember the last game opened in the main menu between runs.
- **Change:** starting a game from the menu saves its id as `operator.last_game` in the settings file; on the next run the menu opens with that game selected (the first game if it is unset or no longer exists). Within a run the menu keeps its own selection as before. Games started with `--game` (and dev runs) don't change it.
- **Status:** Accepted

## D-819: Redline Zero: no jump when the second jet joins the push — 2026-12-06
- **Decision (director):** with one player already pushing on the edge, when the other starts moving that way the scroll jumped for a moment.
- **Cause:** the jet held at the edge had no speed, so it stopped counting as pulling (D-817); when the other jet's move let it go, the view was pulled 1.5 at once.
- **Change:** a jet pulls the view while its player steers towards the edge (`Pilot.steer`), held at it or not; and while a jet carries it the view moves at most 14 u/s (`VIEW_FOLLOW`, a little more than the fastest jet's 11.9), so it never jumps.
- **Status:** Accepted

## D-820: A Mac tester build — 2026-12-06
- **Decision (director):** publish a version for modern Macs.
- **Build:** new export preset "macOS": a universal app (Apple silicon and Intel; macOS 11+ on Apple silicon), `VPin Games.app`, the same content and `single` feature as the Windows build, without `native/` (the LeiaSR extension is Windows-only; `Stereo` checks for its class first). The macOS export template was taken from the official 4.7.2 templates package (only `macos.zip`, as D-268 allows).
- **Signing:** ad-hoc (Godot's built-in signer), not notarized: there is no Apple Developer account. Testers open it once through System Settings > Privacy & Security > Open Anyway (or remove the quarantine flag); the zip's `README.txt` says how.
- **Distribution:** `PinGames-mac-tester-<date>.zip` (the app and the README) on a GitHub pre-release, as the PC builds (D-268). Settings and scores: `~/Library/Application Support/PinGames`.
- **Untested here:** built on Windows; no Mac to run it on.
- **Status:** Accepted

## D-821: Tilt Breaker on one screen: menus and texts over the play area, clear of the panels — 2026-12-07
- **Problem (director):** on a narrow landscape window the BACKGLASS and DMD (on the right since D-806) covered the menus, and the logo ran under them.
- **Cause:** the menus, the attract logo, READY!, DANGER, the 2P bars and the game over text were centred on the whole window; the play area had moved left (D-806). The logo (760 px) is also wider than the room left of the panels on a narrow window.
- **Change:** they all go into one holder (`_play_ui`, `add_to_play()`), centred on the play area (`Screens.play_center()`), as wide as the room between the window's left edge and the panels allows (`Screens.panels_x`, set by the layout), less 2 % each side. When the widest thing in it needs more room, the holder is laid out larger and scaled down, so the logo and menus shrink to fit instead of running under the panels. Without the right-hand panels (cabinet, portrait) it covers the whole TABLE as before.
- **Checked:** screenshots at 1450x1330 (the director's window: attract, READY!), 16:9 and 32:9 (attract: the logo is now centred over the play area, a little smaller on 16:9 and 32:9 too).
- **Status:** Accepted

## D-822: Up and down move the menus laid out top to bottom — 2026-12-07
- **Decision (director):** gamepad users can move menus with up and down when the options are above and below each other, not only with left and right.
- **Change:** two new actions, `up` and `down` (D-pad or left stick; Up and Down keys), extras like the magna saves: no game needs them (D-007). Only menus whose choices sit one over another listen to them: the shared settings menu list (`core/ui/menu.gd`, moving between items, not changing a value), Tilt Breaker's difficulty and 1 PLAYER / 2 PLAYERS, Redline Zero's select, Turbo Run's players and graphics choices, the well's select. Side-by-side menus (the game picker, QUIT GAME?, the hangar, stage and level pickers, the revive pick) keep left and right only.
- **Slanted stick:** pushed on the slant it gives both a side and up or down; while left or right is held, up and down are ignored (in a list top to bottom, LEFT then DOWN would cancel out).
- **Status:** Accepted

## D-823: A gamepad moves the menus laid out top to bottom with up and down only — 2026-12-07
- **Decision (director):** on vertical menus, don't use left and right to move them, just up and down (gamepad).
- **Change:** in the menus D-822 lists, left and right from a gamepad on one screen (D-pad or stick) no longer move the choice (`CabinetInput.pad_side()`); up and down do. Side-by-side menus are unchanged.
- **Kept (D-007):** the keyboard, touch and a cabinet's buttons still move them with left and right (touch and a cabinet have no up or down). L1 / R1 (the magna saves) still move them too.
- **Also:** D-822's slanted-stick rule is gone: with left and right ignored there, a slanted push simply counts as up or down.
- **Status:** Accepted

## D-824: HOW TO PLAY: a shared tutorial player and drawn button prompts — 2026-12-07
- **Decision (director):** every game gets a HOW TO PLAY: a non-interactive 1P demo at the start of each game (even when two play), skipped by holding any key or button for 3 seconds, showing the real keys or buttons for the layout and the controller, with text in the game's font and "hold (accept) to skip".
- **Framework (`core/tutorial.gd`):** a full-rect overlay a game fills with steps (words as tr keys, the buttons to show, a time, `enter` / `tick` callables that drive the game's own sim). It shows HOW TO PLAY, a dot per step, the words on a dark see-through panel in the game's font, the buttons under them (lit while the demo presses them, `press()`), and HOLD (accept) TO SKIP with a bar that fills while anything is held. The press that started the game must be let go before holding counts. At the end, or on a skip, it mutes input until everything is released, so the held button doesn't reach the game.
- **Controls (`core/controls.gd`, `core/ui/control_prompt.gd`):** the device is the cabinet (any layout but one screen), a gamepad on one screen (PlayStation shapes or Xbox letters, by the pad's name), the keyboard, or touch. Each action is drawn as that device's real control: the cabinet's round buttons with their names, the D-pad arm, ✕ / ○ / △ or A / B / Y, L1 / LB, R2 / RT, OPTIONS / MENU, or the bound keyboard key (read from the bindings, so a remapped key shows as remapped). Dev: `--tut-device=` forces one; `--no-tutorial` skips the tutorials.
- **Status:** Accepted

## D-825: The operator can turn the HOW TO PLAY tutorials off — 2026-12-07
- **Decision (director):** an option in the operator menu disables all the tutorials; otherwise they play every time a game starts.
- **Change:** OPERATOR > GAMEPLAY > HOW TO PLAY: ON / OFF (`operator.tutorials`, on by default). Every game asks `Tutorial.enabled()` (`core/tutorial.gd`), which is also false for a dev run with `--no-tutorial`.
- **Status:** Accepted

## D-826: Neon Maw: HOW TO PLAY — 2026-12-07
- **Context (director):** "Maw is your game, decide yourself the tutorials needed." The framework is D-824; off with D-825.
- **Proposal (for the director):** six steps, 36 s, a 1P demo on a well-1 ring driven through the real sim:
  1. STEP ROUND THE RIM / YOUR GUN FIRES BY ITSELF (the flippers, 6 s)
  2. PRESS BOTH TOGETHER / TO FLIP ACROSS THE WELL (both flippers, 5 s)
  3. SHOOT THEM BEFORE THE RIM / ON THE RIM THEY HUNT YOU (a walker reaches the rim and takes the rider, 6 s)
  4. SHOT THINGS DROP CORES / DIVE TO SMASH AND TAKE THEM / CORES RAISE THE MULTIPLIER (LAUNCH, x6, 6.5 s)
  5. A DIVE NEEDS A FULL CHARGE / COMING UP CLEARS THE RIM (LAUNCH, two walkers blown away, 6 s)
  6. CLEAR THE WELL TO WARP / HOW DEEP CAN YOU GO? (the warp, 6.5 s)
- **Left out:** spitters, mines, darts, twins and THE WARDEN: each first appears in its own well, which introduces it.
- **How:** the demo's well has no wave of its own; each step sets out what it needs and the demo's presses. The HUD shows only the dive charge and the multiplier; the DMD says HOW TO PLAY. The words sit over the top of the rim (the flip step's in the middle). It plays after the mode is chosen; the chosen mode then starts on a fresh sim. Skipped when the tutorials are off and with `--nm-skip-intro`. Dev: `--tut-step=N` (1-based).
- **Framework fixes found here (D-824):** a step's old words and buttons are taken out before the panel is sized (a step without buttons kept the last one's height); `begin(from)` starts at a later step; `skip_px` sizes HOLD … TO SKIP (Neon Maw: 36).
- **Status:** Proposed (the step choices are the director's to confirm)

## D-827: Redline Zero: HOW TO PLAY — 2026-12-07
- **Decision (director):** a HOW TO PLAY (D-824) explaining moving, the guns firing by themselves, the barrel roll (safe, throws bullets back, recharges), the bomb, the items (all in one step) and landing.
- **Demo:** after the last menu choice (the hangar), before the take-off; one jet, even when two play. A sim of its own (stage 1 at sea, already in the air, no stage script, nothing can hurt the jet) flown by a script through the real sim and view, in seven steps, about 45 s:
  1. moving: four directions with a pad (D-794), left and right otherwise;
  2. YOUR GUNS FIRE BY THEMSELVES: a V of fighters shot down;
  3. A BARREL ROLL MAKES YOU SAFE / AND THROWS BULLETS BACK: rolling (D-558) through a helicopter's aimed volleys, which bounce back (D-659);
  4. ROLLS RECHARGE IN N SECONDS (the difficulty's real cooldown, D-661, D-664), then rolling again;
  5. DROP A BOMB TO CLEAR THE SCREEN / YOU ONLY HAVE A FEW: two helicopters, fighters and their bullets wiped out (D-604, D-657);
  6. all six items in a row with their names (D-679), caught one by one;
  7. AFTER EACH BOSS YOU LAND / LINE UP WITH THE DECK FOR A BONUS: a real perfect landing on the carrier.
- **Controls shown:** a pad: the D-pad, Cross / A rolls, Circle / B or R1 / RB bombs; the keyboard: left and right, the LAUNCH key rolls, BACK or the right magna key bombs (the bound keys); the cabinet: the flippers, START rolls (D-558), LAUNCH bombs (D-560).
- **Words:** in the game's message font, under the DMD or the radar and over the player's panel. The demo's own big messages, landing jingle and score report are kept quiet.
- **After:** the demo's enemies, items, effects, marks and sounds are cleared and the game starts from a new sim exactly as chosen (one or two players, their jets); the ground carries on where the demo left it.
- **Off:** D-825, `--no-tutorial`, `--ss-skip-intro`. Dev: `--tut-step=N` (1-based).
- **Not checked:** touch; sound (six pickup voices within about 3 s in step 6 may overlap); a whole run start to finish in one go.
- **Status:** Accepted (texts and timings are proposals)

## D-828: Turbo Run: HOW TO PLAY — 2026-12-07
- **Decision (director):** a HOW TO PLAY before each race (D-824): rev, the perfect shift, accelerate and brake (or the automatic throttle), steering, the clock and checkpoints; in a pursuit, the clock and stopping the reckless driver.
- **When:** after the radio (the last menu), every race, before the countdown. Off with D-825, `--no-tutorial` or `--rc-skip-intro`.
- **Demo:** a 1P race (even when two play) through the real sim, HUD and DMD, with scripted presses that light the shown buttons. The controls shown follow the device: a pad or keyboard (accelerator, brake and shifter, D-794, D-795); a 4-button cabinet (automatic throttle, left magna save brakes, right magna save shifts, D-189); 2 buttons or touch (automatic throttle with auto-brake, both flippers held to shift, D-103).
- **Steps:** rev on the grid (the needle held in the green: a flying start); a perfect shift; accelerate, then brake (2 buttons: the car accelerates by itself and slows in bends); steer round a slow car; then a checkpoint just ahead with the clock low, which it puts back up. A pursuit ends instead with catching the reckless driver (low clock, +30 s when the chase comes on) and ramming it (BUSTED, +60 s, the arrest). About 18 to 21 s, 28 s for a pursuit.
- **Staging:** the same traffic every time, daylight, dry, stage 1; no nitro, speed cameras or helicopter; no score sent to the shell. The race's centre messages show lower while the words are up.
- **After:** the race starts as chosen (2P, pursuit) from a fresh sim; the demo's messages, radio voice, helicopter and effects are cleared.
- **Layout:** in the HUD's 16:9 area, under the DMD on a landscape screen; on a portrait TABLE between the clock and the gauges. The words are in the title font of the graphics mode (HD, 16-BIT, 8-BIT, D-384).
- **Also (D-824):** HOLD … TO SKIP has a dark backing of its own and white words (grey on the road could not be read); touch shows each magna save's own name.
- **Not checked:** touch; the easy and hard cars (their shift timing differs a little); a 16:9 portrait single screen; sound.
- **Status:** Accepted

## D-829: Tilt Breaker: HOW TO PLAY — 2026-12-07
- **Decision (director, D-824):** a HOW TO PLAY showing the ship and some bricks, moving left and right, launching the plasma ball, the aim (break all the bricks), the blaster, a power-up, and enemies that fly down and destroy the ship on contact.
- **When:** after the difficulty is confirmed, before the intro; 1P even when two play. The DMD says HOW TO PLAY / TILT BREAKER; input is ignored (the shell still handles EXIT); `in_play()` is false. Off with D-825, `--no-tutorial`, `--tb-skip-intro`.
- **Demo:** the game's own sim is set aside; a fresh 1P sim runs the real view: a 4-row rack, a steady plasma (speed 8), no random enemies or capsules, lives that never run out, and a ship driven by scripted inputs (it goes where the plasma will land). Steps, about 37 s:
  1. MOVE THE SHIP LEFT AND RIGHT (5 s);
  2. LAUNCH THE PLASMA BALL TO START (4 s);
  3. BREAK ALL THE BRICKS / KEEP THE PLASMA BALL IN PLAY (6 s);
  4. HOLD TO CHARGE THE BLASTER / LET GO TO FIRE (7.5 s: two level-2 shots, each right after a bounce);
  5. CATCH A CAPSULE FOR A POWER UP / TRIPLE LASER FIRES THREE BOLTS (8 s: a Triple Laser drops beside the ship, is caught, then fired);
  6. ENEMIES FLY DOWN AT YOUR SHIP / ONE TOUCH DESTROYS IT (6.5 s: an enemy leaves a wormhole under the bricks and dives into the ship; the sim steps it as still in its wormhole until it is near the ship, so the plasma can't shoot it first; the ship explodes and comes back).
- **Controls shown:** one screen: steer and LAUNCH (hold to charge); a cabinet: LEFT / RIGHT FLIPPER, and HOLD BOTH TO CHARGE THE BLASTER with both flippers. They light with each scripted press.
- **After:** the demo's enemies, capsules, bolts, balls, shots, charge sound and the ship's view state are cleared; the game's sim comes back and the game starts as chosen (two players switched on only now) from a clean state. The demo's points never reach the score.
- **Not checked:** touch; sound; a screenshot of the 2P game after the demo (traced: intro, then play).
- **Status:** Accepted

## D-830: HOW TO PLAY: the skip prompt only while a key is held, in the corner; 2 seconds — 2026-12-07
- **Decision (director):** only show the hold-to-skip prompt when a key is pressed, in the bottom right corner of the screen; the hold to skip is 2 seconds.
- **Change (`core/tutorial.gd`):** HOLD (accept) TO SKIP is hidden; it fades in while any key or button is held (its bar filling) and fades out after it is let go. It sits in the bottom right corner of the screen (the game's viewport, which is the whole window on one screen), whatever area or scale the game gives the tutorial. `SKIP_HOLD` is 2 s (D-824: 3).
- **Status:** Accepted

## D-831: Redline Zero: the demo's jet flies higher — 2026-12-07
- **Decision (director):** the jet in the HOW TO PLAY (D-827) needs to be a bit higher on the screen.
- **Change:** the demo's jet line is `TUT_JET_Y` 3.2 (about 70 % down the screen; the game's line is 4.8, 80 %), for the whole demo (the items come down to it there too). The words of the fire, roll, recharge and bomb steps sit in the middle (0.48), between the enemies above and the jet; the items and landing steps keep theirs (0.3). Play is unchanged.
- **Status:** Accepted

## D-832: Turbo Run: the pursuit demo's road is kept clear — 2026-12-07
- **Problem (director):** at the end of the pursuit HOW TO PLAY (D-828) the police car crashed into a truck.
- **Cause:** after the bust the demo's car drives on flat out, into the traffic ahead.
- **Change:** in the two pursuit steps, traffic from 30 m behind to 400 m ahead of the demo's car is taken off the road each frame (the speeder is not traffic and stays).
- **Status:** Accepted

## D-833: Neon Maw: a gamepad flips with up — 2026-12-07
- **Problem (director):** the flip across the well (left and right together, D-654) is impossible on a gamepad: a D-pad can't press both sides at once.
- **Change:** in play, up or down (the D-pad or stick, D-822's actions; the Up and Down arrow keys too) flips across the well, as both sides together do. Left and right together still flip (keyboard, cabinet, touch; L1 + R1 on a pad). The HOW TO PLAY's flip step (D-826) says PRESS UP / TO FLIP ACROSS THE WELL with the D-pad's up on a pad; elsewhere it is unchanged.
- **Status:** Accepted

## D-834: HOW TO PLAY ends with a fade to black — 2026-12-08
- **Decision (director):** when a tutorial ends, fade to black before fading into the game, so the player sees the tutorial is over.
- **Change (`core/tutorial.gd`):** at the end, or on a skip, the game's screen (its viewport, on a canvas layer over its HUD) fades to black in 0.45 s while the demo plays on under it; then `finished` fires and the game sets itself up for play behind the black, which fades away in 0.6 s. Every game gets it. The DMD and BACKGLASS (their own screens or boxes) don't fade.
- **Status:** Accepted

## D-835: Redline Zero: the generated buildings keep more triangles — 2026-12-08
- **Problem (director):** some buildings had broken geometry (the desert's hangar: its roof in dark strips).
- **Cause:** `prepare_shmup_jets.py` collapse-decimated D-651's generated buildings from about 40,000 triangles to 2,000 to 5,000, which tore their texture seams and shading (the lesson of D-090). Worst: the hangar (2,000) and the bunker (2,500); the snow cabin's roof jagged.
- **Change:** prepared again from the same sources with 12,000 triangles for the hangar, bunker and snow cabin, and 8,000 for the three ruins (the city shows many). Before/after renders checked in Blender; the hangar in the desert checked in the game. Textures are unchanged. D-776's props (pumpjack, fuel depot, radar dish, watchtowers, temple ruin, oil rig) were baked onto their own low meshes, not decimated, and look clean: left as they are. The trees, palms, cacti and rocks keep their low counts (hundreds on screen).
- **Status:** Accepted

## D-836: Tilt Breaker on a wide screen: the play area in the middle — 2026-12-08
- **Decision (director):** if the screen is wide enough, centre the play area and put the DMD and BACKGLASS on the right, rather than the play area at the left with so much empty space.
- **Change (`Screens.play_center()`):** the play area (D-806) now sits as far towards the middle as still leaves the BACKGLASS and DMD on its right their full height: centred on a wide screen (32:9), at the left as before on a 16:9 one, in between on screens between those. The panels stay centred in the space on the right; the game's camera and its menus (D-821) follow `play_center()` as before.
- **Status:** Accepted

## D-837: Tilt Breaker 2P: the energy bars drawn with sprites — 2026-12-08
- **Decision (director):** each player's power bar on the TABLE (two players) should look as detailed as the rest of the games, with sprites, not a flat rectangle.
- **Change:** `scripts/tools/gen_tb_energy_bar.py` draws three sprites (`assets/textures/breakout/hud/`): a gunmetal casing with a bevel, rivets and a dark glass recess (a nine-slice), a glossy cell, and a round badge, the last two in greys for the game to tint. Each bar: the badge on the outer side with the player's number in the game's metal font, and the casing holding 12 cells, filling from the badge's side; the cells in the player's colour (blue, orange) or the power-up's while one is on, the last one part lit, the empty ones dim glass; below a quarter they blink red. The power-ups in play are written over the casing, in the same colour. Same places as before (the play area's bottom corners); D-287's DMD bars are unchanged. Proposal: for the director to judge.
- **Status:** Accepted

## D-838: Tilt Breaker on one screen: smaller panels; the skip prompt clear of them — 2026-12-08
- **Decision (director):** the BACKGLASS and DMD on the right of the play area 20 % smaller; the HOW TO PLAY's skip prompt was drawn under the DMD.
- **Change:** the panels beside the play area (D-806) are 80 % of the most that fits (`PLAY_LEFT_PANELS`); with D-836 the play area moves that much further towards the middle. The skip prompt (D-830) sits at the bottom right of what is left of the screen, left of the panels (`Screens.panels_x`), not in the screen's corner under the DMD.
- **Status:** Accepted

## D-839: One tester release for PC, Mac and Android — 2026-12-08
- **Decision (director):** publish the Mac, Android and PC versions together in a single release on the repo.
- **Release:** one GitHub pre-release, `tester-2026-12-08b`, holds the Windows zip (D-268/D-270), the Mac zip (D-820) and the Android APK (D-180, debug-signed for sideloading, as `build_android.ps1` builds it). It replaces the separate PC and Mac releases (D-268, D-820) from here on. The APK is also copied to the NAS (D-181).
- **Status:** Accepted

## D-840: The touch overlay is a virtual gamepad — 2026-12-08
- **Decision (director):** give the Android version proper touch controls: a sliding analog stick at the bottom left, A and B at the bottom right, START and BACK in the horizontal middle, one each side; adapted to the phone's layout, with a modern translucent look. Supersedes D-282's flipper areas and its floating EXIT and LAUNCH (and D-281's EXIT in the corner).
- **Where:** the overlay of the single layout (`core/ui/touch_pad.gd`, made by `TouchControls`), so the browser build on a phone gets it too. The old side-column `web` page layout is unchanged.
- **Stick:** a touch anywhere in the lower left of the screen (the left half, under 45 % of the height in portrait, 30 % in landscape) puts the stick under the finger; sliding past its rim drags the base along, so it never loses the finger; let go, it glides back to its resting place. It works as a pad's left stick (D-560): LEFT / RIGHT / UP / DOWN past half way (let go under 40 %), and an analog value (15 % dead zone) in `CabinetInput.touch_stick`, which `steer_axis()` and `lift_axis()` read as player 1's stick. So Tilt Breaker's paddle, Turbo Run's steering and Redline Zero's jet follow it in proportion, and Neon Maw flips with up (D-833).
- **Buttons:** A = LAUNCH (a pad's Cross), B = BACK (Circle: Redline Zero's bomb, cancel in menus), START = START, BACK (the capsule) = EXIT (Triangle: leaves a game, asking first). A finger sliding from one button to the next presses the next; a tap vibrates 12 ms. The magna saves still have no touch control (D-007).
- **Turbo Run:** on touch it stays in the 2-button mode (automatic throttle, D-283), but a stick can't hold both sides, so A shifts gear (`Sim.touch_shift`). Its touch help says so, and its HOW TO PLAY shows A for the shift.
- **Layout:** sizes follow the screen's short side (the stick a little larger held upright); the controls keep clear of the edges and of the display's cut-outs and rounded corners (the safe area, when the window is the whole screen). A sits low and in from the edge with B up to its right, as on a pad. BACK and START sit at the bottom, either side of the middle, sized to their words and narrowed if the stick or A would be in the way.
- **Look:** frosted glass: a dark see-through fill, a thin bright rim and a highlight along the top; the letters in white with a hint of the button's colour (A green, B red). A held button sinks a little, fills with its colour and glows; the stick's knob lights blue and the arrowhead it points to lights. For a few seconds as a game starts (and on the menu the first time) the controls show brighter, in place of D-282's hint. HIDE still hides them.
- **HOW TO PLAY on touch:** the prompts draw the touch stick (with the way to push) and the A / B discs and the START / BACK capsules (`Controls.has_stick()`: Neon Maw's flip and Redline Zero's four-way move use the stick on touch as on a pad; Redline Zero's bomb is B).
- **Test:** the stick's analog value and directions, sliding the base, letting go, A to B, BACK and START.
- **Checked:** the menu at 540x1170 and 1170x540, Tilt Breaker in play at 1170x540 (A and B sit over the corner of its DMD panel there). Not checked on a real phone.
- **Status:** Accepted

## D-841: Touch pad: BACK and START at the middle of the side edges, quieter — 2026-12-08
- **Decision (director):** BACK and START sat at the bottom, where some games' DMDs are. Move them to the vertical middle, one on each edge of the screen, and make them more transparent. Amends D-840's placement.
- **Change (`core/ui/touch_pad.gd`):** BACK at the middle of the left edge, START at the middle of the right edge, inside the same margin and safe area as the other controls. At rest their glass is 14 % opaque (was 30 %), the rim 16 % (was 30 %), the words 42 % (was 70 %) and the shadow fainter; held, they still fill and light up fully. The stick answers on the whole left half below its line again (the capsules no longer bound it; they are hit first).
- **Checked:** the menu at 540x1170 and Tilt Breaker in play at 1170x540. In Tilt Breaker's landscape layout START sits over the BACKGLASS's right edge.
- **Status:** Accepted

## D-842: Redline Zero: the ground as two shaders (dark squares on a phone)
- **Date:** 2026-12-08
- **Report (director, Android, Samsung foldable with an Adreno 840, Vulkan):** dark squares in a pattern over the sea in Redline Zero, flickering, from a second or so after the game starts. Not on PC or the web, and in no other game.
- **Cause (found by elimination on the phone):** the ground's one shader (the sea with its wakes and splashes, plus six kinds of land) is more than the phone's GPU driver compiles right. Blocks of the screen, the size of the GPU's own tiles, came out wrong, even a solid colour written at the shader's end. The sea's code alone draws right, so does the land's alone, and the sea with one land; the sea with two or more lands does not. Ruled out on the way: the noise and its precision, the wakes' loops, the textures, clouds, glow, the sun's shadows (off, 32-bit, sharp, split), the Forward+ renderer, the touch buttons, the wallpapers, the shader cache, and setting the shader's values every frame.
- **Change:** the shader's code is now `games/shmup/shaders/ground.gdshaderinc`, and two shaders are made from it: `ground.gdshader` (`GROUND_LAND`) and `ground_sea.gdshader` (`GROUND_SEA`). Each has a plane of its own, the sea's 0.02 under the land's. Every pixel is one or the other: the land's shader discards the water's pixels (the sea, and the jungle's river, whose course both shaders work out with `river_at`). Under the land the sea's shader writes only a sand colour. A plane is hidden while it has nothing to show (the land's over open sea, the sea's over land with no water). The game sets both materials' values through `_gset`.
- **Kept from the first attempt:** the shader's values are declared `highp` and the water runs on its own clock (`t_now`, set by the game) and not `TIME`. Neither was the cause.
- **Dev:** Android passes no command line to the game, so a dev run on a phone writes its flags to `user://dev_args.txt` (`Config._file_args`, Android only).
- **Checked:** the director's phone: no squares. PC: sea, desert and the jungle's river look as before. Tests pass.
- **Status:** Accepted

## D-843: HOW TO PLAY: the skip prompt at the right edge, a quarter of the way down
- **Date:** 2026-12-08
- **Report (director):** on Android the touch buttons (A / B, bottom right) sometimes cover HOLD ... TO SKIP, which D-830 put in the bottom right corner.
- **Decision (director):** in every game and layout the prompt goes to the top right: at the right edge, 25 % of the screen's height from the top, not right at the top.
- **Change (`core/tutorial.gd`):** `_place_skip` puts the prompt's top at `SKIP_Y` (0.25) of the viewport's height. It still stays left of the panels when they stand on the right (Tilt Breaker on one screen, D-838).
- **A BACKGLASS panel at the right edge (Neon Maw on one screen):** a quarter of the way down is under that panel, so there the prompt sits just above it. `Screens.right_panel` gives the panel's place (frame included, as shares of the window).
- **Dev:** `--tut-show-skip` shows the prompt without a press, for screenshots.
- **Status:** Accepted

## D-844: Redline Zero: AUTO FIRE can be turned off; a fire button, a burst of four to a press
- **Date:** 2026-12-08
- **Decision (director):** an operator option turns Redline Zero's auto fire off. Then a third gamepad button fires, and each press fires four shots in a row, so the button need not be hammered. Only on one screen with a gamepad; every other setup, and Android, keeps auto fire.
- **Setting:** `operator.rz_auto_fire` (true by default), GAME SETTINGS > REDLINE ZERO: AUTO FIRE.
- **Button:** a new action, `fire` (FIRE (REDLINE ZERO) on the CONTROLS page, remappable): Square (X on an Xbox pad), and the X key. Player 2 has `p2_fire` (their pad's Square; F on a shared keyboard). An extra as the magna saves are (D-007): no game needs it. Not asked for in the first-run setup.
- **Where it applies (`_manual_fire`):** the setting off, the one-screen layout, not Android, and not the touch overlay (it has no button for it). On one screen without a gamepad the X key fires, so a keyboard player is not left without guns (Claude's addition). A cabinet always fires by itself.
- **The burst (`Sim.auto_fire`, `BURST_SHOTS` = 4):** a press fires at once and three more shots follow at the gun's own pace (`FIRE_INTERVAL` times the jet's gap), so pressing in time fires as fast as auto fire and no faster. A press during a burst starts the four again. The wingmen and the homing missiles fire only during a burst. Holding the button does not go on firing.
- **HOW TO PLAY:** with it off, the guns' step reads PRESS TO FIRE A BURST and shows the button (the demo's jet still fires by itself).
- **Test:** no shots without a press; a press is four shots; the default bindings.
- **Status:** Accepted

## D-845: The pause menu: four choices, one under the other, over the play area
- **Date:** 2026-12-08
- **Report (director):** in Tilt Breaker on one screen QUIT GAME? appeared under the BACKGLASS.
- **Decision (director):** the menu's choices are QUIT GAME, MAIN MENU, EXIT TO WINDOWS and CANCEL, one under the other, centred on the play area and fitting inside it. QUIT GAME is offered only with a game in progress, not on the game's PRESS START screen. The operator can turn EXIT TO WINDOWS off. Supersedes D-260's QUIT GAME? with OK / CANCEL.
- **What each does:** QUIT GAME ends the game and goes to that game's PRESS START screen (D-784). MAIN MENU leaves for the game menu. EXIT TO WINDOWS saves the settings and closes the program. CANCEL goes on with the game; BACK (Circle), EXIT or START again do the same (D-794). CANCEL is the choice the menu opens on, so a stray press is safe.
- **Choosing:** up / down (D-822) or the flippers (D-007), wrapping round; LAUNCH picks.
- **Placing (`GameMode._place_quit`):** the words are centred on `Screens.play_center()` and laid out no wider than the play area (`play_half_w`), clear of the panels beside it; wider words are scaled down. A game with no side panels, and a cabinet, get the middle of the TABLE as before.
- **EXIT TO WINDOWS:** a new setting, `operator.pause_exit` (true by default), GAME SETTINGS > PAUSE MENU: EXIT TO WINDOWS. Never in a browser (D-176). On a system that is not Windows it reads EXIT (Claude's wording).
- **DMD:** PAUSED over the current choice (Claude's wording; the menu itself has no title).
- **Status:** Accepted

## D-846: Turbo Run: AUTOMATIC DRIFTING, a drift that goes on until it is steered or braked out of
- **Date:** 2026-12-08
- **Decision (director):** once the car is drifting it keeps drifting until the player presses the brake or steers the other way, and does not straighten by itself when the steering is let go. An operator setting chooses: AUTOMATIC DRIFTING ON (the car stays in the drift) or OFF (it straightens, as before).
- **Setting:** `operator.rc_drift_hold` (on by default, Claude's choice of default), GAME SETTINGS > TURBO RUN: AUTOMATIC DRIFTING.
- **On (`Sim.drift_hold`):** the steering may be let go. Steering the other way for `DRIFT_COUNTER_HOLD` (0.125 s; a stick past 30 %) ends the drift. So does the brake, on a new press: the press that flicked the car into the drift (brake and steer, D-189) does not end it. With 2 buttons there is no brake: only steering the other way ends it. It still ends when the car is too slow, spins or the race is over. The points wait `DRIFT_RESUME` as before (D-430).
- **Off:** D-430 as it was: the drift lasts while the steering is held into it and ends 0.25 s after it is let go.
- **Note:** on, a drift carried out of a bend onto a straight goes on (and scores) until the player ends it.
- **Test:** letting go keeps the drift; the other way ends it; the brake ends it but not the flick's own press; off, letting go ends it.
- **Status:** Accepted

## D-847: Turbo Run: a drift ends when the car is nearly in line with the road
- **Date:** 2026-12-08
- **Decision (director):** stop drifting when the car's angle is close to the road's direction.
- **Change (`Sim._update_drift`, AUTOMATIC DRIFTING on, D-846):** a drift keeps its angle while something sustains it: the bend it is in (curvature over half `DRIFT_MIN_CURV`, bending the drift's way) or the steering held into it. With neither (the road has straightened, or bends the other way) the car comes round to the road at `DRIFT_UNWIND` (45 degrees a second), and once its angle is under `DRIFT_LOW_ANGLE` (8 degrees) the drift is over (the points wait as in D-430). So a drift no longer goes on down a straight, which D-846 noted. Entering a new bend the same way, or steering into the drift again, before it ends brings the angle back.
- **With AUTOMATIC DRIFTING off:** unchanged.
- **Test:** a drift put on a straight unwinds and ends.
- **Status:** Accepted

## D-848: Redline Zero: hard's enemies armoured as normal's
- **Date:** 2026-12-08
- **Decision (director):** keep HARD hard while bringing its enemies' armour down to NORMAL's level; Claude's proposal for what makes up for it, accepted.
- **Change (`Sim.DIFFICULTIES.hard`):** `hp` 1.15 to 0.68 (normal's; bosses are not affected). To make up for enemies that die sooner: `rate` 1.15 to 1.3 (they fire more often) and `flank` 0.85 to 0.7 (the flights from the sides come sooner). Bullet speed, the damage taken and the rolls are unchanged.
- **Not play-tested:** the two numbers are a first guess.
- **Status:** Accepted

## D-849: 60 frames a second, always
- **Date:** 2026-12-08
- **Report (director):** high GPU use on some systems. The game was only limited by vsync, so it drew at the monitor's refresh rate (144 or 240 a second on such screens), and without limit where a driver turns vsync off.
- **Decision (director):** cap it to 60 always (no setting).
- **Change:** `application/run/max_fps=60` in `project.godot`; vsync stays on. Turbo Run's 8-BIT mode still caps itself at 30 (D-450) and goes back to this cap, not to none. In a VR headset the cap is lifted (`core/vr_cabinet.gd`): the headset paces the frames, and 60 there would judder (Claude's exception).
- **Status:** Accepted

## D-850: Redline Zero: a press of the fire button is eight shots
- **Date:** 2026-12-08
- **Decision (director):** with AUTO FIRE off, each press fires eight shots, not four (D-844).
- **Change:** `Sim.BURST_SHOTS` 4 to 8: about a second of fire to a press (1.5 s for the lance). Everything else in D-844 stands.
- **Status:** Accepted

## D-851: Redline Zero's HOW TO PLAY shows the panel and uses its icons
- **Date:** 2026-12-08
- **Decision (director):** during the tutorial explain what the UI's icons are (the player's panel, not the DMD) with a picture that has labels; in the other explanations use the UI's icons for what is being explained.
- **New step, after the guns:** THIS IS YOUR PANEL: the panel, 1.7 times its size, with a line from each name to its part: SHIELD, SPARE JETS, BOMBS, GUN POWER, ROLLS (`PanelGuide`; a sample panel with something in every part).
- **The other steps** show the part of the panel they are about, under their words, as it is at that moment in the demo (`HudPart`): the guns' step the gun's level, the two roll steps the rolls (one is seen used and recharging), the bomb's step the bombs (one goes), the items' step the gun, the shield, the bombs and the spare jets.
- **How:** the HUD's own drawing of a panel is now two functions that paint on any canvas item (`Hud.paint_frame`, `Hud.paint_full`), so the pictures are the panel itself, not copies. The shared tutorial (`core/tutorial.gd`) takes two new optional things in a step: `icons` (textures, or Callables that make a Control) and `figure` (a Callable that makes a Control), shown between the words and the buttons.
- **Wording (Claude's, the director's to change):** THIS IS YOUR PANEL, and the five names.
- **Status:** Accepted

## D-852: Redline Zero: an energy bubble round the jet through a barrel roll
- **Date:** 2026-12-08
- **Decision (director):** a shield effect like an energy bubble round the ship while it can't be hurt in a barrel roll.
- **Change:** a sphere on the jet's place (`_roll_bubble`, one per player's jet; `shaders/roll_bubble.gdshader`): blue, bright at its rim, a faint honeycomb with a band of light running over it. It swells out as the roll starts, is there for the whole of `ROLL_TIME`, and flickers through the last fifth (Claude's: a warning that the jet is about to be open to hits again). The red lightning (D-645) and the blinking (D-562) stay. Not shown for the bomb's own roll, nor for the safe time after a respawn.
- **Size and colour (Claude's, the director's to change):** radius 1.15, a little wider than where bullets are thrown back (D-659: 0.75).
- **Status:** Accepted

## D-853: Redline Zero: the roll's bubble in the player's colour, and struck where bullets stop
- **Date:** 2026-12-08
- **Decision (director):** player 1's bubble slightly reddish, player 2's greenish; show where the bullets strike it when it stops them.
- **Colour:** `ROLL_TINTS` (1.0, 0.5, 0.45) and (0.45, 1.0, 0.55), in place of D-852's blue. One player's is player 1's.
- **Strikes:** the sim's `reflect` event now carries the pilot and the jet's place; the view puts each strike on the sphere where the bullet is seen from above (up to six at a time, 0.45 s each), and the shader draws a white flash, a ring running out from it and the honeycomb lit round it.
- **Size:** radius 0.92 (D-852: 1.15), so the bubble's edge is where bullets are thrown back (D-659: 0.75 plus the bullet's own size); they were seen to go into the bigger one before stopping (Claude's).
- **Status:** Accepted

## D-854: Redline Zero: the jet comes down from a bomb half a second sooner
- **Date:** 2026-12-08
- **Decision (director):** the jet stays a bit less time high in the air after dropping the bomb.
- **Change:** `Sim.BOMB_EARLY` 0.5: the jet starts down half a second before the blast has swept the screen (it waited for its end, D-605). High for 1.1 s (was 1.6); the whole bomb 2.3 s (was 2.8). The time it can't be hurt after it is as long as before, counted from the same moment (`BOMB_SAFE`).
- **Status:** Accepted

## D-855: Redline Zero: the jet starts down as the bomb goes off
- **Date:** 2026-12-08
- **Decision (director):** when the bomb's sound happens the jet should be coming down at the same moment, not a bit after (D-854 left half a second).
- **Change:** `Sim.BOMB_EARLY` = `BOMB_BLAST`: the descent starts with the blast (the `bomb_blast` event, its sound). High for 0.6 s (the bomb's fall); the whole bomb 1.8 s. Supersedes D-854's half second.
- **Status:** Accepted

## D-856: Redline Zero: stage 6's snow dimmer, with grass, more trees and buildings; enemy bullets blink blue and red
- **Date:** 2026-12-08
- **Report (director):** the snow of stage 6 makes a very bright screen and bullets hard to follow. Add grass patches, more trees, some buildings (models from other levels if possible). The blue part of bullets should blink blue and red.
- **Snow:** its ground is about a third as bright and a little blue (lit by the sun it was all pure white), and big patches of grass and dry earth show where the snow has gone (drawn by the shader, no new texture).
- **Scenery:** 7 to 11 things a row (was 3 to 6): more snowy pines, the forest's green pine, two cabins to the list, and the watchtower and the desert's hangar beside the bunker, the radar dish and the fuel depot. Nothing new was modelled.
- **Bullets:** every enemy bullet's body (balls and shells, in every stage) is light blue and red in turn, five times a second; the heart still flashes white and yellow (D-789). Shells were light and dark blue (D-693), balls plain blue. The player's thrown-back ones are as before.
- **Not checked on Android:** the land shader grew a little (D-842's Adreno fault was about its size); the director tests on the phone.
- **Status:** Accepted

## D-857: Redline Zero: stages 8 to 16: two lands each, two bosses at once
- **Date:** 2026-12-08
- **Decision (director):** stages 8 to 16. Each one combines two of the environments of stages 1 to 7, ends with two bosses that spawn together and never clip or cross paths, each with its own life bar, and the difficulty keeps rising after stage 7.
- **Lands and bosses (Claude's proposal, for the director to change):** `Sim.MIXES`. 8 Open Sea / Desert Coast: Desert Crawler + Storm Gunship. 9 Jungle River / Open Sea: Battleship + Flying Wing. 10 Deep Forest / Fallen City: Iron Sentinel + Storm Gunship. 11 Frozen Peaks / Metropolis: Sky Citadel + Iron Sentinel. 12 Desert Coast / Jungle River: Hover Fortress + Flying Wing. 13 Fallen City / Open Sea: Battleship + Sky Citadel. 14 Metropolis / Frozen Peaks: Desert Crawler + Hover Fortress. 15 Frozen Peaks / Deep Forest: Storm Gunship + Hover Fortress. 16 Desert Coast / Metropolis: Sky Citadel + Flying Wing. Every land is used two or three times, every boss two or three times, and no pair repeats. The battleship only fights at sea, beside a boss in the air.
- **Scripts:** a mixed stage plays the first half of its first land's script (as played: with its extra waves and its replayed stretch, D-675, D-772), then a `terrain` wave brings in the second land, then the second half of that land's script, moved up to follow on. The view puts the new land's edge 20 world units ahead (the boss arena's mechanism, D-552), so each land's own units stay on it: the second land's ground units wait 4.5 s and its air waves 1.5 s. A big plane under 9 s after the last one is left out (D-658). "Speed" waves are scaled to the stage's speed. A stage is about 100 to 120 s, like stages 4 to 7.
- **Two bosses:** they come in side by side, their edges 1.2 apart, centred so the pair fits the field, and sway together on one clock (their sway is cut so both stay inside the field), so they never meet. The gunship's side-slips stay on its own side, never closer than 0.6. Each has 700 plus half its own hit points, times 1.0 (stage 8) up to 1.8 (stage 16), and fires 0.75 as often while its partner lives. Only one beam at a time: a boss whose turn for the beam comes while the other's is on goes on to its next attack. When one goes down the other fights on alone at its full rate; the stage is won when both are down. WARNING names both ("DESERT CRAWLER + STORM GUNSHIP").
- **Harder:** each stage from 8 to 16 flies faster (2.75 to 3.15; stage 7: 2.7), its enemies are tougher (2.2 to 3.0; 2.1) and fire more (1.5 to 1.82; 1.45). The shortest gap between the flights from the sides comes down from 3.5 s to 2.5 s. Bullet speed (2 % a stage, D-721) and the gold elite kind (D-681) already rise with every stage. After stage 16 the game goes round again from stage 1 (it went round after stage 7).
- **View:** two life bars side by side at the top, each over its boss's half, left for the left one. The stage select lists the 16 stages in two columns of names; the picked one's lands show under them ("OPEN SEA / DESERT COAST"). FROM BOSS names both bosses. The DMD's take-off picture now shows the land the last stage ended on (it was given the boss's arena: sea, land or air).
- **Dev:** `--ss-stage-menu` opens the stage list straight away.
- **Not play-tested:** the numbers are a first guess.
- **Status:** Accepted (for the director to play)

## D-858: no DMD on the game picker on one screen
- **Date:** 2026-12-08
- **Decision (director):** remove the DMD from the game selection menu in single-screen mode.
- **Change:** the picker hides the single screen's DMD box (`Screens.show_single_dmd(false)`) and the TABLE takes its room: in a portrait window it fills the whole window, and in a landscape one the picker's column no longer starts below the DMD (`dmd_cover()` is 0 while it is hidden). Every change of screen (`shell/main.gd: switch_to`) puts the DMD back before the new screen starts, so games, attract and the operator menu keep theirs. The request is remembered when the DMD box isn't built yet (the picker is the first screen). The picker's DMD text is still written (other layouts show it); the quit question has its own overlay on the TABLE.
- **Status:** Accepted

## D-859: test windows on the second monitor from the start, never on the main one
- **Date:** 2026-12-08
- **Report (director):** test windows showed over their work on the main screen.
- **Cause:** Godot 4.7 clamps a window position off the desktop onto the main monitor's top left corner, so D-355's start at -32000 put every test window there. The move to the other monitor (D-393) was made before the main window was shown, and Windows ignored it, so the TABLE window stayed on the main monitor for the whole run; the DMD and BACKGLASS windows were laid out on monitor 1 (the main one in Godot's numbering) and showed there for about a second before they moved.
- **Change:** `scripts/dev_run.sh` starts the windows at the top left of the monitor that isn't the main one (asked of Windows through PowerShell; -32000 only without one). In a dev run the layouts are worked out on the `--dev-screen` monitor (`Screens._layout_monitor()`), and the windows are placed again 3 frames in. A `--single-size` is kept whole (not cut to the smaller monitor), from that monitor's top left: the main monitor is above it, so it hangs off the bottom and right instead. Checked by watching the windows' places from Windows for single 16:9, 32:9, portrait and windowed: none on the main monitor at any moment.
- **Not fixed:** `PINGAMES_DEV_HIDDEN=1` can't hide them any more (Godot's clamp); with one monitor test windows land on it.
- **Status:** Accepted

## D-860: Redline Zero: each pair of bosses is one flying and one on the ground
- **Date:** 2026-12-08
- **Decision (director):** a flying boss can fly over a boss on the ground, so every pair is one of each.
- **Change (`Sim.MIXES`):** two of D-857's pairs were both on the ground or both in the air: stage 14 (Metropolis / Frozen Peaks) is now Desert Crawler + Flying Wing (was + Hover Fortress), stage 16 (Desert Coast / Metropolis) Sky Citadel + Hover Fortress (was + Flying Wing). The other seven already were. Each flying boss (gunship, wing, citadel) now ends three stages; the ground and sea ones two or three. They still keep side by side (D-857).
- **Test:** every mixed stage's pair is one in the air and one not.
- **Status:** Accepted

## D-861: Redline Zero: the last stage is a boss rush
- **Date:** 2026-12-08
- **Decision (director):** make the last stage a boss rush: start at sea with the ship, then every other boss in the order of the early stages.
- **Change:** stage 16 (`MIXES`' last, `"rush"`; supersedes its D-857 / D-860 lands and pair) has no waves: 3 s after take-off the battleship comes, and each boss shot down brings the next of stages 1 to 7, alone, 4.5 s later (`RUSH_FIRST`, `RUSH_GAP`): battleship, Desert Crawler, Flying Wing, Storm Gunship, Iron Sentinel, Hover Fortress, Sky Citadel. As each goes down the bullets go and the next one's land rolls in (sea, desert, jungle, forest, city, snow, metropolis; the `terrain` event, D-857), so each fights over its own. No flights from the sides. Each has its own hit points (as in its own stage, and half as many again each time round) and drops its P capsules; the stage's speed, toughness and fire rate are D-857's for stage 16. STAGE CLEAR and the landing (on the metropolis's strip) come after the Citadel. The stage list and FROM BOSS call it BOSS RUSH.
- **Dev:** `--ss-boss --ss-rush-at=N` starts the rush at its Nth boss.
- **Test:** the rush is played through: the seven in order, each over its own land, nothing else, then the stage is won.
- **Status:** Accepted (for the director to play)

## D-862: Redline Zero: a jet lost gives back every barrel roll
- **Date:** 2026-12-08
- **Decision (director):** when a player dies, give them back all their barrel roll stocks.
- **Change:** losing a jet fills the rolls to the difficulty's most (`roll_max`: 1 / 2 / 3, D-661); a continue does too (it gave back one).
- **Status:** Accepted

## D-863: Redline Zero: the boss rush starts with a power-up pack for each player
- **Date:** 2026-12-08
- **Decision (director):** when stage 16 starts, give 2 gun power-ups, 1 missiles and 1 drones for each player playing at that moment; with two players, one pack on each side of the screen so they can split them.
- **Change:** as play starts after the take-off of the boss rush (`_rush_packs`), a pack of P, H, P, K (`RUSH_PACK`) comes down from the top for each player still in the game (not out of jets). One pack: down the middle of the view. Two: one down each half, 0.55 of the view's half width out from its middle (`RUSH_PACK_SIDE`). They fall straight (not drifting side to side like other power-ups) and circle at the bottom on their own side (D-615), so they stay on their half. In a pack the four are staggered, two a little left and two a little right.
- **Test:** one player gets 4, two get 8 (each 2 P, H, K), and each pack stays on its own half.
- **Status:** Accepted

## D-864: Redline Zero: stages 8 to 15 eased; bombs by share of armour
- **Date:** 2026-12-08
- **Decision (director):** stages 8 to 15 have too many golden enemies, most enemies can't be beaten with the normal guns, and bombs don't clear the screen. A bomb's damage is to be a share of the enemy's whole armour: all of it for small aircraft, 80 % for big ones, 10 % for bosses, whatever the difficulty.
- **Change:**
  - Bombs (supersedes D-609's 16 and 45): a bomb takes all of an ordinary enemy's hit points, 80 % of a big one's (`BOMB_SURVIVORS`: bomber, raider, gunboat; `BOMB_BIG`) and 10 % of a boss's (`BOMB_BOSS`), each of its own full strength (stage, round and difficulty included), so the share is the same on every difficulty and every stage.
  - Gold elites (D-681) in stages 8 to 15: 0.3 of the kinds that can be (`ELITE_MIX`; they were at the 0.6 most), plus D-681's 0.25 each time round.
  - Toughness in stages 8 to 15 (supersedes D-857's 2.2 to 2.9): 2.15 to 2.5, rising by 0.05 a stage from stage 7's 2.1. Speed and fire rate still rise as before; stage 16 (the boss rush) is unchanged.
- **Test:** a bomb on hard, stage 12: an ace fighter gone, a bomber down to 20 % of its armour, a 3000-point boss down to 2700; stage 10: about 30 % of fighters gold.
- **Status:** Accepted (for the director to play)

## D-865: Redline Zero: the second time round eased
- **Date:** 2026-12-08
- **Context:** the director: stage 17 (the first after the boss rush) on normal feels impossible, barely 2 or 3 ordinary enemies downed with 10 on screen and 2 bombers. The boss rush is doable. The extras for going round again were set when a round was 7 stages (D-789, D-681, D-721, D-609); after 16 stages they stacked.
- **Change (a proposal, for the director to play):**
  - Enemies' hit points: 15 % more each time round (`LOOP_TOUGH`; D-789's 50 %). Stage 17's are 1.15x stage 1's (were 1.5x), stage 18's 1.73 (2.25). Bosses keep D-789's 50 %.
  - Gold elites: 10 % more each time round (`ELITE_LOOP`; D-681's 25 %).
  - Side flights: a round brings them as much sooner as one stage does (was three).
  - Enemy bullets: D-721's 2 % a stage counts from the round's first stage (it had kept counting through every earlier stage, so stage 17's were about 2x stage 1's); D-789's 1.5x for the second time round stays.
- **Status:** Accepted (for the director to play)

## D-866: Redline Zero: armour has a ceiling; later stages grow bullets and numbers instead
- **Date:** 2026-12-09
- **Decision (director):** raising enemy armour to make it harder is a bad mechanic: it needs to be applied carefully and with a hard limit. Bullet speed and the number of enemies are more interesting.
- **Change:**
  - Armour ceiling: ordinary enemies' toughness is never more than stage 7's, 2.1 (`TOUGH_MAX`), on any stage and any time round. Stages 8 to 16 are all at 2.1 (supersedes D-864's 2.15 to 2.5). Going round again still adds D-865's 15 % up to the ceiling. Gold elites and the skins (D-681, D-772) still double theirs.
  - Bosses: going round again adds D-789's 50 % a round, but never more than double (`BOSS_LOOP_MAX`).
  - Numbers: side flights have one fighter more, and drone swarms one drone more, from stage 8, two more from stage 11 and each time round, two at most (`_more`, `MORE_MAX`). Side flights come as much sooner each round as three stages bring them again (D-865 undone).
  - Bullets: past stage 7, 3 % faster again for each stage (`BULLET_PAST_7`, on top of D-721's 2 %): stage 15's are about 1.5x stage 1's (were 1.28x).
- **Test:** a helicopter's hit points never pass the ceiling (stages 7 to 40); past stage 7 the flights grow and bullets are faster.
- **Status:** Accepted (numbers for the director to play)

## D-867: Redline Zero: a headless balance check
- **Date:** 2026-12-09
- **Context:** the director asked whether play can be simulated headless to test the difficulty.
- **Change:** `scripts/tools/shmup_balance.gd`: a bot (the sim's `auto_dir` autopilot, always firing, a bomb when its shield is on its last level with bullets about, no rolls) plays each stage with 99 jets and a set power-up level, several seeded runs a stage, and prints per stage the jets lost, the time taken, the share of enemies shot down, how many are on screen (mean and most) and the share of gold or skinned ones. Run: `<godot> --headless --path . --script scripts/tools/shmup_balance.gd -- <first> <last> <runs> <gun 1-5> [difficulty]`. It is a dev tool, not a test: the bot is a weaker player than a person, so its numbers are for comparing stages and builds, not as targets.
- **First results (normal, 3 runs):** before D-864 to D-866, stages 8 to 13 were mostly not cleared in 300 s, 8 to 11 jets lost each; now 3 to 7 a stage, about stage 7's, with gun 5 or 3. Stage 17 loses none, 18 about stage 8's.
- **Status:** Accepted

## D-868: Redline Zero: stages 8 to 15 grow gently past stage 7
- **Date:** 2026-12-09
- **Context:** the director: stage 15 on normal is still inhuman; review normal and hard, stages 9 to 15. The balance tool (D-867) now also measures what a person has to dodge: bullets on screen, fired a second, passing within reach of the jet a second, and their speed. With D-866, stage 15 on normal had faster bullets (1.80) than stage 7 on hard (1.58), with more of them; the bot, which dodges instantly, did not feel it.
- **Change (supersedes D-866's bullets and numbers, D-857's fire rate and side-flight gap):**
  - Bullets: past stage 7, 1 % faster a stage (`BULLET_PAST_7` -0.01 on D-721's 2 %; D-866 made it 5 %).
  - Fire rate in stages 8 to 15: 1.47 to 1.61, 0.02 a stage from stage 7's 1.45 (was 1.5 to 1.78). The boss rush keeps 1.82.
  - Side flights: the shortest gap between them comes down to 3.0 s by stage 15 (`FLANK_FLOOR_STEP` 0.0625; was 2.5 s).
  - Extra fighters in a side flight and drones in a swarm: one at most (`MORE_MAX`; was two).
  - Armour stays at D-866's ceiling.
- **Measured (gun 5, 2 runs; bullet speed, bullets passing near the jet a second):** normal stage 7: 1.32, 1.7; stage 15 was 1.80, 2.0, now 1.42, 1.7. Hard stage 7: 1.58, 2.5; stage 15 was 2.15, 3.7, now 1.69, 2.6. Stage 13 (city, sea) is the busiest: 1.40, 2.0 on normal, 1.67, 3.3 on hard.
- **Status:** Accepted (for the director to play)

## D-869: Redline Zero: a pair's bosses are smaller, and the one flying crosses over the other
- **Context:** the director: on the two-boss fights (stages 8 to 15), the bosses' models 20% smaller, and the flying boss free to move on top of the other.
- **Decision:**
  - Each boss of a pair is `DUO_SIZE` (0.8) of its size: the view scales its model (turrets, engines and all), the sim its hull, gun places, barrel reach and gun heights, so its shots still leave from its guns. A boss alone (stages 1 to 7, the boss rush) keeps its size.
  - The one flying (D-860: every pair has one) no longer keeps to its own half: after its first BOSS_STRAIGHT s it eases to the middle and sways across the whole field (to `DUO_EDGE` from its edges), against the other's sway, so it passes over the one on the ground or at sea. The gunship's side-slips are no longer held to its side either. D-857's "never closer than DUO_MIN_GAP" now holds only for two on the ground (none at present).
  - Hit points, fire rate and attacks are unchanged.
- **Status:** Accepted (for the director to play)

## D-870: Redline Zero: HOW TO PLAY's skip prompt inside the play area, 30 % smaller
- **Context:** the director: the HOLD ... TO SKIP prompt must be fully inside the gameplay area, and 30 % smaller. D-843 put it at the screen's right edge, a quarter of the way down, which on one screen is outside the play column.
- **Decision:** `core/tutorial.gd` gets `skip_in_box`: the prompt is a child of the tutorial's own box (the game's area) instead of top level, centred under HOW TO PLAY's dots. It is drawn at the screen's pixels as before (scaled back up against the area's own scale, never wider than the area). Redline Zero turns it on and sets `skip_px` 25 (was 36). The skip bar's width follows `skip_px` (`max(110, 4.4 × skip_px)`: about 160 at 36, as before). The other games keep D-843's place.
- **Status:** Accepted

## D-871: Redline Zero: the engine sparks shoot back
- **Context:** the director: the flying wing's exhaust sparks (D-738) looked like they fell down instead of being shot back (south).
- **Cause:** they left at 4 to 5.5 u/s, about the ground's scroll speed, and shrank to 0.15 of their size as they went; seen from above, shrinking reads as dropping towards the ground.
- **Decision:** `_exhaust_emitter`: 9 to 12 u/s, a lifetime of 0.26 s (was 0.28), and they shrink only to 0.6. The raider's and bomber's exhausts use the same emitter and change the same way.
- **Status:** Accepted (for the director to look at)

## D-872: Redline Zero: every boss at 80 % size
- **Context:** the director: the bosses of one-boss stages the same size as a pair's (D-869).
- **Decision:** D-869's size (`BOSS_SIZE`, 0.8, was `DUO_SIZE`) is every boss's default in `_spawn_boss`: stages 1 to 7, the boss rush and later rounds. Hull, guns and gun heights scale with it in the sim, and the model in the view. Hit points, sway and attacks are unchanged. A test's "barrel at least 1.0 long" became "at least BOSS_SIZE".
- **Status:** Accepted (for the director to play)

## D-873: HOW TO PLAY: hold 1.5 s to skip
- **Context:** the director: skipping a tutorial should take holding for 1.5 s.
- **Decision:** `SKIP_HOLD` in `core/tutorial.gd` is 1.5 s (D-830: 2 s). It applies to every game's HOW TO PLAY, and the skip bar fills over the new time.
- **Status:** Accepted

## D-874: the jukebox
- **Context:** the director: a jukebox on the main menu, reached like the games, playing all the music in the bundle split by game. It should look like a vinyl player with a spinning record whose label is the game's logo, using the director's vinyl art (`vinyl.png`). The turntable is a low-poly, flat-shaded model made in Blender. Going to another game's song, the record comes out of that game's sleeve, with the game's backglass as its cover art.
- **Decision:**
  - **Menu:** the game picker's row ends with a record (the vinyl art, the shell's logo on its label, turning while chosen) named JUKEBOX. LAUNCH/START opens it with no credit taken, and it is never saved as the last game played. `shell/main.gd: open_jukebox()`; dev: `--mode=jukebox`.
  - **The songs:** each game lists its own in `get_info()["music"]` (`[path, key]`, next to where the game uses them), and the shell adds its two (Start Menu, Legends). They are grouped under each game's name in the game's colour. A test fails if a music file in `assets/audio/music` is missing from the jukebox, or a listed song isn't there. Songs by others show "BY ..." (Legends by KLY, My Very Own Dead Ship by yd).
  - **Song titles:** the jukebox needed names for songs the games never show. They come from the credits where those have one, otherwise they are working titles for the director to rename: Tilt Breaker 3 and Tilt Breaker Boss; Neon Maw, The Well 1 to 3, The Maw and Game Over for NEON MAW; Start Your Engines, In Pursuit, Racing Goal and Time Over for Turbo Run.
  - **The turntable:** `assets/models/shell/turntable.glb`, built by `scripts/tools/gen_turntable.py` (1388 triangles). It has a walnut plinth, a dark top plate, an aluminium platter, a spindle, a tonearm on a pivot (with a "stylus" marker), start and speed buttons, a pitch slider and a power light that lights while a song plays.
  - **The record:** a disc drawn with the vinyl art (`shell/shaders/record.gdshader`). Its label is the game's logo on the game's colour (darkened), with a ring in that colour. It turns at 33⅓ rpm, easing up and down. The tonearm swings on when a song starts, drops onto the record, and moves from the outer groove to the inner one over the song.
  - **The sleeve:** a flat card with the game's backglass on its cover (its middle, cut square). The shell's own songs have the logo on a dark card. Changing game: the arm lifts, the record rises, its sleeve slides over it and away to the left. The next game's sleeve comes in with its record inside, then slides away while the record stays, and the record drops onto the platter. Within one game, only the arm lifts and comes back.
  - **Play:** a song plays once, and at its end the next one plays (on to the next game, round again). The song playing can be paused. Flippers choose, and holding one keeps going. EXIT goes back to the picker.
  - **Layout:** the turntable is on the left half and the list on the right on a wide screen. On a tall one, the turntable is on top and the list below. A NOW PLAYING panel shows the game, the song, its time and a progress bar in the game's colour. The BACKGLASS shows the playing game's backglass, and the DMD shows JUKEBOX and the song.
  - **Audio:** `Audio.pause_music`, `music_paused` and `music_length` are new. Starting or stopping music always unpauses it.
- **Status:** Accepted (for the director to try)

## D-875: the jukebox: a visualizer, see-through windows, a record that shows on the menu
- **Context:** the director: the black record on the game picker's black background was hard to see. The director also asked for a visualizer behind the jukebox, and for the song list in a see-through window.
- **Decision:**
  - **The picker's record:** it is drawn lighter (×1.5), with a light blue rim, on a soft blue-violet glow. The shader also no longer multiplies the art by itself, which had made it darker still.
  - **The visualizer:** `shell/visualizer.gd` puts a spectrum analyser on the Music bus while the jukebox is open and takes it off again. It draws 48 bars, spaced as the ear hears (40 Hz to 14 kHz), across the whole TABLE, mirrored below the middle, with falling peak caps, in the playing game's colour. It sits behind the turntable: a canvas layer under 0, drawn by the 3D background (`Environment.BG_CANVAS`).
  - **Windows:** the song list and the NOW PLAYING panel sit on see-through windows: dark glass at 58 %, a light edge, round corners.
- **Status:** Accepted (for the director to try)

## D-876: the jukebox's player keys
- **Context:** the director: the jukebox's button instructions go, and controls like a record player's take their place: PREVIOUS, PLAY/PAUSE, NEXT, STOP, RANDOM and REPEAT.
- **Decision:**
  - **The keys:** a row of keys on a see-through window under the songs, each with a drawn icon and its name. PLAY shows PAUSE while a song plays. RANDOM and REPEAT light up in the game's colour while on. They can be touched or clicked (`shell/transport_key.gd`).
  - **2+1 buttons (D-007):** one cursor runs down the songs and on along the keys (round again: past REPEAT is the first song; before the first song is REPEAT). LAUNCH plays the chosen song or uses the chosen key. START is PLAY/PAUSE wherever the cursor is.
  - **What the keys do:**
    - PREVIOUS: more than 3 s into a song starts it again; otherwise it goes to the song before.
    - NEXT: the song after.
    - STOP: the song ends and the arm goes back to its rest. The record stays on the platter.
    - RANDOM: NEXT, PREVIOUS and the end of a song pick any other song.
    - REPEAT: the song playing again when it ends.
  - Songs still play on into the next when REPEAT is off. The hint line and its key `JUKEBOX_HINT` are gone.
- **Status:** Accepted (for the director to try)

## D-877: the jukebox's background follows the music
- **Context:** the director: the jukebox's black background should change colours with the music.
- **Decision:** the visualizer (D-875) paints the background: dark at the top and bottom, coloured through the middle. The colour turns slowly round the hues (faster when the music is loud), leaning halfway to the playing game's colour, and swells with the bass.
- **Status:** Accepted (for the director to try)

## D-878: the needle drops where the song is on the record
- **Context:** the director: the needle should go to different places on the record depending on the song.
- **Decision:** a game's record is its album: its songs are tracks from the edge in (the first at the outer groove, the last ending at the inner one), each with an equal band. The needle drops at the start of the song's band and runs through it over the song.
- **Status:** Accepted (for the director to try)

## D-880: Android fixes: Redline Zero loading, Turbo Run gauges, Tilt Breaker centred on touch
- **Date:** 2026-12-10
- **Report (director, Fold 8 APK):** Redline Zero stops loading at 5 to 10 %. The touch pad sometimes covers Turbo Run's tacho and speedo. In Tilt Breaker the play area is off centre and the stick sits where the paddle is. Suggested: the gauges higher and smaller on touch, and Tilt Breaker centred on touchscreens.
- **Turbo Run:** on the touch pad (`_touch_play()`, one player) the bottom HUD is drawn at 0.7 size and lifted 380 px of the TABLE (`_hud_touch_lift`), above the stick and A / B, which reach about a third of the short side up.
- **Tilt Breaker:** on touch the D-806 play-left layout is off (`Screens._play_left_on()`): the play area is centred and the BACKGLASS and DMD go either side of it as in D-265. Pads and keys keep D-806.
- **Redline Zero loading (not reproduced, no device attached):** the loader asked for every asset at once (~270 files, 261 MB of models). On Android it now keeps 6 loads in flight (`ANDROID_LOADS_AT_ONCE`), without sub-threads; other platforms are unchanged (D-278). A load that sits without progress for 8 s logs the files it waits on (`adb logcat`, tag Godot), and a file that fails to load is logged. If it still freezes, that log says where.
- **Status:** Accepted (for the director to try on the phone)

## D-881: Touch follow-ups: a smaller stick, Redline as a digital pad, Tilt Breaker's panels as big as they go
- **Date:** 2026-12-10
- **Decision (director):** the virtual stick is smaller: its range was too wide to reach the full directions. Redline Zero treats it as a digital pad, with a small dead zone. In Tilt Breaker on touch, drop the border round the DMD and BACKGLASS and the empty space round them: as big as they can be without touching the play area.
- **Stick** (`core/ui/touch_pad.gd`): the base's radius is 0.10 of the short side upright, 0.092 across (was 0.14 / 0.13), and a throw of 0.8 of the radius counts as full (`FULL`).
- **Redline Zero** (`games/shmup/game.gd`, `_digital`): the touch stick's axes are -1, 0 or 1, from just past the stick's own dead zone (0.12 of the rescaled value). A pad's stick stays analog.
- **Tilt Breaker** (`core/screens.gd`, `tight`): on touch, no frames and no gaps; each panel is as wide as the space beside the play area (the DMD at most half the height, the BACKGLASS 0.55 of it). The pad and keyboard layout is unchanged.
- **Status:** Accepted (for the director to try on the phone)

## D-882: Redline Zero's jet 15 % slower; Tilt Breaker's ship goes less far into the side walls
- **Date:** 2026-12-10
- **Decision (director):** reduce the jet's speed in Redline Zero by 15 %. In Tilt Breaker the ship goes too deep into the level's side shields: it should go in by 10 % of its whole width.
- **Redline Zero** (`games/shmup/sim.gd`): `PLAYER_MAX_SPEED` 9.5 to 8.075 and `LIFT_SPEED` 7.5 to 6.375 (the up and down flight, D-701). The acceleration is unchanged. Every platform.
- **Tilt Breaker** (`games/breakout/sim.gd`): the ship's centre stops at half the field's width less 0.8 of its half width (with the sidekicks, their reach counts as the ship's). It was half the field less one column's half width (D-459), which let the ship in by about a quarter of its width, so that its centre could line up with the outer columns. Now the blasters' centre cannot reach the outer columns.
- **Status:** Accepted (for the director to try)

## D-883: Redline Zero: digital controls fly 10 % slower than an analog stick
- **Date:** 2026-12-10
- **Decision (director):** the jet's speed from a digital control should be 10 % lower than D-882's; an analog stick keeps that range.
- **How** (`games/shmup/sim.gd`): `DIGITAL_SPEED` 0.9 multiplies the sideways speed when it comes from the buttons (the keyboard, a D-pad, a cabinet's flippers) or from the touch stick (`axis_digital`, set by the game), and the up and down speed from the touch stick. A pad's analog stick keeps all of it. So across: 8.075 u/s analog, 7.27 digital; up and down on the touch stick 5.74.
- **Up and down:** `lift_digital` (touch stick, or a pad's D-pad up or down, `CabinetInput.lift_dpad`) takes the same 10 % off; the axis flags are per pilot, so player 2's D-pad counts too.
- **Status:** Accepted (for the director to try)

## D-884: Redline Zero: three main guns as pick-ups; the shield in its own capsule
- **Date:** 2026-12-11
- **Decision (director):** three main weapons as power-ups. Red (the current main gun): more spread with each level. Blue (the lance's gun): more damage with each level. Green: lower damage, but it chases the enemies. The blue sphere was the shield: the shield pick-up becomes a capsule like the drones' and the missiles', in light blue. The weapon-level panel changes colour with the weapon. Taking another gun costs a level (4 red, then 3 green).
- **Pick-ups** (`games/shmup/sim.gd`): `P` red (the director's red sphere), `D` blue (the director's blue sphere, which was the shield's), `G` green (the red sphere's texture with its hue turned, `scripts/tools/make_sphere_hues.py` to `textures/shmup/sphere_g.png`), `S` the shield, now the director's capsule in light blue (`make_capsule_hues.py`, `capsule_s.png`). Names under them: RED GUN, BLUE GUN, GREEN GUN.
- **Rules:** the same gun again: a level up, 5 at most, the top level's 10 s as before (D-594), 2000 points past it. Another gun: it replaces the gun and takes a level (never under 1). A hit still takes a level (D-563). The drop cycle is now P, S, D, H, K, G, B, P, S, D, G.
- **Guns:** red as it was (the eagle's spread, 1 to 5 levels). Blue as the lance's was (`LANCE_SHOTS`: one harder line, then two and three), slower: `BLUE_GAP` 1.5 times the interval, which was the lance jet's own "gap" (now 1.0), so the blue gun is as slow on the eagle. Green: `GREEN_SHOTS`, 1 to 5 shots of 1 damage in a fan; each turns towards the nearest enemy on the screen ahead of it (`HOME_TURN` 4 rad/s plus 0.9 for each level).
- **Jets:** each starts with its own gun (`JETS[..].gun`): the eagle red, the lance blue. The "focus" flag no longer decides the gun.
- **Look:** green shots (`HOME_GREEN`); the HUD's gun steps (the panel and the DMD bar) in red, blue or green; DMD pick-up scenes for the blue and green guns; HOW TO PLAY shows all eight items.
- **Check:** the blue sphere still carries the shield's letter S in its texture (the letter is part of the director's picture), and the red sphere's P shows on the green one.
- **Status:** Accepted (for the director to try)

## D-885: the guns are Vulkan, Laser and Smart; Smart's shots are spinning flames; a gun capsule changes gun every 4 s
- **Date:** 2026-12-11
- **Decision (director):** name the three weapons Vulkan, Laser and Smart. The Smart bullets are round, spinning flames (the director's picture of a ball of green fire). The weapon power-ups cycle through all three every 4 seconds if they are not picked up, 4 s for each one. Amends D-884's names and look.
- **Names:** P is VULKAN (red, the spread), D is LASER (blue, damage), G is SMART (green, homing). The strings, the jets' descriptions and the HOW TO PLAY list use them.
- **Smart's shot:** `textures/shmup/smart_flame.png` from the director's picture (`scripts/tools/ref/smart_flame_reference.webp`, `scripts/tools/prepare_smart_flame.py`: the dark green ground taken to black and the picture faded to a circle: colour only, no alpha). `games/shmup/shaders/flame_shot.gdshader` draws it additively on a round quad that spins (7 rad/s, each shot from its own angle). 0.78 across.
- **Cycling** (`Sim._move_pickups`): a gun capsule's kind goes P, D, G, P ... every `GUN_CYCLE` (4 s) while it is out (it stays up to 12 s at the bottom, D-615), with a `pickup_kind` event: the game swaps its sphere and name. Collecting it takes whichever gun it is then.
- **Drops:** the cycle is back to nine capsules with four of them guns (P, D, G, P); the guns' colours no longer matter at the drop.
- **Status:** Accepted (for the director to try)

## D-886: Smart is slower, weaker and short-sighted; each gun keeps its own level
- **Date:** 2026-12-11
- **Decision (director):** the Smart bullets: half the size, half the fire rate, half the damage. They don't track the whole screen like the missiles: an enemy must be near the bullet, within 20 % of the play area's width. And instead of losing a level on changing gun, each gun's level is remembered on its own; a lost jet takes one level off all three. Amends D-884 (the level lost on a change) and D-885 (the flame's size).
- **Smart** (`games/shmup/sim.gd`): `GREEN_GAP` 2.0 (the interval doubled), `GREEN_DMG` 0.5 (a shot's damage; the halves of an enemy's hits add up in `e.frac`, so two make a point), `HOME_RADIUS` 0.2: a shot turns only towards the nearest enemy within `view_half * 2 * 0.2` of it (1.8 units on the usual 9 wide screen), and flies straight with none. The flame is 0.39 across (was 0.78).
- **Levels:** `levels` `{P, D, G}` for each pilot: 0 is a gun never taken, and the jet's own starts at 1 (`JETS[..].gun`). A capsule takes its gun in hand and raises that gun's level by one (a first one is level 1; 2000 points past 5, the top level's 10 s as before). `weapon` is the level of the gun in hand, so the HUD and the guns read it as before. A lost jet takes one off every level above 0, to 1 at the least.
- **Status:** Accepted (for the director to try)

## D-887: random start colour, Smart range +15 %, a lock-on reticle
- **Date:** 2026-12-11
- **Decision (director):** a dropped gun capsule starts as a random one of the three (then goes on turning every 4 s, D-885); Smart's range is 15 % wider; a reticle is shown round each enemy Smart is chasing.
- **How:** `Sim._next_drop` picks the gun at random (the cycle only decides that this drop is a gun). `HOME_RADIUS` 0.2 to 0.23 (D-886). `Sim.chased` holds the ids of enemies a Smart shot turned towards in the last step; `game.gd _update_reticles` draws `shaders/reticle.gdshader` (a green ring broken in four, with ticks, spinning, sized to the enemy) round each and frees it when the chase ends.
- **Status:** Accepted (for the director to try)

## D-888: the browser build and the Android APK moved to the NAS's static web server
- **Date:** 2026-12-13
- **Context:** the NAS was rebuilt after a ransomware attack. Arcane replaced Portainer, and HeroAR's NGINX no longer answers for web.phoenixfox.net (HeroAR is at hero.phoenixfox.net now). The old `K:\heroar\www\pingames` and `pingames-apk` folders were lost.
- **Decision:** the same addresses, served by the NAS's static web server (Arcane project `web`, read-only NGINX, folder `K:\web\www\web`): the browser build in `K:\web\www\web\pingames` (https://web.phoenixfox.net/pingames/) and the flat-screen APK in `K:\web\www\web\pingames-apk` (https://web.phoenixfox.net/pingames-apk/PinGames-android.apk). Supersedes the hosting parts of D-173 and D-181.
- **How:** `scripts/deploy_web.ps1` mirrors to the new folder. The NGINX rules (gzip_static from the `.gz` copies, MIME types for `.wasm`, `.pck`, `.json`, `.apk`, `no-cache`) are in `K:\web\conf\sites\web.conf` on the NAS; after changing that file, send NGINX a HUP (`arcane.mjs signal web HUP --confirm`). The APK is copied by hand, as before.
- **Access:** web.phoenixfox.net is reachable from the home network and Tailscale only, unless the director makes it public through the Cloudflare Tunnel.
- **Status:** Accepted

## D-894: RZ-6 Lance vertical stabilizer and aircraft selection
- **Date:** 2026-12-20
- **Decision:** Fit a swept centre fin between the engines and match its silhouette on the deck and DMD. The two original deck pictures stay in place. The selection corners now clear the Lance's tail.
- **Hangar:** Compare both jets' speed, armour and starting guns together. Power and spread depend on the current gun and level since D-884. Show the controls for the active device and retain the separate co-op choices.
- **Status:** Accepted

## D-895: Illustrated aircraft selection
- **Date:** 2026-12-20
- **Decision:** Replace the deck view with two stacked in-flight paintings. Both jets retain live starting gun, speed and armour labels. Use the same art for the smaller join and continue portraits. The selection stays bright with a pointer and a line in the choosing player's colour. The other aircraft dims.
- **Controls:** Keep the existing flippers, left/right, confirm and co-op handoff. Accept the menu up/down actions for vertical navigation as well. The Lance mesh and DMD sprites from D-894 stay in use.
- **Status:** Accepted

## D-896: Match the Lance stabilizer to its aircraft selection painting
- **Date:** 2026-12-20
- **Decision:** Replace the three flat-colour fin surfaces with a single swept airfoil. Both sides use a 128 × 192 material baked from the Lance painting. Neutralize twilight illumination on the silver panels, keeping the panel seams, red-orange stripe and deep navy cap. Retain the original fuselage, engine mounts and collision geometry.
- **Status:** Accepted

## D-897: Redline Zero: Smart turns at its own pilot's level; every dropped gun capsule is random
- **Date:** 2026-12-21
- **Bugs:** a Smart shot turned by the level of the first pilot's gun, so player 2's Smart changed with player 1's. A gun capsule in place of a shield capsule (D-609) and those a boss lets go (D-665) always started as Vulkan, against D-887.
- **Fix:** each Smart shot keeps the level it was fired at. Both kinds of capsule start as any of the three guns (`_random_gun`). The boss rush's packs (D-863) keep their two Vulkans, so both can go to one gun.
- **Status:** Accepted

## D-898: Redline Zero: Smart hits harder
- **Date:** 2026-12-21
- **Decision (director: fix it; numbers a proposal):** only the damage changes: 1.5, 1.25, 1.25, 1.5 and 2.0 a shot at levels 1 to 5 (`GREEN_DMG`; D-886 had 0.5). Its rate of fire, size, range and turning stay as D-886 and D-887 have them. Parts of a point add up on the enemy.
- **Measured** (a bot, stages 1 to 3 on normal, the level held; enemies shot down, and s to down the first boss): Smart 48 %, 87 %, 96 % and 73, 35, 20 s at levels 1, 3, 5 (it was 22 %, 56 %, 76 % and over 150, 90, 85 s). Vulkan 52 %, 82 %, 96 % and 55, 18, 9 s; Laser 55 %, 80 %, 91 % and 41, 16, 7 s. So it clears the screen as well as the others, and is the slowest against a boss.
- **Status:** Accepted (for the director to play)

## D-899: Redline Zero: boss fire evened out from stage to stage
- **Date:** 2026-12-21
- **Context:** enemy fire jumped by half from stage 5 to 6 and fell by a third from 7 to 8. Measured apart, the waves grow evenly but for stages 8 and 9; the jumps are the bosses'.
- **Change:** a stage's `boss_rate` multiplies its boss's fire: 6: 0.76, 7: 0.83, 8: 1.1, 9: 0.85, 10: 0.95, 11: 0.76, 12: 0.9, 13: 0.73, 14: 1.2, 15: 0.9. `wave_rate` does the same for the waves: 8: 1.3, 9: 1.2. Each stage's own `rate` is as D-868 left it. The boss rush is unchanged.
- **Measured** (`shmup_balance.gd`, now with waves and boss apart; normal, gun 3; bullets fired a second, stages 4 to 15): 8.6, 9.5, 12.3, 14.5, 12.5, 14.2, 14.4, 17.5, 15.3, 17.5, 13.3, 17.3 (were 9.2, 9.7, 14.4, 16.9, 10.9, 14.5, 14.3, 19.8, 17.2, 22.3, 12.0, 18.8).
- **Status:** Accepted (for the director to play)

## D-900: Redline Zero: points for flying well
- **Date:** 2026-12-21
- **Context:** with the medals gone (D-680) only kills, landings and bombs left paid.
- **Rules (a proposal, for the director to play):** a flight shot down whole pays 500 times the chain of whole flights in a row, 5,000 at most; one plane getting away ends the chain. A bullet thrown back by a roll pays 100, a shell 200, up to 10,000 a stage (so a boss can't be farmed). A stage flown without a hit pays 20,000 at the landing, to each pilot who did it; not for a stage joined half way.
- **Status:** Accepted (for the director to play)

## D-901: Redline Zero: the stage's results after the landing
- **Date:** 2026-12-21
- **Decision:** under PERFECT LANDING and the like: enemies shot down of those sent in, whole flights, thrown-back points, NO DAMAGE, the landing's bonus and the bombs left. A line with nothing to say is left out. It takes the place of the old one-line tally, in the same 5 s.
- **Status:** Accepted

## D-902: gamepad rumble
- **Date:** 2026-12-21
- **Decision:** `CabinetInput.rumble(player, weak, strong, seconds)`, for any game; Redline Zero is the first to use it: a hit (harder for a bigger one), a jet lost, the bomb's blast, a boss's beam, a boss going down. Only the pad in the player's hands shakes, never while they play on keys. An extra (D-007). The operator menu has GAMEPAD RUMBLE (`operator/rumble`, on).
- **Status:** Accepted

## D-903: Redline Zero: a high score table for each difficulty; only full runs count
- **Date:** 2026-12-21
- **Context:** one table held every difficulty and starting stage, and a boss pays 10,000 times the stage's number, so a game begun at stage 16 beat any played from the start.
- **Decision:** EASY, NORMAL and HARD have their own tables (`shmup_easy`, ...). A game begun at a later stage, or at a boss, is practice: its points go to no table, and GAME OVER says so. The stage menu says which count. The game picker and the attract pages show the table of the difficulty last played.
- **Old scores:** the old `shmup` table stays in `scores.cfg` but is not shown. Resetting the game's scores in the operator menu clears it and all three.
- **Status:** Accepted

## D-904: Redline Zero: Smart with some punch
- **Date:** 2026-12-21
- **Context (director, having played D-898):** Smart is still a pea shooter.
- **Change (a proposal, for the director to play; amends D-886 and D-898):** the flame is 0.62 across (was 0.39); it fires as often as the Laser (`GREEN_GAP` 1.5, was 2.0); a shot does 2, 1.5, 1.5, 1.5 and 2 at levels 1 to 5, so the first level downs a basic stage 1 fighter on normal in one hit. Range and turning are unchanged.
- **Status:** Accepted (for the director to play)

## D-905: Redline Zero: Smart softer from level 2
- **Date:** 2026-12-21
- **Context (director, having played D-904):** at level 2 all challenge is gone.
- **Change (a proposal, for the director to play; amends D-904):** a shot does 2, 1, 0.75, 0.75 and 1 at levels 1 to 5 (was 2, 1.5, 1.5, 1.5, 2). Level 1, the flame's size and the fire rate stay as D-904.
- **Measured** (a bot, stages 1 to 3 on normal; enemies shot down at levels 1 to 5): 69, 78, 80, 92, 94 % (D-904: 69, 87, 94, 95, 96); Vulkan 52, 72, 82, 93, 96; Laser 55, 70, 80, 91, 91. The first boss takes 41, 41, 44, 47 and 31 s, against Vulkan's 55, 27, 18, 13 and 9: Smart is for the waves, the others for bosses.
- **Status:** Accepted (for the director to play)

## D-906: Redline Zero: a landing far off the line never flies through anything
- **Date:** 2026-12-21
- **Context (director):** landing far from the line on purpose, the jet clips through buildings or goes down in the water. It must not clip through scenery, the carrier included.
- **Cause:** every approach came down at the same rate wherever the jet was, and the wave-off (D-678) only took it across in the last fifth, already low.
- **Change (amends D-609 and D-678):** each jet has its own height (`air`). Off the strip's line it stays at 95 % of its height, over everything, and comes down only over the deck. It is committed at 66 % of the approach (`LAND_LOCK`, was 80 %), or sooner if it is too far out to reach the strip in time; then it is flown across on a smooth curve and down into a lane with nothing in it (`LAND_LANE`). The landing is judged by where it was when committed; bonuses unchanged.
- **Wingmen** do not land: they fly on ahead over the zone and join the jet again at the end of the take-off. The carrier's tower stood in the right one's way even on a perfect landing.
- **Parked jet:** the carrier's forward one is 0.16 further to the right; its wing tip was in the way of the taxi.
- **Dev flag:** `--ss-land-off=X` with `--ss-auto` lands that far off the line.
- **Status:** Accepted (for the director to play)

## D-907: Redline Zero: Smart's shots are thin green missiles
- **Date:** 2026-12-21
- **Decision (director):** the Smart gun's bullets do not look good; thin, missile-shaped green ones that turn the way they are going. Supersedes the flames of D-885 and their size in D-904.
- **How:** `shaders/smart_missile.gdshader` draws it (no texture): pointed nose, small fins, a flickering exhaust, 0.065 across and about 0.75 long with the exhaust (first shown at 0.11 and 1.1; the director: thinner and smaller). View only: damage, range, turning and hits are unchanged. Player 2's Smart shots are the same missiles (they were the plain green bolts of D-777).
- **Kept, not used:** `smart_flame.png` and `flame_shot.gdshader`, until the director has seen the missiles.
- **Status:** Accepted (for the director to see)

## D-908: Redline Zero: each jet has its own bomb
- **Date:** 2026-12-21
- **Decision (director):** make the jets more distinct, by the bomb only (the roll stays the same for both).
- **RZ-1 Talon:** the blast as it was: the climb, the whole screen wiped, 80 % of a big plane, 10 % of a boss (D-864).
- **RZ-6 Lance (a proposal, for the director to play):** a beam from its nose for 2.4 s (`LANCE_TIME`), 1.6 wide (3: D-910), with no climb. Every bullet on the screen goes as it starts, and any that comes into it burns. A small enemy in it goes at once; a big one loses all of its strength and a boss 20 % if held in it all along. What is off to the side is left. The jet steers at 55 % of its speed, cannot roll or fire its guns, and nothing can hurt it until 1.2 s after. So the Talon's is for a crowded screen, the Lance's for a boss.
- **Same for both:** the buttons, how many are held, the pick-up and the landing's bonus; one bomb at a time between two players.
- **Look:** the bosses' beam (`beam.gdshader`), 1.8 times as big, blue (green for player 2). Its sound is the bosses' beam's. The jets' lines on the selection screen name their bombs.
- **Status:** Accepted (for the director to play)

## D-909: Redline Zero: a calmer sea
- **Date:** 2026-12-21
- **Decision (director):** the white glints on stage 1's water look like the enemies' white-blue bullets: dim the water, leave the bullets.
- **Change** (`ground.gdshaderinc`, every stage's water and the river): the sun's glitter is a dim blue-green at under a third of its strength, and the open sea's breaking crests are a paler blue, no longer white. The shore, wakes and splashes keep their white foam.
- **Status:** Accepted (for the director to see)

## D-910: Redline Zero: the beams redrawn; a boss draws in orbs of light before it fires
- **Date:** 2026-12-22
- **Decision (director, with two pictures and a video as references for the style):** not happy with the beam attacks. A wide white column with the jet inside its round foot, ragged cyan and blue edges and real rays, straight lines (an arcade shooter's beam); bursts of spikes and ribbons winding round it (an energy beam effect); and before a boss's beam, particles gather at the tip of its gun, like the charge in a fighting game's intro. Supersedes the look in D-706, D-738, D-757 and D-758 and that of D-908.
- **How:** all drawn from code, no textures, nothing copied from the references. `beam.gdshaderinc` (a white heart, bands of three colours with noise streaming along them, straight rays in lanes) makes `beam.gdshader` (the bosses': also two ribbons, forks of lightning, motes) and `lance_beam.gdshader` (depth tested, so the jet is seen over its beam and the beam covers what is ahead). `beam_burst.gdshader`: the spikes at a boss's gun, and where the Lance's beam meets a boss. `beam_charge.gdshader`: thirty orbs drawn in from all sides, smaller as they near the tip, into a swirling ball, with lightning. It replaces three particle emitters.
- **Lance:** 3.2 across to the eye and 3 to the rules (`LANCE_HALF` 1.5, was 0.8). Time, damage and steering as D-908.
- **Bosses:** blue for the wing, the robot and the hovercraft, red for the citadel. The core is 1.24 across; where it hurts (`BEAM_HALF`), the charge's 1.5 s, the thin warning line and the timing are unchanged. The orbs and the ribbons do no harm.
- **Status:** Accepted (for the director to see)

## D-911: Redline Zero: see-through beams; a flare in place of the spikes
- **Date:** 2026-12-22
- **Decision (director, having played D-910):** some transparency for the beams; the spiky burst, where the Lance's beam hits a boss and at a boss's gun, is not liked: more realistic.
- **Change:** the beams' heart lets about a quarter of what is under it through, in moving streams, and the edges nearly half. `beam_burst.gdshader` is now a soft flare: a white-hot heart, plasma boiling outwards and fine streaks of light, all fading out. Where the Lance's beam hits a boss, sparks fly back off the hull and smoke rises. View only.
- **Status:** Accepted (for the director to see)

## D-912: Redline Zero: no lightning by the beams; a fine, dense charge
- **Date:** 2026-12-22
- **Decision (director, having played D-911):** the thin squiggly lines beside the bosses' beams look like spaghetti: removed. The particles gathered before the shot: much smaller and many more.
- **Change:** the forks of lightning are gone from the bosses' beams and from the charge. The charge's thirty orbs are now hundreds of tiny motes (0.02 to 0.065, were 0.06 to 0.24) streaming in, thicker as it goes on. Amends D-910; the ball, the timing and the warning line are unchanged.
- **Status:** Accepted (for the director to see)

## D-913: Redline Zero: a boss's charge is all in the gun when it fires
- **Date:** 2026-12-22
- **Decision (director):** all the particles must have gathered in the cannon by the time it fires.
- **Change:** a mote only sets out if it can reach the gun within 97 % of the charge, so the cloud closes in and none is left at the shot. They now run on the charge's own clock, so this holds for an enraged boss's shorter charge too.
- **Status:** Accepted (for the director to see)

## D-914: Redline Zero: a spiral swirl where a boss's charge gathers
- **Date:** 2026-12-22
- **Decision (director):** the star-shaped ball at the gun's tip belongs in a children's game: a spiral swirl instead.
- **Change:** two arms of light with finer wisps wind into a white-hot point, spinning faster and growing as it charges, in the beam's colours. Replaces D-910's ball.
- **Status:** Accepted (for the director to see)

## D-915: Turbo Run: real smoke in HD
- **Date:** 2026-12-22
- **Context:** the director asked what would raise Turbo Run's quality and picked the first three points of the list: smoke, the sense of speed, rumble. In HD the tyre smoke was still the pixel modes' 16 x 16 puff, seen as big grey squares.
- **Change:** in HD every puff (tyres, dust, crashes, a damaged car) is a ragged, turning cloud that thins into wisps, darker at night, and fades out before it can fill the camera (`shaders/smoke.gdshader`). 8-BIT and 16-BIT keep their own puffs.
- **Status:** Accepted (for the director to see)

## D-916: Turbo Run: a stronger sense of speed
- **Date:** 2026-12-22
- **Decision (director, from the list; the figures are Claude's):**
  - **Camera:** the view widens by 11 degrees at top speed (was 6), most of it near the top, and 11 more with nitro (was 8), while the camera closes in so the car keeps about half of the size it would lose. Nitro leaves the camera 2.6 m behind for a moment. The road shakes the picture a little from 60 % of top speed, more with nitro and off the road; half as much in the pixel modes. (Director, having driven it: too much. Cut to about a third: 6 mm at top speed, 14 with nitro, 18 off the road.)
  - **Wind:** thin streaks standing in the world, which the car rushes past, from 62 % of top speed, stronger with nitro; never over the car or the lane ahead.
  - **Marker posts:** white with a red reflector, both sides, every 12.5 m, except in the city, the tunnels, the finish town and by the gates. A car that hits one lays it flat, with a knock and dust; it costs no speed.
- **Where:** `games/racer/rush.gd`, `shaders/wind.gdshader`. The car's own speed, handling and clock are unchanged.
- **Status:** Accepted (for the director to drive)

## D-917: Turbo Run: gamepad rumble
- **Date:** 2026-12-22
- **Decision (director, from the list):** the pad shakes as in Redline Zero (D-902; the operator's GAMEPAD RUMBLE turns it off). An event has its own shake: gear shifts, perfect start and shift, nitro, near miss, bumps, police rams, barriers, posts, crashes. Between them the road is felt: the road's edge, off the road, drifting, nitro, a spin. With two players each feels their own car. Only in a race the player drives.
- **Status:** Accepted (strengths for the director to tune)

## D-918: Turbo Run: softer headlights, city windows with rooms behind them
- **Date:** 2026-12-22
- **Decision (director, from the list of improvements):** the headlights' hard-edged wedge and the solid white windows.
- **Headlights:** every car's light on the road is a painted one: two pools running into one, fading out to the sides and ahead. In HD the lamps' own glows are soft too; the pixel modes keep their dots.
- **Windows:** fewer rooms are lit (about half), and no two are as bright. In HD a lit window shows a room in depth (ceiling lamps, a back wall with furniture, curtains) by the camera's angle; far off it is only its light.
- **Status:** Accepted (for the director to see)

## D-919: Turbo Run: the chain
- **Date:** 2026-12-22
- **Decision (director, from the list; the figures are Claude's):** near misses, drifts and perfect shifts (and the perfect start) build one multiplier, and a crash wipes it out.
- **Rules:** the first link pays as before; each one after pays one time more, up to 5 times. 8 s without a link ends the chain; a drift stops that clock. A drift under 1,000 points is paid by the chain but is no link. A crash or a bust ends it; bumps and side-swipes don't. Races, pursuits and each of two players alike. Distance, checkpoints, the finish and busts are not multiplied.
- **Shown:** CHAIN X3 (what the next link pays) under the drift points, in a slot of its own, with a bar running out; it blinks for the last 2.5 s. CHAIN LOST after a crash. The near miss sound goes up with the chain.
- **Dev:** `--rc-chain=N`.
- **Status:** Accepted (for the director to play)

## D-920: Turbo Run: a high score table for each car and one for pursuits
- **Date:** 2026-12-22
- **Decision (director, from the list):** separate tables, as Redline Zero's (D-903): `racer_easy`, `racer_normal`, `racer_hard`, `racer_pursuit`. The game menu and the attract pages show the one last played.
- **Practice (Claude's, as D-903):** a race or pursuit begun at a later stage goes to no table, and the results say so. Two-player races still go to none (D-289).
- **Old scores:** the old `racer` table stays in `scores.cfg`, not shown; the chain makes its scores no match for new ones anyway. Resetting the game's scores clears it and all four.
- **Status:** Accepted

## D-921: Turbo Run: rivals in solo races
- **Date:** 2026-12-22
- **Decision (director, from Claude's proposal):** five named drivers to overtake; the player starts sixth and still races the clock. Pursuits and two-player races have none. Logic in `games/racer/rivals.gd`.
- **Drivers:** Dolly Vance (hatchback; slow in bends, makes mistakes), Moose (saloon; moves into the player's lane, wins side bumps), Kit Sparrow (hot hatch; quick in bends), Nina Volt (sports car; drifts, uses nitro when the player closes in), the Duke (supercar; leads, few mistakes).
- **Pace:** each keeps to a plan set by the clock's time for the chosen car: finishing at 1.4, 1.28, 1.16, 1.0 and 0.97 times it, from 300 to 2,100 m ahead. Nothing the player does makes one faster than its plan, except Nina's short nitro; they ease off by a fifth while the player is crashed. A stand-in at a steady pace (`scripts/tools/racer_rivals.gd`): just making the finish = 3rd; 3 % quicker = 2nd; 6 % quicker passes the Duke at about stage 10; 20 % slower = 4th.
- **Scoring:** the first time past a rival pays 10,000 and is a link of the chain (D-919). At the finish: 100,000, 60,000, 40,000, 20,000, 10,000, 0.
- **Contact:** bumps, never a crash. None while the player is getting over a crash (D-125).
- **Shown:** POSITION (1ST to 6TH: the title font has no slash), the next driver's name over their car, small and on the HUD in the title font (never the pixel font: the director dislikes it), once it is within 120 m (first drawn in the 3D world from 330 m: huge in the pixel modes and cut up by the scenery; the director turned it down), a dot each on the race map, and the final order in the results.
- **A later start stage:** the rivals are where a good run would meet them, so some are already behind.
- **Dev:** `--rc-rival-show=N`, `--rc-rival-cam=DEG`, `--rc-no-rivals`.
- **Status:** Accepted (names, pace and layout for the director to judge)

## D-922: Turbo Run: the rivals' liveries
- **Date:** 2026-12-22
- **Decision (director):** each rival's car has decals of its own, made with Blender or ComfyUI.
- **How:** an emblem and a side graphic per driver from Qwen-Image 2.1 (D-035); Blender's flat views of the cars say where there is paintwork; `scripts/tools/prepare_racer_liveries.py` puts the art, a race number and the name on one picture per car (`livery_*.png`), which `car.gdshader` projects onto the body from the sides, above and behind, over a new paint colour. The models and their textures are untouched. The pixel modes draw it in coarse pixels.
- **Tool fix:** `render_car_views.py` no longer loads Blender's factory settings: that switched the add-ons off, and Blender then uninstalled the Python packages StableGen had unpacked (restored). Other Blender scripts in `scripts/tools/` still do it.
- **Status:** Accepted (for the director to see)

## D-923: Turbo Run: the clock and the place side by side, smaller driver names
- **Date:** 2026-12-22
- **Decision (director, after driving; changes D-921's layout and D-389's clock size):** TIME and POS (short: the 8-BIT font is wide) stand next to each other, both smaller (the clock at 3/5 of its size; pursuits' clock too). The two-player HUD is unchanged.
- **Driver names:** 0.6 of their size, in the painted title font in every graphics mode, and only from 140 m to 40 m ahead: hidden once the car is close.
- **Dev:** `--rc-rival-gap=M` with `--rc-rival-show`.
- **Status:** Accepted

## D-924: Blender scripts start from an empty file, never from factory settings
- **Date:** 2026-12-22
- **Decision (director):** every script in `scripts/tools/` that runs in Blender clears the scene with `read_homefile(use_empty=True)`. `read_factory_settings` also switched the user's add-ons off, and Blender then uninstalled the Python packages StableGen had unpacked (D-922). Don't start Blender with `--factory-startup` either.
- **Status:** Accepted

## D-925: Turbo Run: the place on the left, the clock on its right
- **Date:** 2026-12-22
- **Decision (director; swaps D-923's order):** POS, then TIME. The place has a slot of fixed width, so the clock never moves.
- **Status:** Accepted

## D-926: Turbo Run: a rendered dashboard in HD
- **Date:** 2026-12-22
- **Decision (director):** HD's tachometer, speedometer and shifter get PS2-era fidelity. The 16-BIT and 8-BIT dashboards don't change.
- **Gauges:** chrome bezel, turned black face, printed scale, red needle with a shadow, hub and glass. A glowing track (`gauge_arc.gdshader`) fills up to the needle, green in the perfect-shift band and red in the red zone. The speed is a digital readout in the speedometer, yellow on nitro. The shift lamp moves to the lower right of the face, clear of the numbers. At night the metal and face go darker and the scale stays lit.
- **Shifter:** a steel gate and a ball-knob lever, nine rendered positions, H or L lit on the plate. The SHIFT hint uses it too.
- **Bars:** the nitro bar and the two-player rev bar are lit tubes. No pixel font on the HD dashboard.
- **How:** Blender renders the parts (`gen_racer_gauges.py`), `prepare_racer_gauges.py` adds scales, lettering and digits; `Dial.set_hd()` and `GearLever.set_hd()` switch with the graphics mode. The arcs keep their place, so the REV! hand still points at the band; the race map stops a little higher in HD.
- **Exception to D-009:** RPM, x1000, MPH, H and L are part of the HD art, not `tr()` texts. The game is English only so far; a translation would need its own scale pictures.
- **Status:** Accepted (for the director to see)

## D-927: Turbo Run: HD gauges in the corners, see-through faces, the shifter only when shifting
- **Date:** 2026-12-22
- **Decision (director; changes D-926, HD only):** the gauges stand in the very corners of the screen, 10 px from its edges (their shadow just fits), also on screens wider than 16:9 (the rest of the HUD keeps its 16:9 block). The dark faces are half transparent; bezel, scale and needle stay solid.
- **Shifter:** hidden; it appears at a gear change for 0.7 s and while the engine overrevs in L, then fades. Its space is kept, so nothing moves.
- **Touch screens** keep the gauges where they were, clear of the buttons.
- **How:** in HD the UI layer covers the whole TABLE and the HUD's block sits in its middle (`_ui_margin`). The pixel modes are laid out as before.
- **Status:** Accepted

## D-928: Turbo Run: player 2's half was black with scanlines on
- **Date:** 2026-12-22
- **Bug:** two players, 16-BIT or 8-BIT, the operator's SCANLINES on (D-387): player 2's half was black. The scanlines read the screen, and the engine copies it by itself only for the first reader, player 1's, before player 2's half is drawn.
- **Fix:** a `BackBufferCopy` right before each view's scanlines, on only while they are.
- **Status:** Accepted

## D-929: Turbo Run: four street-tuner looks for each of the player's cars
- **Date:** 2026-12-22
- **Decision (director; replaces the ten tints of D-236, D-312 and the default colours of D-202):** new colours, and decals for every option, in an early-2000s street style. Easy: midnight blue with lightning, pearl white with rally slashes, gunmetal with circuit lines, burgundy with a gold dragon. Normal: orange with black tribal, lime with blue shards, black with purple flames, silver with red claws. Hard: red with a phoenix, black with cyan shards, yellow with tiger stripes, violet to teal with koi.
- **Original:** the emblems are our own; nothing is taken from the films' cars. Results that came close to a known character or badge were made again.
- **No lettering (director):** made-up tuner names on the glass, sides and bumper were tried and removed. The rivals keep their names and numbers (D-922).
- **How:** `looks.gd` holds the paints. A look travels as a car's `hue` from 20 up, so the car select, both players, shards, speeders, wrecks, the DMD pictures and the police radio's colour all follow it. `car.gdshader` puts on the paint directly (no hue turn) and projects the decals, one texture array per car (`looks_*.png`, `prepare_racer_looks.py`), as for the rivals (D-921). Coloured rims and the number plate stay; the supercar's stripes take each look's colour. The pixel modes draw it in coarse pixels.
- **Choosing:** as before, the magna buttons on the car select (optional, D-007).
- **Dev:** `--rc-paint=0..3`, `--rc-looks-show=DEG` lines up all twelve.
- **Status:** Accepted (for the director to see)

## D-930: DualSense: light bar, adaptive triggers, speaker and haptics
- **Date:** 2026-12-22
- **Decision (director):** every game uses what a DualSense can do. All of it is an extra (D-007): on any other pad, system or cabinet, nothing changes.
- **Turbo Run:** the light bar shows the revs in the rev counter's colours (green: shift now; flashing red: too late), with red and blue flashing over them while police lights are near or our own are on. A stiff brake and a light accelerator, which shakes for 0.2 s at a gear change and flutters on the limiter. The police radio, the radar detector's beeps and the checkpoint sound play on the pad's speaker instead of the main sound. Overtaking a rival no longer plays the checkpoint sound (director): a short jingle on the pad's speaker, or without one the near-miss sound.
- **Tilt Breaker:** the light bar is the energy bar (red to amber, pulsing blue when full) and takes the level's colour while charging. The speaker has the charging sounds and a chime when the bar fills. It has rumble now too. Nothing in it uses the triggers.
- **Redline Zero:** the light bar is the shield (blue, green, amber, beating red). The speaker says a barrel roll is ready, or that there is none.
- **Neon Maw:** the light bar has the well's colour; it has rumble now too.
- **Haptics:** `CabinetInput.rumble` is still the one call. By USB a DualSense plays it on its haptic actuators as two sines (62 and 175 Hz), at about the strength of the same rumble (measured with the pad's accelerometer), and it can lean to one hand: Turbo Run's edge line is felt on its side. Other pads, and Bluetooth, rumble as before.
- **How:** the light is Godot's own. The rest is `DualSensePad`, a GDExtension of ours (`native/dualsense/`, `scripts/build_dualsense.ps1`; the DLL is committed), after Ghost Relay's. Unlike that one it finds each pad by the serial number Godot gives and the sound device by the pad's container id, so two players can each have one. `core/dualsense.gd` is the only user: games ask every frame, and 1 s after the last call the pad goes back to normal.
- **Gotcha:** a report with the rumble bits clear ends any rumble, so while Godot rumbles a pad our reports repeat its values.
- **Settings (operator, GAMEPLAY):** light bar, adaptive triggers, speaker, each on. AUDIO has SOUND DEVICE, as Windows may make a DualSense just plugged in the default one.
- **Dev:** `--pad-first` treats the first pad as in the player's hands; `--pad-log` prints what it is sent.
- **Checked:** on a real DualSense by USB (link, speaker open, actuators, rumble with trigger reports). Not tried: Bluetooth, two DualSenses, the Edge.
- **Status:** Accepted (the feel is for the director to judge)

## D-931: Leaning the pad steers (gyro)
- **Date:** 2026-12-22
- **Decision (director):** Turbo Run and Tilt Breaker can be steered by leaning the pad, with Godot 4.7's joypad motion sensors (any pad that has them).
- **How:** `CabinetInput.steer_or_lean()` reads which way is down (Godot's mix of gyroscope and accelerometer), not the turning speed, so it never drifts and needs no calibration. Flat or held up like a wheel, it is the same. 2.5 degrees of dead zone; full lock at 45, 30 or 20 degrees (GYRO SENSITIVITY). The stick or the D-pad wins while used. In Tilt Breaker a full lean moves the ship 1.7 times as fast as the stick does (director: the same top speed was not enough); small leans stay as fine.
- **Off by default:** a pad is rarely held level, so it would pull at everyone who plays with the stick. Pressing the touchpad during a race or a level switches it, and it is remembered; also in the operator menu.
- **Status:** Accepted (sensitivity for the director to judge)

## D-932: Turbo Run: simulated engine sound (a port of Firing Order)
- **Date:** 2026-12-23
- **Decision (director):** port https://github.com/Meenic/firing-order (MIT, commit 1db35e4) to Godot for the racing game. It simulates each engine (cylinders, valves, exhaust pipes) while it plays.
- **How:** a GDExtension, `EngineSound` (`native/enginesound/`, `scripts/build_enginesound.ps1`; the DLL is committed), an AudioStream that runs on Godot's sound thread. GDScript can't run a 96 kHz simulation. Its sections 1 to 6 are kept nearly as they are (`firing_order.h`), so newer versions can be dropped in. Our one change: the game owns the revs (`govern`), and the firing still shakes the crank; the gearbox, car and pedals of the original are not used, as Turbo Run has its own.
- **The race drives it:** revs from the tachometer (H uses 0.8 of the range, so top speed cruises, D-499; nitro lifts it), load from the throttle, the limiter in L and on the grid, a 90 ms spark cut at a gear change. Player car only; traffic, sirens and wind are as before.
- **Engines (Claude's picks, for the director):** easy = Turbo Straight-six, normal = Flat-plane V8, hard = Exotic V10, police = Muscle V8. All 19 are built in.
- **Elsewhere:** web, Android and macOS keep the synthesised loops (D-116): the DLL is Windows only.
- **Cost:** about 8 to 13 % of one core per car (measured, `enginesound_test`); two players run two.
- **Known issue (director: not worth chasing):** Godot sometimes crashes while quitting, after a race (3 of 30 automated runs). A playback here no longer holds a reference to a Godot object, which was one cause found; it did not end the crashes.
- **Dev:** `--rc-engine=N` (0 to 18) tries another engine, `--rc-old-engine` brings the loops back. `enginesound_test <folder>` writes a WAV of every engine.
- **Status:** Accepted (the sound and the car's engines for the director to judge)

## D-933: Turbo Run: AUTOMATIC, L-H and MANUAL transmissions
- **Date:** 2026-12-23
- **Decision (director):** three modes; MANUAL is sequential with two buttons, 5 gears on the easy car and 6 on the others, with its own shifter UI.
- **Choosing (Claude, for the director):** a TRANSMISSION screen after each car select (each player in two-player races). Player 1's choice is remembered (`racer.transmission`); L-H at first.
- **AUTOMATIC:** the L-H box shifted by the game. No perfect shifts. A perfect start still counts.
- **MANUAL:** top speeds per gear in `Sim.RATIOS_5/6`; lower gears pull harder and higher ones bog at low revs; a downshift that would over-rev is refused. A perfect shift counts, at 0.4 strength and at most every 2 s, as there are more of them and they could be farmed. The police car has 6 gears.
- **Buttons:** pad R1 up, L1 down (Cross also up; L2 brakes); cabinet right magna up, left magna down (no brake button, so the auto-brake works); 2+1: LAUNCH up, both flippers 0.25 s down (D-007); touch: its two buttons become UP and DOWN. A keyboard brakes with the down arrow, as Left Ctrl shifts down.
- **UI:** a gear number in the title font over a ladder of lamps, an arrow at each change, always shown; the DMD shows the number.
- **Not done:** score tables don't separate the modes; no rendered HD version of the new indicator.
- **Status:** Accepted (feel, ratios and look for the director to judge)

## D-934: Turbo Run: longer manual gears
- **Date:** 2026-12-23
- **Report (director):** the gears are super short (they lasted 1.3 to 2 s).
- **How:** less pull in MANUAL (0.55 in first to 0.38 in top), held nearly to the limiter (`MANUAL_CURVE`), and ratios spread more evenly. Measured flat out: about 2 to 3.5 s a gear.
- **Trade (Claude, for the director):** MANUAL now reaches speed later than L-H, so its top speed is 6 % higher (`MANUAL_TOP`).
- **Status:** Accepted (to be tried)

## D-935: Turbo Run: MANUAL's revs drop at each upshift
- **Date:** 2026-12-23
- **Report (director):** the gears feel short because shifting loses very little RPM; the drop must be in the engine sound too.
- **How:** the revs shown and heard are no longer speed / gear top: each gear runs from 0.6 to 1 (`Sim.revs`, `MANUAL_REV_DROP`). Speed and acceleration are unchanged. The perfect-shift window and the redline follow the needle, so both come a little later in a gear. L-H and AUTOMATIC already drop to about half and are unchanged.
- **Open (director):** full throttle nearly all the way, with no reason to shift down in bends. Claude proposed a few signposted sharp bends on stage 1 to try.
- **Status:** Accepted (to be tried)

## D-936: Turbo Run: less grip and more time where you can shift
- **Date:** 2026-12-23
- **Decision (director; instead of D-935's sharp bends):** less grip makes flat out impossible without changing the road, and longer time extensions make up for it. Only in L-H and MANUAL: AUTOMATIC can't shift down and keeps its grip and clock.
- **How:** grip x 0.75 (`SHIFT_GRIP`); start time and every extension x 1.04 / 1.13 / 1.17 for easy / normal / hard, x 1.13 in a pursuit. The rivals' pace follows the clock.
- **From (calculated, not driven):** the bends then slow the easy car on 7 % of the road, the normal on 25 %, the hard on 44 %, costing about 4, 13 and 17 % of the race time without drifting.
- **Note:** drifting still carries speed through a bend. The car select card shows AUTOMATIC's times.
- **Status:** Accepted (to be tried)
