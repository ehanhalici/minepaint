#!/usr/bin/env bash
# Win32 pencere arka ucunun GERCEK pencereyle sinamasi: build_window.sh'in .exe'si wine64'te, Xvfb icindeki wine masaustunde kosar;
# xdotool gercek fare, tekerlek, tus, boyutlandirma ve kapatma yapar, yazilan olaylar beklenenle karsilastirilir (zamanlar silinir).
# KALEM SINANMAZ: wine64 11'de GetPointerPenInfo bostur (tests/windows/run.sh sahte Win32 ile sinar).
# Kullanim (nix-shell windows.nix icinde): bash tests/windows/run_window.sh
#   MP_DISPLAY  bos Xvfb ekrani (varsayilan 141)       WINEPREFIX  kendi oneki (varsayilan: gecici dizinde yeni)
# Yalniz kendi baslattigi surecleri kapatir. ~/.wine'a dokunmaz.
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
[ -n "${MINEPAINT_WINE:-}" ] || { echo "HATA: nix-shell windows.nix icinde calistirin" >&2; exit 1; }
WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-wine.XXXXXX")"
export WINEPREFIX="${WINEPREFIX:-$WORK/prefix}" WINEDEBUG=-all WINEDLLOVERRIDES="mscoree,mshtml=" DISPLAY=":${MP_DISPLAY:-141}"
WINESERVER="$(dirname "$MINEPAINT_WINE")/wineserver"
XPID=""
cleanup() {
  "$WINESERVER" -k > /dev/null 2>&1
  [ -n "$XPID" ] && kill "$XPID" 2> /dev/null
  [ -n "${KEEP:-}" ] || rm -rf "$WORK"
}
trap cleanup EXIT

EXE="$WORK/window.exe"
bash "$ROOT/tests/windows/build_window.sh" "$EXE" || { echo "FAIL derleme"; exit 1; }
Xvfb "$DISPLAY" -screen 0 1024x768x24 -nolisten tcp > "$WORK/xvfb.log" 2>&1 &
XPID=$!
for _ in $(seq 50); do xdotool getmouselocation > /dev/null 2>&1 && break; sleep 0.1; done
kill -0 "$XPID" 2> /dev/null || { echo "FAIL Xvfb acilmadi"; cat "$WORK/xvfb.log"; exit 1; }
"$MINEPAINT_WINE" wineboot -i > "$WORK/boot.log" 2>&1
# Pencere yoneticisi yok: wine kendi masaustunde pencereleri cizer, odagi ve cerceveyi kendisi yonetir.
"$MINEPAINT_WINE" reg add 'HKCU\Software\Wine\Explorer' /v Desktop /d Default /f > /dev/null 2>&1
"$MINEPAINT_WINE" reg add 'HKCU\Software\Wine\Explorer\Desktops' /v Default /d 1024x768 /f > /dev/null 2>&1
"$WINESERVER" -k; "$WINESERVER" -w   # masaustu sureci ayari yalniz acilirken okur: yeni onekte eskisi kapatilir

OUT="$WORK/out.txt"
"$MINEPAINT_WINE" "$EXE" 60 > "$OUT" 2> "$WORK/err.txt" &
for _ in $(seq 200); do grep -q '^expose' "$OUT" && break; sleep 0.1; done
sleep 1
total=0 fail=0
SEEN="$WORK/seen"; wc -l < "$OUT" > "$SEEN"   # okunmus satir sayisi (fresh alt kabukta kosar: dosyada tutulur)

# Son bakistan beri yazilanlar, zamanlar silinmis, ';' ile.
fresh() {
  local n seen; n="$(wc -l < "$OUT")"; seen="$(cat "$SEEN")"
  tail -n +"$((seen + 1))" "$OUT" | head -n "$((n - seen))" | tr -d '\r' \
    | sed -E 's/^((press|release) [A-Za-z]+ -?[0-9]+ -?[0-9]+) [0-9]+$/\1/; s/^(move -?[0-9]+ -?[0-9]+ [A-Za-z]+) [0-9]+$/\1/; s/^(key[+-] [a-z]+ [0-9]+) [0-9]+/\1/' | tr '\n' ';'
  echo "$n" > "$SEEN"
}
# step AD BEKLENEN KOMUT...: komut kosar, olaylar beklenir (en cok 3 sn), karsilastirilir.
step() {
  local name="$1" want="$2" got="" i; shift 2
  "$@"
  for i in $(seq 30); do
    sleep 0.1
    got="$got$(fresh)"
    [ "$got" = "$want" ] && break
  done
  sleep 0.15; got="$got$(fresh)"
  total=$((total + 1))
  if [ "$got" = "$want" ]; then echo "ok   $name"; else fail=$((fail + 1)); echo "FAIL $name"; echo "     beklenen: $want"; echo "     cikan:    $got"; fi
}
if [ -n "${EXPLORE:-}" ]; then . "$EXPLORE"; exit 0; fi

