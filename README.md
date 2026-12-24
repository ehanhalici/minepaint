# MinePaint

A lightweight painting application for Linux (X11 or Wayland) and Windows 10+, written in **ATS2 (Postiats)**, with its own implementation of the
MyPaint brush engine.

![MinePaint](minePaint.png)

## Features

- **MyPaint brush engine in ATS2**: brush dynamics, pressure and speed inputs, smoothing (slow tracking),
  jitter and the brush catalog are reimplemented in ATS2. No libmypaint at runtime.
- **8 brush collections**: Classic, Favorites, Experimental, Deevad, Dieterle, Ramon, Tanda and Kaerhon, shown as a
  4-column grid of brush icons in the dock.
- **Tablet support** (XInput2 on X11, `tablet-v2` on Wayland, Windows Ink on Windows): pen pressure, and the eraser tip erases.
- **Tile-based canvas**: an unbounded canvas made of 1024x1024 tiles, with panning and zooming.
- **OpenGL, Direct3D 11 or CPU rendering, chosen at build time**: the engine, the interface and the window talk to one drawing
  layer (`src/gfx`); behind it sits OpenGL (Linux), Direct3D 11 (Windows) or a CPU renderer written entirely in ATS2. The CPU build does not link
  `libGL` and can be linked with musl into a single static binary.
- **X11 or Wayland, chosen at build time**: the Wayland build speaks the protocol itself, in ATS2, without `libwayland` or any
  X library.
- **Windows**: one `minepaint.exe` (under 1 MB) that needs only DLLs shipped with Windows 10, cross-compiled from Linux.
- **Undo / redo**: `Ctrl+Z` / `Ctrl+Shift+Z`, up to 1000 strokes.
- **Dock**: colour picker (hue bar, saturation/value box, editable hex field), palette swatches, brush grid and
  sliders for size, opacity, hardness, scatter, smoothing, pressure and ellipse. The dock can be collapsed, and it can
  sit on the left or the right.
- **Settings window**: dock side and canvas background colour.
- **Session file**: settings and the selected brush are restored on the next start
  (`~/.config/minepaint/session.conf`, on Windows `%APPDATA%\MinePaint\session.conf`; written atomically).
- **HiDPI**: the interface scale is read from the `Xft.dpi` X resource, from the Wayland compositor, or from the
  Windows display settings (100 % to 300 %).
- **Crisp vector text**: every label is a vector image generated from Noto Sans at build time. No font files or text
  rendering at runtime.
- **Turkish interface**.
- **Small dependency set**: only `libX11`, `libXi` and, for the OpenGL build, `libGL`. The Wayland CPU build needs
  only the C library; Wayland with OpenGL adds `libOpenGL`, `libEGL` and `libgbm`. No GTK/Qt and no `libm`: the math
  functions used are ported to ATS2 and correctly rounded. On Linux only POSIX functions are used, nothing specific to glibc.

### Controls

| Input | Action |
|---|---|
| Left button / pen | paint |
| Right button / pen eraser tip | erase |
| Middle button, or `Space` + left button | pan |
| Mouse wheel | zoom |
| `Ctrl+Z` / `Ctrl+Shift+Z` | undo / redo |

## Building

Requires an x86-64-v3 CPU (AVX2/FMA).

### With Nix (recommended)

```bash
nix-shell --pure
```

Inside the shell:

```bash
bash compile.sh -r
```

