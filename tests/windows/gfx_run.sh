#!/usr/bin/env bash
# Direct3D 11 cizim arka ucunun (src/gfx_dx, src/surf_dx_win32) testleri.
#   pure   saf birimler (ucgen cevirme, piksel sinirlari, dab, kose halkasi, kararlar): Linux'ta ASan + UBSan; Windows gerekmez
#   scene  gfx_scene.c'nin kareleri: CPU (referans), OpenGL (Xvfb) ve Direct3D 11 (wine'in d3d11'i ve DXVK); gfx_diff.py
#          --judge: Direct3D'nin CPU'dan uzakligi OpenGL'inkini asamaz. Surucu ayrica sizinti sayar (gfx_dx_main.c)
#   faults her kurucunun basarisizligi, aygit kaybi, bozuk boyutlar: tek log satiri, cokme ve sizinti yok
#   bench  dab basina sure (olcudur, karar vermez)
# Kullanim (nix-shell windows.nix icinde): bash tests/windows/gfx_run.sh [pure|scene|faults|bench|all] [ekran no, varsayilan 151]
#   GFX_DRM=renderD128 GFX_ICD=.../nvidia_icd.json  scene gercek kartta: OpenGL ve Direct3D ayni kartta karsilasir (--judge-card)
# Kareler $GFX_KEEP verilirse orada kalir. Wine oneki gecicidir.
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT" || exit 1
WHAT="${1:-all}"
SCREEN="${2:-151}"
[ -n "${PATSHOME:-}" ] || { echo "HATA: PATSHOME tanimli degil (nix-shell icinde calistirin)" >&2; exit 1; }
WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-gfx-dx.XXXXXX")"
XPID=""
stop_screen() { if [ -n "$XPID" ]; then kill "$XPID" 2> /dev/null; wait "$XPID" 2> /dev/null; XPID=""; fi; }
finish() {
  [ -d "$WORK/prefix" ] && WINEPREFIX="$WORK/prefix" "$(dirname "$MINEPAINT_WINE")/wineserver" -k 2> /dev/null
  stop_screen
  rm -rf "$WORK"
}
trap finish EXIT
OUT="${GFX_KEEP:-$WORK/out}"
fail=0
COMMON=(src/canvas/{dab,tile,history,mark,view}_pure.dats src/sys/nzfloat.dats src/sys/fmath.dats)
WARN=(-Wall -Wextra -Wshadow -pedantic -Werror)

