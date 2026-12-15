# MinePaint

A lightweight, minimal painting application and MyPaint engine clone written in **pure ATS2 (Applied Type System / Postiats)**.

MinePaint features a native ATS2 reimplementation of the MyPaint brush drawing engine, custom OpenGL hardware-accelerated canvas, and an ultra-minimal, dependency-free GUI system running directly on X11 and OpenGL.

## Features

- **Pure ATS2 Brush Engine**: Complete native ATS2 implementation of the MyPaint drawing engine (`src/draw_engine/`), including brush dynamics, stroke dynamics, color conversion, and brush settings metadata. The engine is a pure core: it computes dabs and never draws.
- **Hardware-Accelerated Canvas**: OpenGL tile-based rendering with $O(1)$ 2D spatial hash-table tile lookup, and smooth pan/zoom.
- **Brush Catalog**: 8 brush collections (`classic`, `deevad`, `dieterle`, `experimental`, `favorites`, `kaerhon`, `ramon`, `tanda`) grouped in the sidebar brush list (`src/brushes/`).
- **Fixed-width dock with HiDPI scaling**: The dock has a fixed width (250 logical pixels, 4 columns) and cannot be resized; the session file has no `dockw` key (an old `dockw` line is rejected as an unknown line and dropped on the next save). The UI scale is read once at startup from the `Xft.dpi` X resource (`XResourceManagerString`), as quarter units `q` in [4, 12] (`q = (dpi + 12) / 24`; dpi 84..299). Layout stays in logical pixels; the scale is applied only at the boundary (`glScalef(q / 4)` for the interface pass, pointer positions converted back to logical pixels, dock physical width `250 * q / 4`). A missing or out-of-range value falls back to scale 1 and logs one `ui_scale` line (`xft_dpi_missing` or `xft_dpi_out_of_range`). Canvas drawing is not scaled.
- **Dock cache**: the dock scene is redrawn only when a visible input changes. A pure, typed decision (`widgets_dock_plan`: `DockDirect | DockCreate | DockRebuild | DockReuse`) compares a `DockKey` (geometry, scale, selections, scroll, slider values, colours, hex field) and a palette snapshot with those of the last copy. On rebuild the freshly drawn dock is copied into a texture (`glCopyTexSubImage2D`); on reuse a one-quad scene (`scene_dock_copy_begin`, `GL_NEAREST`, texel = pixel) puts it back, pixel-identical. The gear button, the settings window and the floating toggle are not cached.
- **Collapsible Sidebar UI**: Top `>>` arrow collapses the sidebar to expand the drawing canvas to full screen. Hovering the cursor at the far right edge reveals a sleek floating `<<` toggle with a 1-second auto-fade timeout to restore the menu.
- **Undo / Redo**: `Ctrl+Z` undoes the last stroke, `Ctrl+Shift+Z` redoes it. Linear history (a new stroke after undo drops the redo branch), at most 1000 strokes in a fixed ring. Before-images of changed 64x64 tile blocks live in a GPU pool allocated once at startup (4 atlas textures 4096x4096, 16384 patches, ~256 MB); undo/redo swaps blocks with their saved copies. If the pool fills, the oldest strokes are dropped; a single stroke larger than the pool clears the history and logs `history_overflow`.
- **Zero Heavy GUI Dependencies**: No GTK, Qt, or FLTK required. The UI (sliders, color picker, build-time vector text from Noto Sans, collapsible controls) and X11 event loop are written in native ATS2 directly over X11 and OpenGL (`libX11`, `libXi`, `libGL`). There is no `libm` dependency: the math functions the engine uses are ported to ATS (`src/sys/fmath.dats`, correctly rounded).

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
- **`src/ui/`**: pure `layout` (one rectangle function per widget, shared by hit-testing and drawing; the dock has a fixed logical width `DOCK_W` = 250 px with 4 columns, and brush tiles, group tabs and swatches all wrap through the single `grid_irect` rule; the settings window (560 x 300 logical pixels, centred, origin 0 when the window is smaller) takes its category list (1 column) and dock-side buttons (2 columns) from the same rule), `ui_scale` (parser of the `Xft.dpi` X resource, see below), `scene` (the sidebar as a flat `DrawCmd` stream emitted through the `scene$emit<v>` template), `text_art` (generated by `scripts/gen_text_art.py` from `text_art.list`: every on-screen label is a triangulated vector image of Noto Sans with a 1-physical-pixel anti-aliased edge strip; no runtime text rendering), `widgets` (event handling), `sidebar_state`, `state`, `palette`, `slider_id`, `session` (session file parse/format); `render_gl.dats` is the single GL interpreter of the scene.
- **`src/window/`**: `step_pure` (pure app step: takes typed replies, returns flat plans `DrainPlan`, `EventPlan`, `FramePlan`, …), `events.dats` (interpreter: performs the replies and plans with its effect proofs), `effects.dats` (session interpreter: reads/writes the session file one line at a time through caller-owned fixed buffers), `window.dats` (X11/GLX lifecycle), `input.dats` (mouse/stylus/eraser state). The only non-terminating function in `src/` is `app_drive` in `events.dats` (a tail-recursive `!ntm` loop over the total frame step `app_step`; compiled to a `goto` loop).
- **`src/x11/`, `src/gl/`, `src/sys/`**: X11/XInput2 (`xi2_pure` decisions, `xi2.dats`/`xi2_axis.dats` shell, `xlib_copy` the single typed read of Xlib-owned memory), GLX/OpenGL, and the libc boundary: `bounded_int`/`bounded_uint` (overflow-proved signed/unsigned arithmetic), `narrow` (the single owner of narrowing conversions), `nzfloat` (float precondition types; the only place with float division), `fmath` (ATS port of the libm functions used, correctly rounded), `screen_px` (screen range types), `effect_root` (process-wide proofs), `libc` (clock, environment, file close, text buffers).
- **No hand-written C**: `src/` contains only ATS (`.sats`/`.dats`/`.hats`); any `.c`/`.cats`/`.h` there fails the rule gate (G17). C library calls are typed `mac#` bindings checked against clang's view of the C headers. Memory comes from the ATS runtime's libc allocator (`-DATS_MEMALLOC_LIBC`, `cmake/c_sysflags.txt`); the only allocation path in `src/` is the prelude (`array_ptr_alloc`, boxed linear records), at 16 named startup constructors.
- **`src/app/ui.dats`, `src/main.dats`**: application entry point.

