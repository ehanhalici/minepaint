# MinePaint

A lightweight, minimal painting application and MyPaint engine clone written in **pure ATS2 (Applied Type System / Postiats)**.

MinePaint features a native ATS2 reimplementation of the MyPaint brush drawing engine, custom OpenGL hardware-accelerated canvas, and an ultra-minimal, dependency-free GUI system running directly on X11 and OpenGL.

## Features

- **Pure ATS2 Brush Engine**: Complete native ATS2 implementation of the MyPaint drawing engine (`src/draw_engine/`), including brush dynamics, stroke dynamics, color conversion, and brush settings metadata. The engine is a pure core: it computes dabs and never draws.
- **Hardware-Accelerated Canvas**: OpenGL tile-based rendering with $O(1)$ 2D spatial hash-table tile lookup, and smooth pan/zoom.
- **Brush Catalog**: 8 brush collections (`classic`, `deevad`, `dieterle`, `experimental`, `favorites`, `kaerhon`, `ramon`, `tanda`) grouped in the sidebar brush list (`src/brushes/`).
- **Collapsible Sidebar UI**: Top `>>` arrow collapses the sidebar to expand the drawing canvas to full screen. Hovering the cursor at the far right edge reveals a sleek floating `<<` toggle with a 1-second auto-fade timeout to restore the menu.
- **Undo / Redo**: `Ctrl+Z` undoes the last stroke, `Ctrl+Shift+Z` redoes it. Linear history (a new stroke after undo drops the redo branch), at most 1000 strokes in a fixed ring. Before-images of changed 64x64 tile blocks live in a GPU pool allocated once at startup (4 atlas textures 4096x4096, 16384 patches, ~256 MB); undo/redo swaps blocks with their saved copies. If the pool fills, the oldest strokes are dropped; a single stroke larger than the pool clears the history and logs `history_overflow`.
- **Zero Heavy GUI Dependencies**: No GTK, Qt, or FLTK required. The UI (sliders, color picker, vector stroke font rasterizer, collapsible controls) and X11 event loop are written in native ATS2 directly over X11 and OpenGL (`libX11`, `libXi`, `libGL`, `libm`).

## Demo