Use `-r` for a Release build and `-d` for a Debug build. The script type-checks the sources of the chosen target, builds and
launches the program. It does not run the source gates or the tests; `scripts/verify.sh` does (see [Tests](#tests)). It uses 8
parallel jobs; set `MP_BUILD_JOBS` to change that. The target is Linux unless you add `windows` (see [Windows](#windows)):

```bash
bash compile.sh -r windows
```

Another optional word picks the drawing back end. On Linux:

| Command | Back end | Output |
|---|---|---|
| `bash compile.sh -r` | OpenGL (default) | `build/minepaint` |
| `bash compile.sh -r cpu` | CPU, no `libGL` | `build-cpu/minepaint` |
| `bash compile.sh -r musl` | CPU, one static binary linked with musl | `build-musl/minepaint` |

Add `wayland` for a Wayland window instead of X11 (`x11` is the default). The output directory gets a `-wayland` suffix:

```bash
bash compile.sh -r cpu wayland
```

The Linux builds are made for the machine that compiles (`-march=native`). Pass `-march=<cpu>` to choose another target, with any
back end and with `-r` or `-d`. Use `-march=x86-64-v3` for a binary that has to run on other machines:

```bash
bash compile.sh -r musl -march=x86-64-v3
```

The CPU back end asks for memory as it goes: 4 MB for each 1024 x 1024 tile, reserved for the tile in the middle of the view
and its eight neighbours, plus undo history in 4 MB steps (up to 256 MB) and an image the size of the window. When memory runs
out the program keeps running: the canvas stops panning at that point and painting goes on. Undo history then wraps around in
the memory it has, and each new change overwrites the oldest one.

The musl build opens its own Nix shell (`musl.nix`). The static X libraries are not in the Nix binary cache, so the first
run compiles them from source. The static binary needs nothing but a running X server with a 24-bit TrueColor visual. With
`wayland` there is no X library to compile, and the static binary (under 1 MB) needs only a Wayland compositor.

### Wayland notes

- The compositor must offer `xdg-shell` and version 5 or later of `wl_seat`. The OpenGL build also needs version 4 of `linux-dmabuf`.
- The window asks the compositor for a title bar. GNOME does not draw one, so the window has no title bar there.
- The interface scale is read once, at startup.

### Windows

The Windows program is built on Linux; the script opens its own Nix shell (`windows.nix`: Clang, the MinGW-w64 headers and
libraries, and Wine for running it):

```bash
bash compile.sh -r windows
```

| Command | Back end | Output |
|---|---|---|
| `bash compile.sh -r windows` | Direct3D 11 (default on Windows) | `build-win/minepaint.exe` |
| `bash compile.sh -r windows cpu` | CPU, drawn with GDI | `build-cpu-win/minepaint.exe` |

- Windows 10 or later, x86-64-v3 CPU. The Direct3D build needs a graphics card with feature level 10.0 or later, and about
  256 MB of video memory for the undo history.
- Error messages go to `stderr` (`minepaint.exe 2> errors.txt`), or to the debugger when there is none.
- If the graphics driver resets, the Direct3D build saves the settings and closes; the picture is lost. The CPU build is not affected.
- Drawing pauses while the window edge is being dragged.
- The Windows builds are tested under Wine, which cannot simulate a pen. `tests/windows/ELLE.md` (in Turkish) lists what has to be
  tried by hand on a real Windows machine.

### Without Nix

Requirements:

- [ATS2 (Postiats)](http://www.ats-lang.org/) with `PATSHOME` set
- CMake ≥ 3.16
- Clang (and `lld` for Release)
- Development files for `libX11`, `libXi` (XInput2), `libXfixes` headers and, for the OpenGL build, `libGL`
- For Wayland, no libraries with the CPU back end; `libOpenGL`, `libEGL` and `libgbm` with OpenGL

```bash
mkdir -p build && cd build
cmake -DCMAKE_BUILD_TYPE=Release ..
make
./minepaint
```

Add `-DMINEPAINT_BACKEND=cpu` for the CPU build and `-DMINEPAINT_WINDOW=wayland` for Wayland.

The code that depends on the operating system is in `src/os_*`, `src/win_*` and `src/surf_*`; there is no macOS back end yet.

### Tests

Inside `nix-shell`:

```bash
bash scripts/verify.sh
```

`verify.sh` runs the type checks, source gates, unit and golden-trace tests, the builds and the end-to-end tests
(Xvfb, a fake Wayland compositor and weston). To also run the CBMC proofs:

```bash
VERIFY_PROOFS=1 bash scripts/verify.sh
```

To run `verify.sh` automatically before every commit, turn on the repository's Git hook once per clone:

```bash
git config core.hooksPath .githooks
```

The hook checks exactly what is being committed, in a copy under `.git/verify`, and stops the commit if anything fails. The log is
`.git/verify/log`. `git commit --no-verify` skips the hook once.

Inside `nix-shell windows.nix`, `verify.sh` also builds both Windows programs and runs them under Wine, comparing the screen,
the session file and the log with the Linux builds.

## License

Third-party notices (ARM optimized-routines, CORE-MATH, Noto Sans OFL) are in `THIRD_PARTY_NOTICES`.