Module boundaries: a module is a directory directly under `src/`; its public face is the `.sats` files in that directory (e.g. `canvas/canvas.sats`, `ui/ui.sats`, `window/window.sats`, `brushes/catalog.sats`, `draw_engine/brush_load.sats`, `sys/libc.sats`). Other modules `staload` only those faces: no cross-module `extern fun` re-declarations, no `implement` of another module's `.sats`, and no `staload`/`#include` of another module's `.dats`/`.hats` (except the shared `sys/airlock.hats`, `sys/arena.hats`, `sys/bounded_int.hats`, `sys/bounded_uint.hats`, `sys/narrow.hats` and `draw_engine/minepaint_types.hats`). `glX*` bindings live in the `gl/glx.sats` face.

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
- X11 development headers and libraries (`libX11`, `libXi` with `XInput2.h`; `Xfixes.h` headers)
- OpenGL development headers and library (`libGL`)
- An x86-64-v3 CPU (AVX2/FMA): `-mfma` is a required flag

Ensure `PATSHOME` points to your ATS2 installation directory, then run `bash compile.sh -r`. The executable is `./build/minepaint`.

### Verification

Before committing, run the gate (inside `nix-shell`; it needs `PATSHOME`):

```bash
bash scripts/verify.sh            # everything below, then the builds and end-to-end tests
bash scripts/verify.sh --no-build # everything except the builds and end-to-end tests
VERIFY_PROOFS=1 bash scripts/verify.sh   # also run the CBMC proofs (memory-heavy)
```

`verify.sh` prints the tool versions, then runs, in order and all blocking (gates in `--strict` mode):