![example](https://github.com/ehanhalici/minepaint/blob/master/minePaint.png)

## Architecture

The code is split into **pure cores** (no effect proof, no GL/X/file calls) and **thin effect shells** (hold an effect proof, contain no arithmetic: they only sequence calls and turn plain-data plans into effects). `scripts/check_modules.py` enforces the split (M007 for whole pure modules, M008 for pure files inside shell modules).

- **`src/draw_engine/`** (pure): MyPaint brush engine.
  - `brush.dats`: brush state dynamics and dab computation. Step API in `brush_view.sats`: `minepaint_brush_stroke_kind` → `minepaint_brush_restart`, or `motion_begin` → `motion_step` while `motion_pending` (returns `@(Dab, Motion)`) → `motion_finish`. `Dab` and `Motion` are flat records (no allocation per dab); `Dab.extent` is `DabFinite` or `DabUnbounded` (the libmypaint infinite-radius anti-aliasing case, which the canvas rejects and does not draw).
  - `mapping.dats` (dynamic input curves), `rng.dats` (PRNG), `color.dats` (HSV/RGB), `helpers.dats` (numeric helpers), `brush_settings.dats`, `brushsettings_gen.hats`, `setting_id`/`state_id`/`input_id` (settings metadata and code tables), `minepaint_types.hats` (core types).
- **`src/brushes/`** (pure): brush catalog (`catalog.dats`, `brush_group.sats`, `BrushGroupN(n)`) and the 8 brush collections; loading is allocation-free (stack tables).
- **`src/effect/`** (pure): `need.sats`, the typed answer vocabulary: flat `Reply(k, a)` records for session I/O (one line at a time, `nk_session_line`/`nk_session_read`/`nk_session_write`) and for the event loop, plus the session result types and the fixed reject buffer.
- **`src/canvas/`**: pure files `view_pure` (camera, zoom, input routing), `tile_pure` (tile hash/probe and geometry), `dab_pure` (dab draw plan), `stroke_pure` (Catmull-Rom stroke window and sub-steps); GL shell files `canvas.dats` (controller), `layer.dats` (tile storage, one layer per canvas), `gl_surface.dats` (draws one dab plan), `stroke_queue.dats`, `dab_driver.dats` (runs the engine step loop, at most `MAX_DABS_PER_MOTION` = 65536 dabs per motion; a longer motion is truncated and reported as data). The drawing target (`MpTarget` = layer slot + `DrawMode`) is in `surface_target.sats`.
- **`src/ui/`**: pure `layout` (one rectangle function per widget, shared by hit-testing and drawing), `scene` (the sidebar as a flat `DrawCmd` stream emitted through the `scene$emit<v>` template), `font` (5x7 vector font), `widgets` (event handling), `sidebar_state`, `state`, `palette`, `slider_id`, `session` (session file parse/format); `render_gl.dats` is the single GL interpreter of the scene.
- **`src/window/`**: `step_pure` (pure app step: takes typed replies, returns flat plans `DrainPlan`, `EventPlan`, `FramePlan`, …), `events.dats` (interpreter: performs the replies and plans with its effect proofs), `effects.dats` (session interpreter: reads/writes the session file one line at a time through caller-owned fixed buffers), `window.dats` (X11/GLX lifecycle), `input.dats` (mouse/stylus/eraser state), `driver.cats` (the only unbounded loop: `while (minepaint_app_step(w)) {}`).
- **`src/x11/`, `src/gl/`, `src/sys/`**: X11/XInput2 (`xi2_pure` decisions, `xi2.dats`/`xi2_axis.dats` shell), GLX/OpenGL, and the libc boundary: `bounded_int` (overflow-proved int arithmetic), `nzfloat` (float precondition types), `screen_px` (screen range types), `memalloc.c` (counting allocator), `effect_root` (process-wide proofs). Hand-written C lives only in `src/sys/cprelude.h`, `src/sys/checked_int.cats`, `src/sys/memalloc.c`, `src/x11/*.cats` and `src/window/driver.cats`.
- **`src/app/ui.dats`, `src/main.dats`**: application entry point.

Module boundaries: a module is a directory directly under `src/`; its public face is the `.sats` files in that directory (e.g. `canvas/canvas.sats`, `ui/ui.sats`, `window/window.sats`, `brushes/catalog.sats`, `draw_engine/brush_load.sats`, `sys/libc.sats`). Other modules `staload` only those faces: no cross-module `extern fun` re-declarations, no `implement` of another module's `.sats`, and no `staload`/`#include` of another module's `.dats`/`.hats` (except the shared `sys/airlock.hats`, `sys/arena.hats`, `sys/bounded_int.hats` and `draw_engine/minepaint_types.hats`). `glX*` bindings live in the `gl/glx.sats` face.

## Building

### Using Nix (Recommended)

To enter the reproducible build environment:

```bash
nix-shell --pure
```

Inside the shell:

```bash
bash compile.sh -d   # Debug (use -r for Release); type-checks, builds and launches
```

### Manual Build

Prerequisites:
- [ATS2 (Postiats)](http://www.ats-lang.org/) (`patsopt`)
- CMake (>= 3.16)
- Clang (the CMake build requires `clang`; `lld` is used for Release)
- X11 development headers and libraries (`libX11`, `libXi` with `XInput2.h`, `libXfixes`)
- OpenGL development headers and library (`libGL`)

Ensure `PATSHOME` points to your ATS2 installation directory, then run `bash compile.sh -r`. The executable is `./build/minepaint`.

### Verification

Before committing, run the static type check and build gate:

```bash
bash scripts/verify.sh            # all gates and tests below, then build, headless smoke test and fault injection
bash scripts/verify.sh --no-build # everything except the build, smoke and fault tests
```

`verify.sh` runs, in order and all blocking:

- `patsopt -tc` on every `.sats`/`.dats` and on every `.hats` on its own; hand-written C (`cmake/hand_c_probe.c`, `src/sys/memalloc.c`) with `-Werror -Wconversion -Wsign-conversion -Wfloat-conversion`.
- Source gates: `scripts/check_rules.py` (forbidden constructs, `assume` owners, boundary lists, float literal table G03f, `snprintf` format checks G18f), `scripts/check_modules.py` (module faces M001–M006, pure modules M007, pure/shell split M008), `scripts/check_ast.py` (second opinion on the `patsopt --jsonize-2` AST), `scripts/check_c_bindings.py` (C binding signatures against clang's AST, B001–B007), `scripts/check_tailcall.py` (no recursion left in the generated C, T001–T002; no unproved prelude int operation, T003; float division only in `src/sys/nzfloat.dats`, T004; every `assume` compiled exactly once in its owner, T005; worst-case stack from `main` pinned per build type, Debug <= 78592 and Release (per unit, without ThinLTO) <= 49920 bytes, measured 76160 / 48264 against the 8 MiB default `ulimit -s`, T008; every allocation site is a listed startup constructor, T009; no thread/process creation, T010; no signal handlers or signals, T011).
- Tests: `scripts/negative_tests.sh` (`tests/negative`: programs that must not type-check; `tests/runtime`: programs that must fail to link or must exit with an expected status; `tests/link_fixtures`: a second `assume` of an abstract type, which must fail to compile or link), `tests/alloc` (allocator), golden traces `tests/engine` (dab trace, no X11/GL linked), `tests/canvas` (GL call trace with a recording GL, plus the dab-limit spec and its end-to-end frame report line), `tests/ui` (sidebar GL trace and layout test), `tests/app` (pure event-loop step), `tests/history` (undo ledger against a C reference model), `scripts/xi2_tests.sh` (XInput2 path against fake libX11/libXi), and the gate self-tests.
- `scripts/check_paranoid.py` prints a one-line, non-blocking summary of everything the proofs do not cover.
- `scripts/check_counters.py` keeps per-module counters (effect calls, unproved arithmetic, casts/airlocks, silent-default branches, bool flags, fuel) against `scripts/counters.toml`; a counter may only go down. `scripts/gate_mutation.py` injects a violation for every rule id of every gate into a temporary copy of the tree and checks that the gate reports it.
- With the build: `scripts/app_smoke.sh` (real binary under Xvfb + xdotool, skipped if missing; run with `nix-shell -p xdotool xorg.xwd` so the (h) undo/redo pixel check runs; includes "no allocation after startup construction: session load, event loop and session save" via `MINEPAINT_MEMCHECK=3`) and `scripts/fault_tests.sh` (`LD_PRELOAD` I/O fault injection on session save).

## Effect proofs (`GL_IO`, `X_IO`, `FS_IO`, `CLOCK_IO`, `LOG_IO`)
Every effectful C boundary is declared once and borrows a linear proof: OpenGL in `src/gl/gl_io.sats` (`!GL_IO |`), X11 server calls in `src/x11/x_io.sats` (`!X_IO |`), files/environment in `src/sys/fs_io.sats` (`!FS_IO |`), clock/sleep in `src/sys/clock_io.sats` (`!CLOCK_IO |`), stderr diagnostics in `src/sys/log_io.sats` (`!LOG_IO |`). The five names are indices of two abstract views declared in `src/sys/capability.sats`: `WIN_IO(k)` (`X_IO`, `GL_IO`; owner `src/window/window.dats`) and `ENV_IO(k)` (`LOG_IO`, `CLOCK_IO`, `FS_IO`; owner `src/sys/effect_root.dats`). Only the owner sees the representation (a local dataview), so a proof can only be produced there: `X_IO` by a successful `display_open`, `GL_IO` by a successful `glctx_create`, `LOG_IO`/`CLOCK_IO`/`FS_IO` once per process by `env_open`; the matching close functions consume them. Forging, dropping or mixing proofs elsewhere is a type error (`tests/negative/effect_*`). There are no axioms (`praxi`) and no generic minting function. Pure code holds no proof: it receives effects as typed flat answers (`Reply(k, a)`: session lines and results, X events, the clock) and returns flat plans that the shell carries out.

Other boundary types: text is `Text(n)` (NUL termination is a typestate: C writers turn it into `TextRaw(n)` and only `text_seal` turns it back); other buffers are `Buf(k, n)` with the capacity in the type; `Display`, `GlCtx`, `Vis`, `File`, `DevList` are owned linear values borrowed with `!`; XI2 raw event data is guarded by a `RAW_LIVE` proof. Handles `CanvasId(c)`/`BrushId(b)` are abstract, and the arenas `CanvasArena(n, nb)`/`BrushArena(n)` count their entries statically, so a handle beyond the count, a full arena or a handle of the wrong kind does not compile (a layer slot is the canvas index; there are no separate layer or curve handles). All state lives in linearly owned boxes freed at shutdown (0 live blocks on clean exit). Signed int arithmetic is proved not to overflow (`src/sys/bounded_int.sats`; an unproved prelude int operation fails to link), and float divisors and ranges are carried by `NzF(s)` types (`src/sys/nzfloat.sats`); float division exists only in that owner (any other float division fails to link). Results of calls are never silently discarded: they are consumed by exhaustive matches, or, for Xlib/POSIX calls whose return value carries no information, bound through `void` C adapters. External integers (window size, pointer position, wheel step, XI2 counts) are parsed once into range types; out-of-range values are visible, logged rejections. Raw memory calls exist only in `src/sys/libc.dats` (`heap_new`, `heap_free`). Proofs are erased at compile time (no runtime cost).

The full rule set (design principles, guarantees G01–G30, approved exceptions, the gates, and the list of what is still trusted rather than proved) is in `.agents/skills/ats2-safety-guarantees/SKILL.md`.