# drag X1 Y1 X2 Y2: kenardan ya da basliktan tutup cekme; Windows'un kipli dongusu calisir.
drag() {
  xdotool mousemove "$1" "$2"; sleep 0.2; xdotool mousedown 1; sleep 0.2
  xdotool mousemove $((($1 + $3) / 2)) $((($2 + $4) / 2)); sleep 0.2; xdotool mousemove "$3" "$4"; sleep 0.2; xdotool mouseup 1
}
second_window() { "$MINEPAINT_WINE" "$EXE" 3 > "$WORK/second.txt" 2>&1 & }
hold_space() { xdotool keydown space; sleep 1.2; xdotool keyup space; }

if head -n 3 "$OUT" | tr -d '\r' | tr '\n' ';' | grep -qx 'ACIK q=4 verdict=0;configure 640 480;expose;'; then echo "ok   acilis: 640x480 istemci alani, olcek q 4"
else fail=$((fail + 1)); echo "FAIL acilis"; head -n 5 "$OUT"; fi
total=1
# Pencere masaustunun (0,0) kosesindedir: istemci alani (4,30)'dan baslar.
step "hareket" "move 296 270 none;" xdotool mousemove 300 300
step "sol tus: once basincsiz ornek" "pen nib 0.800;press L 296 270;release L 296 270;" xdotool click 1
step "orta tus" "pen nib 0.800;press M 296 270;release M 296 270;" xdotool click 2
step "sag tus" "pen nib 0.800;press R 296 270;release R 296 270;" xdotool click 3
step "tekerlek yukari" "press up 296 270;release up 296 270;" xdotool click 4
step "tekerlek asagi" "press down 296 270;release down 296 270;" xdotool click 5
step "vurus pencere disinda surer (yakalama)" "pen nib 0.800;press L 296 270;move 696 570 L;release L 696 570;" \
  bash -c 'xdotool mousedown 1; sleep 0.2; xdotool mousemove 700 600; sleep 0.2; xdotool mouseup 1'
step "pencere disinda, tussuz: olay yok" "" xdotool mousemove 710 610
step "geri gelis" "move 296 270 none;" xdotool mousemove 300 300
step "rakam ve hex harfi" "key+ other 55;key- other 55;key+ other 97;key- other 97;" xdotool key 7 a
step "sayi takimi, enter, geri" "key+ other 13;key- other 13;key+ other 13;key- other 13;key+ other 8;key- other 8;" xdotool key KP_Enter Return BackSpace
step "Escape" "key+ escape 0;key- escape 0;" xdotool key Escape
step "Ctrl+Z" "key+ other 0;key+ undo 0;key- undo 0;key- other 0;" bash -c 'xdotool keydown ctrl; sleep 0.1; xdotool key z; sleep 0.1; xdotool keyup ctrl'
step "Ctrl+Shift+Z" "key+ other 0;key+ other 0;key+ redo 0;key- redo 0;key- other 0;key- other 0;" \
  bash -c 'xdotool keydown ctrl keydown shift; sleep 0.1; xdotool key z; sleep 0.1; xdotool keyup shift keyup ctrl'
step "Alt menuye girmez" "key+ other 0;key- other 0;key+ other 55;key- other 55;" bash -c 'xdotool key Alt_L; sleep 0.1; xdotool key 7'
hold_space; sleep 0.3; got="$(fresh)"; total=$((total + 1))
if echo "$got" | grep -Eqx 'key\+ space 0;(key- space 0 =;key\+ space 0;){3,}key- space 0;'; then echo "ok   bosluk: otomatik tekrar ciftleri, sonda gercek birakma"
else fail=$((fail + 1)); echo "FAIL bosluk"; echo "     cikan: $got"; fi
step "kenardan buyutme (kipli dongu)" "configure 695 529;expose;" drag 645 511 700 560
step "en kucuk boyut 450x350" "configure 450 350;" drag 700 560 100 100
step "basliktan tasima: olay yok" "" drag 200 15 300 60
step "odak baska pencereye gecti" "focus_out;" second_window
sleep 3; fresh > /dev/null
step "tasinan pencerede konum" "move 226 255 none;" xdotool mousemove 330 330
step "kapatma dugmesi" "close;KAPANDI;" xdotool mousemove 543 60 click 1
total=$((total + 1))
if grep -q '^LOG' "$OUT" "$WORK/second.txt"; then fail=$((fail + 1)); echo "FAIL gunluk satiri:"; grep '^LOG' "$OUT" "$WORK/second.txt"; else echo "ok   gunluk bos"; fi
echo "win32_window: total=$total fail=$fail"
[ "$fail" -eq 0 ]