- `patsopt -tc` on every `.sats`/`.dats`, and on every `.hats` on its own.
- Source gates: `scripts/check_rules.py` (forbidden constructs, `assume` owners, boundary lists, float literal table G03f, `snprintf` formats G18f, no C under `src/` G17, raw `glBlendFunc` only in its owners G35), `scripts/check_modules.py` (module faces and pure/shell split, M001–M009), `scripts/check_ast.py` (second opinion on the `patsopt --jsonize-2` AST), `scripts/check_c_bindings.py` (C binding signatures and `$extype_struct` layouts against clang's AST, B001–B010; effect claims of C bindings in one table B009; known single trusts in one table B010), `scripts/check_tailcall.py` (on the generated C: no recursion T001/T002; no unproved signed/unsigned integer operation T003/T003u; float division only in `sys/nzfloat.dats` T004; each `assume` compiled once in its owner T005; no allocation reachable from the frame step or session I/O T006; narrowing conversions only in their owners T007; worst-case stack from `main` pinned, Debug <= 78592 and Release <= 49920 bytes T008; allocation sites equal a 16-row table of startup constructors T009; no threads T010; no signals T011; fixed float environment: no `fesetround`/`_mm_setcsr`, no value-changing float flags, `-ffp-contract=off` and `-fno-math-errno` required T012).
- `scripts/check_log_inventory.py`: each of the 66 structured log templates in `src/` is produced and checked by a named test (`tests/log_inventory.txt`; 2 are documented as unreachable).
- `scripts/check_proof_coverage.py`: every constructor returning a classed float (`NzF`/`PosF`/`UnitF`/`NnF`) has a CBMC harness in `tests/proofs/proofs.list`, and that harness asserts the class invariant (`inv_pos`, `inv_unit` ...) on the constructor's result (text-level match; wrong or missing class claim fails).
- `scripts/check_settings.py` (+ `--selftest`): total support table of the 65 brush settings (read / partial / ignored, with a gap code) and of the 18 inputs (`InputFrame` in `src/draw_engine/input_id.sats`: every input computed or explicitly neutral, e.g. tilt declination 90 for a pen without tilt); fails on a catalog brush that sets a setting the engine ignores unless it is an accepted gap, and on a sidebar slider whose setting the engine never reads (S001–S007). Accepted gaps are listed in `tests/proofs/ASSUMPTIONS.md`.
- `scripts/check_counters.py`: per-module counters (effect calls, unproved arithmetic, casts/airlocks, silent-default branches, bool flags, fuel, `if` depth) against `scripts/counters.toml`; a counter may only go down.
- Tests: `scripts/negative_tests.sh` (`tests/negative`: 94 programs that must not type-check; `tests/runtime`: 4 programs with an expected exit status; `tests/link_fixtures`: a second `assume` must fail to compile or link), `tests/alloc` (5 tests under ASan/LeakSanitizer with the ATS libc allocator), golden traces `tests/engine` (dab trace, no X11/GL; also built with gcc -O0, gcc -O2 and clang -O3 -march=native, all byte-identical), `tests/refdiff` (bit-level dab diff against the real libmypaint 1.6.1; every deviation is listed with a cause code in `tests/refdiff/expected.txt`), `tests/canvas` (GL call trace with a recording GL, plus the dab-limit spec), `tests/ui` (sidebar GL trace and layout test), `tests/app` (pure event-loop step), `tests/history` (undo ledger against a C reference model), `tests/fmath` (the libm port against MPFR), `tests/dab_angle` (the dab rotation angle, all 2^32 inputs against fmodf), `scripts/xi2_tests.sh` (XInput2 path against fake libX11/libXi), and the gate self-tests.
- `tests/proofs` (only with `VERIFY_PROOFS=1`): 135 CBMC proofs on the generated C (float preconditions, integer primitives, boundary parsers, X11 readers, float kernels).
- `scripts/check_paranoid.py` prints a one-line, non-blocking summary of everything the proofs do not cover.
- With the build: a Debug binary and a second ASan + LeakSanitizer + UBSan binary, then `scripts/app_smoke.sh` (real binary under Xvfb + xdotool, skipped if missing; scenarios (a)–(h), c3, c3b, c4, s1, s2, s3, k: session round trip, rejected session lines (including the retired `dockw` key), unwritable directory, `Xft.dpi` scale clicks and dock width, settings window clicks at q = 8 (dock side and background page reached at the doubled logical position, same session as q = 4), leak-free exit under LeakSanitizer, no display, shell event paths, and with `xorg.xwd` the (h) undo/redo pixel check and the (k) dock cache check: every change visible and identical to a forced rebuild after a resize round trip, at q = 4 and q = 8), `scripts/fault_tests.sh` (`LD_PRELOAD` fault injection: session file I/O, Xlib/GLX/XInput2 returns, clock and sleep failures, out-of-range X event fields) and `scripts/repro_check.sh` (two clean Release builds are identical after strip).

`scripts/gate_mutation.py` (not part of `verify.sh`, ~5 minutes) injects a violation for every rule id of every gate into a temporary copy of the tree and checks that the gate reports it.

## Effect proofs (`GL_IO`, `X_IO`, `FS_IO`, `CLOCK_IO`, `LOG_IO`)
Every effectful C boundary is declared once and borrows a linear proof: OpenGL in `src/gl/gl_io.sats` (`!GL_IO |`), X11 server calls in `src/x11/x_io.sats` (`!X_IO |`), files/environment in `src/sys/fs_io.sats` (`!FS_IO |`), clock/sleep in `src/sys/clock_io.sats` (`!CLOCK_IO |`), stderr diagnostics in `src/sys/log_io.sats` (`!LOG_IO |`). The five names are indices of two abstract views declared in `src/sys/capability.sats`: `WIN_IO(k)` (`X_IO`, `GL_IO`; owner `src/window/window.dats`) and `ENV_IO(k)` (`LOG_IO`, `CLOCK_IO`, `FS_IO`; owner `src/sys/effect_root.dats`). Only the owner sees the representation (a local dataview), so a proof can only be produced there: `X_IO` by a successful `display_open`, `GL_IO` by a successful `glctx_create`, `LOG_IO`/`CLOCK_IO`/`FS_IO` once per process by `env_open`; the matching close functions consume them. Forging, dropping or mixing proofs elsewhere is a type error (`tests/negative/effect_*`). There are no axioms (`praxi`) and no generic minting function. Pure code holds no proof: it receives effects as typed flat answers (`Reply(k, a)`: session lines and results, X events, the clock) and returns flat plans that the shell carries out.

Other boundary types: text is `Text(n)` (NUL termination is a typestate: C writers turn it into `TextRaw(n)` and only `text_seal` turns it back); C structs (`XEvent`, `XIRawEvent`, ...) are `$extype_struct` records whose fields are checked against the C headers; `Display`, `GlCtx`, `Vis`, `File`, `DevList` are address-indexed linear C handles (no `assume`) borrowed with `!`; XI2 raw event data is guarded by a `RAW_LIVE` proof. Handles `CanvasId(c)`/`BrushId(b)` are abstract, and the arenas `CanvasArena(n, nb)`/`BrushArena(n)` count their entries statically, so a handle beyond the count, a full arena or a handle of the wrong kind does not compile (a layer slot is the canvas index; there are no separate layer or curve handles). All state lives in linearly owned boxes freed at shutdown (LeakSanitizer-clean exit). Signed and unsigned integer arithmetic is proved not to overflow or wrap (`src/sys/bounded_int.sats`, `src/sys/bounded_uint.sats`; any unproved prelude integer operation in the generated C fails the gate), narrowing conversions live only in `src/sys/narrow.sats` (exact where the range is in the type, documented rounding or a runtime `*_try` rejection otherwise), and float divisors and ranges are carried by `NzF(s)` types (`src/sys/nzfloat.sats`); float division exists only in that owner. Results of calls are never silently discarded: they are consumed by exhaustive matches; for Xlib calls with a documented constant return, any other value becomes a typed result and a log line. External integers (window size, pointer position, wheel step, XI2 counts) are parsed once into range types; out-of-range values are visible, logged rejections. There are no raw memory calls (`malloc`/`free`/`memset`) in `src/`; the single `memcpy` binding reads Xlib-owned arrays in `src/x11/xlib_copy.dats`, with the length tied to the destination type. Proofs are erased at compile time (no runtime cost).

The full rule set (design principles, guarantees G01–G32, approved exceptions, the gates, what is machine-proved, and the frozen list of what is still trusted rather than proved) is in `.agents/skills/ats2-safety-guarantees/SKILL.md`.
