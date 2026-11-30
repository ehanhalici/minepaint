#!/usr/bin/env bash
# Statik tip denetimi + build kapisi.
# Kullanim: scripts/verify.sh [--no-build]

set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1

if [ -z "${PATSHOME:-}" ]; then
  echo "HATA: PATSHOME tanimli degil (nix-shell icinde calistirin)" >&2
  exit 1
fi

INCLUDES=(-IATS src -IATS src/draw_engine -IATS "$PATSHOME" -IATS "$PATSHOME/share")
TC_LOG="$(mktemp)"
trap 'rm -f "$TC_LOG"' EXIT

fail=0
total=0

check_file() {
  local mode="$1" file="$2"
  total=$((total + 1))
  if ! patsopt -tc "${INCLUDES[@]}" "$mode" "$file" > "$TC_LOG" 2>&1; then
    fail=$((fail + 1))
    echo "FAIL $file"
    head -n 20 "$TC_LOG"
  fi
}

while IFS= read -r f; do check_file -s "$f"; done < <(find src -name '*.sats' | sort)
while IFS= read -r f; do check_file -d "$f"; done < <(find src -name '*.dats' | sort)


# .hats dosyalari tek basina da tip denetiminden gecmeli (include edenlerin ortak on ekiyle).
check_hats() {
  local h="$1" wrapper
  if head -n 5 "$h" | grep -q '^// fragment:'; then return 0; fi
  wrapper="$(mktemp --suffix=.dats)"
  {
    echo '#include "share/atspre_define.hats"'
    echo '#include "share/atspre_staload.hats"'
    echo '#include "draw_engine/minepaint_types.hats"'
    echo '#include "sys/airlock.hats"'
    echo "#include \"$ROOT/$h\""
  } > "$wrapper"
  total=$((total + 1))
  if ! patsopt -tc "${INCLUDES[@]}" -d "$wrapper" > "$TC_LOG" 2>&1; then
    fail=$((fail + 1))
    echo "FAIL $h (tek basina)"
    head -n 20 "$TC_LOG"
  fi
  rm -f "$wrapper"
}
while IFS= read -r f; do check_hats "$f"; done < <(find src -name '*.hats' | sort)

# .cats / cprelude.h: C sozdizimi (clang) denetimi.
if command -v clang > /dev/null 2>&1; then
  total=$((total + 1))
  if ! echo | clang -fsyntax-only -x c -I src -include src/sys/cprelude.h - > "$TC_LOG" 2>&1; then
    fail=$((fail + 1)); echo "FAIL src/sys/cprelude.h (C sozdizimi)"; head -n 20 "$TC_LOG"
  fi
fi

# Kural kapisi (.agents/skills/ats2-safety-guarantees/SKILL.md G01..G30 + eski R1..R19): yasakli simgeler,
# assume sahipleri, praxi yeri, metriksiz ozyineleme, kacis yapilari, sinir listeleri. Rapor kipindeki kurallar
# `[rapor]` ile yazilir ve sonucu etkilemez; VERIFY_STRICT=1 her kapiyi --strict ile kosar.
STRICT_FLAG=()
if [ "${VERIFY_STRICT:-0}" = "1" ]; then STRICT_FLAG=(--strict); fi
run_gate() {
  local name="$1"; shift
  total=$((total + 1))
  if ! "$@"; then
    fail=$((fail + 1)); echo "FAIL $name"
  fi
}
run_gate "kural kapisi (scripts/check_rules.py)" python3 scripts/check_rules.py "${STRICT_FLAG[@]}"
# G24 modul sinirlari (M001..M003).
run_gate "modul kapisi (scripts/check_modules.py)" python3 scripts/check_modules.py "${STRICT_FLAG[@]}"
# G18 C baglama imzalari (clang JSON AST).
if command -v clang > /dev/null 2>&1; then
  run_gate "C baglama kapisi (scripts/check_c_bindings.py)" python3 scripts/check_c_bindings.py "${STRICT_FLAG[@]}"
fi
# G27 negatif tip testleri + G13/G20 calisma zamani durma testleri.
run_gate "negatif testler (scripts/negative_tests.sh)" bash scripts/negative_tests.sh

echo "patsopt -tc + kapilar: total=$total fail=$fail"
if [ "$fail" -ne 0 ]; then
  exit 1
fi

if [ "${1:-}" = "--no-build" ]; then
  exit 0
fi

BUILD_DIR="${BUILD_DIR:-build-verify}"
cmake -S . -B "$BUILD_DIR" -DCMAKE_BUILD_TYPE=Debug > /dev/null || exit 1
cmake --build "$BUILD_DIR" -j"$(nproc)" || exit 1
echo "verify: OK"