# units <dizin> <arka uc> <pencere> <derleyici ve bayraklar...> -- <birim...>: OBJS dizisini doldurur.
units() {
  local dir="$WORK/$1" d b; shift
  export MINEPAINT_BACKEND="$1" MINEPAINT_WINDOW="$2"; shift 2
  # shellcheck source=scripts/cflags.sh
  . "$ROOT/scripts/cflags.sh"
  local cc=()
  while [ "$1" != "--" ]; do cc+=("$1"); shift; done; shift
  mkdir -p "$dir"; OBJS=()
  for d in "$@"; do
    b="$dir/$(echo "$d" | tr / _)"; OBJS+=("$b.o")
    while [ "$(jobs -rp | wc -l)" -ge 4 ]; do sleep 0.05; done
    ( patsopt "${MP_IATS[@]}" -o "$b.c" -d "$d" > "$b.out" 2>&1 \
        && "${cc[@]}" "${MP_SYSFLAGS[@]}" -I src -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime" -w -c -o "$b.o" "$b.c" >> "$b.out" 2>&1 \
        || { echo "FAIL $d"; head -n 15 "$b.out"; } ) &
  done
  local j; for j in $(jobs -rp); do [ "$j" = "$XPID" ] || wait "$j"; done
}

screen() {
  Xvfb ":$SCREEN" -screen 0 1280x1024x24 -nolisten tcp -noreset > "$WORK/xvfb.log" 2>&1 & XPID=$!
  sleep 1
  kill -0 "$XPID" 2> /dev/null || { echo "HATA: Xvfb :$SCREEN acilamadi" >&2; XPID=""; exit 1; }
  export DISPLAY=":$SCREEN"
  # Xvfb'nin kipi 0 Hz'dir; DXVK'nin dxgi'si tazeleme hizina boler.
  local o; o="$(xrandr | awk '/ connected/{print $1; exit}')"
  xrandr --newmode mp60 109.00 1280 1368 1496 1712 1024 1027 1034 1063 && xrandr --addmode "$o" mp60 && xrandr --output "$o" --mode mp60
}

pure() {
  . "$ROOT/scripts/cflags.sh"
  local san=("${MP_ASAN_FLAGS[@]}" -fsanitize=undefined -fno-sanitize-recover=undefined)
  units pure cpu x11 clang -std=gnu99 -O1 -g "${san[@]}" -- "${COMMON[@]}" src/gfx_dx/{vert,rot,patch,fate,mix,hlsl}_pure.dats tests/windows/gfx_pure_glue.dats
  clang -std=gnu11 "${WARN[@]}" -O2 -g "${san[@]}" -o "$WORK/pure/run" tests/windows/gfx_pure_main.c "${OBJS[@]}" -lm \
    && env "${MP_ASAN_ENV[@]}" "$WORK/pure/run" || { echo "FAIL pure"; fail=1; }
}

linux_scene() { # gl | cpu
  local extra=() libs=()
  if [ "$1" = gl ]; then extra=(src/gfx_gl/*.dats); libs=(-lGL -lX11); else extra=(src/gfx_cpu/*.dats tests/gfx_cpu/scene_glue.dats); fi
  units "$1" "$1" x11 clang -std=gnu99 -O2 -- "${COMMON[@]}" "${extra[@]}" tests/windows/gfx_glue.dats
  mkdir -p "$OUT/$1"
  local main="gfx_$1_main.c" env=(LIBGL_ALWAYS_SOFTWARE=1) arg=()
  # GFX_DRM: OpenGL ornegi yazilimla degil o ekran kartinda cizilir (GFX_ICD ile ayni kart: DX ile GL dogrudan karsilasir).
  if [ "$1" = gl ] && [ -n "${GFX_DRM:-}" ]; then main=gfx_egl_main.c; libs+=(-lEGL); env=(); arg=("$GFX_DRM"); fi
  clang -std=gnu99 "${WARN[@]}" -O2 -o "$WORK/$1/run" "tests/windows/$main" tests/windows/gfx_scene.c "${OBJS[@]}" "${libs[@]+"${libs[@]}"}" -lm \
    && env "${env[@]+"${env[@]}"}" timeout 120 "$WORK/$1/run" "$OUT/$1" "${arg[@]+"${arg[@]}"}" || { echo "FAIL $1 sahnesi"; fail=1; }
}

windows_exe() {
  [ -e "$WORK/exe/gfx_dx.exe" ] && return
  : "${MINEPAINT_WINCC:?nix-shell windows.nix icinde calistirin}"
  units win dx win32 "$MINEPAINT_WINCC" -O2 -- "${COMMON[@]}" src/gfx_dx/*.dats src/surf_dx_win32/*.dats tests/windows/gfx_glue.dats tests/windows/gfx_dx_glue.dats
  mkdir -p "$WORK/exe" "$WORK/dxvk"
  "$MINEPAINT_DLLTOOL" -m i386:x86-64 -d cmake/windows_chkstk.def -l "$WORK/libchkstk.a"
  local c
  for c in gfx_dx_main gfx_scene; do "$MP_CC" "${MP_SYSFLAGS[@]}" -Wall -Wextra -Wshadow -Werror -O2 -c -o "$WORK/win/$c.o" "tests/windows/$c.c" || fail=1; done
  "$MP_CC" --target=x86_64-w64-mingw32 -nostdlib -fuse-ld=lld -Wl,--subsystem,console "$MINEPAINT_MINGW_LIB/crt2.o" -o "$WORK/exe/gfx_dx.exe" \
    "$WORK/win/gfx_dx_main.o" "$WORK/win/gfx_scene.o" "${OBJS[@]}" -L"$MINEPAINT_MINGW_LIB" -lmingw32 -lmingwex -lucrt "$WORK/libchkstk.a" \
    -lkernel32 -luser32 -lgdi32 -ld3d11 -ldxgi -ld3dcompiler_47 -ldxguid || { echo "FAIL gfx_dx.exe"; fail=1; }
  cp "$WORK/exe/gfx_dx.exe" "$MINEPAINT_DXVK/d3d11.dll" "$MINEPAINT_DXVK/dxgi.dll" "$WORK/dxvk/"
}

wine_run() { # exe | dxvk, sonra surucunun bagimsiz degiskenleri
  local dir="$1" over="mscoree,mshtml=" rc; shift
  if [ "$dir" = dxvk ]; then
    over="mscoree,mshtml=;d3d11,dxgi=n"
    # Yazilim Vulkan surucusu (lavapipe): kareler makineden bagimsiz. GFX_ICD ile gercek surucu secilir.
    export VK_ICD_FILENAMES="${GFX_ICD:-/run/opengl-driver/share/vulkan/icd.d/lvp_icd.x86_64.json}" DXVK_LOG_LEVEL=none
    # Xvfb'de DRI3 yoktur: Mesa'nin AMD/Intel surucusu kareyi ancak yazilimla sunar (cizim yine kartta).
    export MESA_VK_WSI_DEBUG=sw
  fi
  ( cd "$WORK/$dir" && WINEPREFIX="$WORK/prefix" WINEDEBUG=-all WINEDLLOVERRIDES="$over" timeout 180 "$MINEPAINT_WINE" gfx_dx.exe "$@" ) 2>&1 \
    | tr -d '\r' | grep -E '^(gfx_dx|FAIL|kurucu|[0-9]+ (dab|dortgen)|wine: |Assert)'
  rc="${PIPESTATUS[0]}"
  [ "$rc" -eq 0 ] || { echo "FAIL $dir $1 (rc=$rc)"; fail=1; }
}

scene() {
  linux_scene cpu
  linux_scene gl
  windows_exe
  local d how=--judge dirs=(exe dxvk)
  if [ -n "${GFX_DRM:-}" ]; then how=--judge-card dirs=(dxvk); fi   # wine'in kendi d3d11'i burada kartta kosmaz
  for d in "${dirs[@]}"; do
    mkdir -p "$OUT/$d"
    echo "== $d"
    wine_run "$d" scene "Z:$OUT/$d"
    python3 tests/windows/gfx_diff.py "$how" "$OUT/cpu" "$OUT/gl" "$OUT/$d" | grep -E 'FAIL|gfx_judge' || true
    python3 tests/windows/gfx_diff.py "$how" "$OUT/cpu" "$OUT/gl" "$OUT/$d" > /dev/null || fail=1
    python3 tests/windows/gfx_diff.py "$OUT/gl" "$OUT/$d" | tail -n 1 | sed "s/^gfx_diff:/OpenGL ile dogrudan:/"
  done
}

case "$WHAT" in
  pure) pure ;;
  scene) screen; scene ;;
  faults | bench) screen; windows_exe; for d in exe dxvk; do echo "== $d"; wine_run "$d" "$WHAT"; done ;;
  all) pure; screen; scene; for d in exe dxvk; do echo "== $d faults"; wine_run "$d" faults; done ;;
  *) echo "HATA: bilinmeyen kip $WHAT" >&2; exit 2 ;;
esac
echo "gfx_run: $WHAT $([ "$fail" -eq 0 ] && echo ok || echo FAIL)"
exit "$fail"
