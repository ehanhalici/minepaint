#!/usr/bin/env bash
# scripts/repro_check.sh: yeniden uretilebilir derleme (Faz 12.2). Ayni agac iki ayri temiz Release dizininde derlenir;
# strip edilmis ikililer bayt bayt aynidir. Ham ikililer farklidir: sembol tablosu derleme dizininin yolunu tasir
# (CMake'in uretilen C dosyalari derleme dizinindedir); strip yalniz o tabloyu ve hata ayiklama kesimlerini atar, kod ve
# veri kesimleri karsilastirilir. verify.sh cagirir (~30 s). Not: -march=native nedeniyle ikili makineye baglidir; iddia
# "ayni makinede ayni agac ayni ikili"dir.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1
WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-repro.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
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
