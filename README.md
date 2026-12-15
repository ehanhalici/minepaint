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
- **Tile-based OpenGL canvas**: an unbounded canvas made of 1024x1024 tiles, with panning and zooming.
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
- **Small dependency set**: only `libX11`, `libXi` and `libGL`. No GTK/Qt and no `libm`: the math functions used are
  ported to ATS2 and correctly rounded.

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

Use `-r` for a Release build and `-d` for a Debug build. The script type-checks the sources, builds into `build/` and
launches `./build/minepaint`.

### Without Nix

Requirements:

- [ATS2 (Postiats)](http://www.ats-lang.org/) with `PATSHOME` set
- CMake ≥ 3.16
- Clang (and `lld` for Release)
- Development files for `libX11`, `libXi` (XInput2), `libXfixes` headers and `libGL`

```bash
mkdir -p build && cd build
cmake -DCMAKE_BUILD_TYPE=Release ..
make
./minepaint
```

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
