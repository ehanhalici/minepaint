#!/usr/bin/env bash
# scripts/musl_check.sh [dizin] [x11|wayland] (varsayilan build-verify-musl x11)
# musl'e statik tek ikili (CPU arka ucu): Release derlemesi, "gercekten tek ikili mi" denetimi ve uctan uca duman testi.
#   - derleme musl.nix kabugunda yapilir (statik X kutuphaneleri; nix-shell gerekir, yoksa HATA)
#   - ELF: yorumlayici (INTERP) yok, dinamik bolum / NEEDED yok
#   - glibc izi yok: GLIBC_ surum etiketi ikilide gecmez
#   - app_smoke.sh ayni ikiliyle (Xvfb/xdotool yoksa betik kendisi atlar). LD_PRELOAD'lu fault_tests ve sizinti denetimi
#     statik ikilide calisamaz: onlar glibc'li CPU ikilisinde kosar (verify.sh).
#   - wayland: app_smoke.sh yerine tests/wayland/e2e.py (sahte bilesimci) ve weston_smoke.sh; sysroot'ta X kutuphanesi yoktur
# verify.sh yalniz VERIFY_MUSL=1 iken cagirir.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
DIR="${1:-build-verify-musl}"; WIN="${2:-x11}"
case "$WIN" in x11|wayland) ;; *) echo "FAIL musl: pencere x11 ya da wayland olmali: $WIN"; exit 1 ;; esac
command -v nix-shell > /dev/null 2>&1 || { echo "FAIL musl: nix-shell PATH'te yok (musl.nix)"; exit 1; }

if ! nix-shell --pure musl.nix --argstr window "$WIN" --run "cmake -S . -B $(printf '%q' "$DIR") -DCMAKE_BUILD_TYPE=Release \
      -DMINEPAINT_BACKEND=cpu -DMINEPAINT_WINDOW=$WIN -DMINEPAINT_MUSL=ON > /dev/null && cmake --build $(printf '%q' "$DIR") -j${MP_BUILD_JOBS:-8}"; then
  echo "FAIL musl: derleme"; exit 1
fi
bin="$DIR/minepaint"
if readelf -lW "$bin" | grep -Eq '^ *(INTERP|DYNAMIC) '; then
  echo "FAIL musl: ikili statik degil (INTERP/DYNAMIC bolumu var)"; readelf -lW "$bin"; exit 1
fi
if grep -aq 'GLIBC_[0-9]' "$bin"; then
  echo "FAIL musl: ikilide GLIBC_ surum etiketi var"; exit 1
fi
echo "ok   musl: $WIN, statik tek ikili ($(stat -c %s "$bin") bayt)"
if [ "$WIN" = x11 ]; then
  bash scripts/app_smoke.sh "$bin" || exit 1
else
  python3 tests/wayland/e2e.py "$bin" || exit 1
  bash scripts/weston_smoke.sh "$bin" || exit 1
fi
