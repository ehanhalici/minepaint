#!/usr/bin/env bash
# scripts/repro_check.sh: yeniden uretilebilir derleme (Faz 12.2). Ayni agac iki ayri temiz Release dizininde derlenir;
# strip edilmis ikililer bayt bayt aynidir. Ham ikililer farklidir: sembol tablosu derleme dizininin yolunu tasir
# (CMake'in uretilen C dosyalari derleme dizinindedir); strip yalniz o tabloyu ve hata ayiklama kesimlerini atar, kod ve
# veri kesimleri karsilastirilir. verify.sh cagirir (~30 s). Not: -march=native nedeniyle ikili makineye baglidir; iddia
# "ayni makinede ayni agac ayni ikili"dir.
# Uretilmis yazi resmi (src/ui/text_art.{sats,dats}, scripts/gen_text_art.py): MP_TEXT_ART_FONT bir NotoSans.ttf yolunu
# gosteriyorsa ve python fontTools varsa yeniden uretilir ve depodakiyle bayt bayt karsilastirilir (font_path satiri
# haric: nix yolu makineye baglidir; font_sha256 satiri karsilastirilir). Degisken yoksa satir "atlandi" der; liste
# tazeligi her kosuda check_rules G34'tedir. Ornek: MP_TEXT_ART_FONT=$(nix-build '<nixpkgs>' -A noto-fonts
# --no-out-link)/share/fonts/noto/NotoSans.ttf (fontTools: nix-shell -p python3Packages.fonttools).
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1
WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-repro.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
if [ -n "${MP_TEXT_ART_FONT:-}" ] && python3 -c 'import fontTools' 2> /dev/null; then
  mkdir -p "$WORK/ta"
  if ! python3 scripts/gen_text_art.py "$MP_TEXT_ART_FONT" --out "$WORK/ta" 2> "$WORK/ta.log"; then
    echo "FAIL repro: text_art uretimi"; tail -n 5 "$WORK/ta.log"; exit 1
  fi
  for f in text_art.sats text_art.dats; do
    if ! cmp -s <(grep -v '^// font_path: ' "src/ui/$f") <(grep -v '^// font_path: ' "$WORK/ta/$f"); then
      echo "FAIL repro: src/ui/$f yeniden uretilenden farkli (scripts/gen_text_art.py)"; exit 1
    fi
  done
  echo "ok   repro: text_art yeniden uretimi depodakiyle bayt bayt ayni"
else
  echo "ok   repro: text_art yeniden uretimi atlandi (MP_TEXT_ART_FONT / fontTools yok; liste tazeligi G34)"
fi
for d in a b; do
  if ! cmake -S . -B "$WORK/$d" -DCMAKE_BUILD_TYPE=Release > "$WORK/$d.log" 2>&1 \
     || ! cmake --build "$WORK/$d" -j"${MP_BUILD_JOBS:-8}" >> "$WORK/$d.log" 2>&1; then
    echo "FAIL repro: Release derlemesi ($d)"; tail -n 20 "$WORK/$d.log"; exit 1
  fi
  strip -o "$WORK/$d.strip" "$WORK/$d/minepaint" || exit 1
done
if cmp -s "$WORK/a.strip" "$WORK/b.strip"; then
  echo "ok   repro: iki temiz Release derlemesi (strip) bayt bayt ayni ($(sha256sum < "$WORK/a.strip" | cut -c1-16))"
else
  echo "FAIL repro: iki temiz Release derlemesinin strip edilmis ikilileri farkli"; exit 1
fi
