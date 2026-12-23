# MinePaint

A lightweight painting application for Linux/X11, written in **ATS2 (Postiats)**, with its own implementation of the
MyPaint brush engine.

![MinePaint](minePaint.png)

## Features

- **MyPaint brush engine in ATS2**: brush dynamics, pressure and speed inputs, smoothing (slow tracking),
  jitter and the brush catalog are reimplemented in ATS2. No libmypaint at runtime.
- **8 brush collections**: Classic, Favorites, Experimental, Deevad, Dieterle, Ramon, Tanda and Kaerhon, shown as a
  4-column grid of brush icons in the dock.
- **Tablet support (XInput2)**: pen pressure, and the eraser tip erases.
- **Tile-based canvas**: an unbounded canvas made of 1024x1024 tiles, with panning and zooming.
- **OpenGL or CPU rendering, chosen at build time**: the engine, the interface and the window talk to one drawing layer
  (`src/gfx`); behind it sits either OpenGL or a CPU renderer written entirely in ATS2. The CPU build does not link
  `libGL` and can be linked with musl into a single static binary.
- **Undo / redo**: `Ctrl+Z` / `Ctrl+Shift+Z`, up to 1000 strokes.
- **Dock**: colour picker (hue bar, saturation/value box, editable hex field), palette swatches, brush grid and
  sliders for size, opacity, hardness, scatter, smoothing, pressure and ellipse. The dock can be collapsed, and it can
  sit on the left or the right.
- **Settings window**: dock side and canvas background colour.
- **Session file**: settings and the selected brush are restored on the next start
  (`~/.config/minepaint/session.conf`, written atomically).
- **HiDPI**: the interface scale is read from the `Xft.dpi` X resource (100 % to 300 %).
- **Crisp vector text**: every label is a vector image generated from Noto Sans at build time. No font files or text
  rendering at runtime.
- **Turkish interface**.
- **Small dependency set**: only `libX11`, `libXi` and, for the OpenGL build, `libGL`. No GTK/Qt and no `libm`: the math
  functions used are ported to ATS2 and correctly rounded. Only POSIX functions are used, nothing specific to glibc.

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

Use `-r` for a Release build and `-d` for a Debug build. The script type-checks the sources, builds and launches the
program. An optional second argument picks the drawing back end:

| Command | Back end | Output |
|---|---|---|
| `bash compile.sh -r` | OpenGL (default) | `build/minepaint` |
| `bash compile.sh -r cpu` | CPU, no `libGL` | `build-cpu/minepaint` |
| `bash compile.sh -r musl` | CPU, one static binary linked with musl | `build-musl/minepaint` |

All of them build for the machine that compiles (`-march=native`). Pass `-march=<cpu>` to choose another target, with any
back end and with `-r` or `-d`. Use `-march=x86-64-v3` for a binary that has to run on other machines:

```bash
bash compile.sh -r musl -march=x86-64-v3
```

The CPU back end asks for memory as it goes: 4 MB for each 1024 x 1024 tile, reserved for the tile in the middle of the view
and its eight neighbours, plus undo history in 4 MB steps (up to 256 MB) and an image the size of the window. When memory runs
out the program keeps running: the canvas stops panning at that point and painting goes on. Undo history then wraps around in
the memory it has, and each new change overwrites the oldest one.

The musl build opens its own Nix shell (`musl.nix`). The static X libraries are not in the Nix binary cache, so the first
run compiles them from source. The static binary needs nothing but a running X server with a 24-bit TrueColor visual.

### Without Nix

Requirements:

- [ATS2 (Postiats)](http://www.ats-lang.org/) with `PATSHOME` set
- CMake ≥ 3.16
- Clang (and `lld` for Release)
- Development files for `libX11`, `libXi` (XInput2), `libXfixes` headers and, for the OpenGL build, `libGL`

```bash
mkdir -p build && cd build
cmake -DCMAKE_BUILD_TYPE=Release ..
make
./minepaint
```

Add `-DMINEPAINT_BACKEND=cpu` for the CPU build.

### Tests

Inside `nix-shell`:

```bash
bash scripts/verify.sh
```

`verify.sh` runs the type checks, source gates, unit and golden-trace tests, the builds and the end-to-end tests
(Xvfb). To also run the CBMC proofs:

```bash
VERIFY_PROOFS=1 bash scripts/verify.sh
```

## License

Third-party notices (ARM optimized-routines, CORE-MATH, Noto Sans OFL) are in `THIRD_PARTY_NOTICES`.
