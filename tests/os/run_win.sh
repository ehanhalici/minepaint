#!/usr/bin/env bash
# Windows isletim sistemi arka ucunun (src/os_win) wine'daki testleri. Ikililer uygulamayla ayni bayraklarla derlenir ve
# pencere programidir (--subsystem,windows).
#  1. sozlesme (contract.dats): os_win'in ciktisi os_posix ve sahte arka ucunkiyle bayt bayt ayni; dolu disk dahil: APPDATA
#     8 KB'lik dolu bir tmpfs'tir (kendi ad alaninda, yetki gerekmez; wine /dev/full baglantisini silemez).
#  2. oturum (session.dats + session_io.c): gercek session_save/session_load; dosya Linux surumunun yazdigiyla bayt bayt ayni.
#     Yollar: Turkce, ANSI kod sayfasinda olmayan ve BMP disi harfler; APPDATA yok, bos, tam sinirda, cok uzun; salt okunur
#     hedef; acilamayan ve silinemeyen gecici dosya.
#  3. saat ve uyku (pace.dats), sayac -> saniye taramasi (ticks.dats) ve basarisiz Win32 cagrilari (win_fault.c).
# Kullanim (nix-shell windows.nix icinde): bash tests/os/run_win.sh     MP_TEST_JOBS: es zamanli derleme (varsayilan 5)
set -u

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT" || exit 1
for v in PATSHOME MINEPAINT_WINCC MINEPAINT_WINE MINEPAINT_DLLTOOL MINEPAINT_MINGW_LIB; do
  [ -n "${!v:-}" ] || { echo "HATA: $v tanimli degil (nix-shell windows.nix icinde calistirin)" >&2; exit 1; }
done
export MINEPAINT_BACKEND=cpu
unset MINEPAINT_OS
# shellcheck source=scripts/cflags.sh
MINEPAINT_WINDOW=x11 . "$ROOT/scripts/cflags.sh"
IATS=("${MP_IATS[@]}") P_FLAGS=("${MP_SYSFLAGS[@]}") NEUTRAL=() POSIX=(src/sys/stdio.dats)
# sys/stdio.dats gercek arka uclarin ISO C yarisidir: sahte arka uc onun yuzlerini kendi gercekler.
for d in "${MP_SYS_UNITS[@]}"; do case "$d" in src/sys/stdio.dats) ;; src/os_*) POSIX+=("$d") ;; *) NEUTRAL+=("$d") ;; esac; done
# shellcheck source=scripts/cflags.sh
MINEPAINT_WINDOW=win32 . "$ROOT/scripts/cflags.sh"
W_FLAGS=("${MP_SYSFLAGS[@]}") W_CC="$MP_CC" WIN=(src/sys/stdio.dats)
for d in "${MP_SYS_UNITS[@]}"; do case "$d" in src/os_*) WIN+=("$d") ;; esac; done
NEUTRAL+=(src/sys/effect_root.dats)
FAKE=(tests/os/fake/fake_os.dats)
APP=(src/window/effects.dats src/effect/need.dats src/draw_engine/*.dats src/brushes/*.dats tests/os/session.dats)
for d in src/ui/*.dats; do [ "$d" = src/ui/render.dats ] || APP+=("$d"); done

WORK="$(mktemp -d "${TMPDIR:-/tmp}/minepaint-os-win.XXXXXX")"
export WINEPREFIX="$WORK/prefix" WINEDEBUG=-all WINEDLLOVERRIDES="mscoree,mshtml=" LC_ALL=C.UTF-8
finish() { [ ! -d "$WINEPREFIX" ] || "$(dirname "$MINEPAINT_WINE")/wineserver" -k; chmod -R u+w "$WORK"; rm -rf "$WORK"; }
trap finish EXIT

# Hedef bayraklari ATS yollarindan ONCE gelir: windows.nix'in 64 bit size_t'li pats_ccomp_typedefs.h'i ATS'inkini ortmelidir
# (tersinde size_t 32 bite duser; saat_counter_negative bunu yakalar).
CFLAGS=(-std=gnu99 -U_FORTIFY_SOURCE -O1 -g -I src -I src/draw_engine -I "$PATSHOME" -I "$PATSHOME/ccomp/runtime")
base() { echo "$WORK/$(echo "$1" | sed 's|^src/||; s|^tests/|t_|; s|/|_|g; s|\.dats$||')"; }
# one BIRIM HEDEF...: uretilen C bir kez, nesneler hedef basina (posix, win, fault)
one() {
  local d="$1" b t; b="$(base "$1")"; shift
  patsopt "${IATS[@]}" -o "${b}_dats.c" -d "$d" > "$b.out" 2>&1 || { echo "FAIL $d"; head -n 15 "$b.out"; return; }
  for t in "$@"; do
    case "$t" in
      posix) clang "${CFLAGS[@]}" "${P_FLAGS[@]}" -w -c -o "$b.posix.o" "${b}_dats.c" ;;
      win) "$W_CC" "${W_FLAGS[@]}" "${CFLAGS[@]}" -w -c -o "$b.win.o" "${b}_dats.c" ;;
      fault) "$W_CC" "${W_FLAGS[@]}" "${CFLAGS[@]}" -include tests/os/win_fault.h -w -c -o "$b.fault.o" "${b}_dats.c" ;;
    esac >> "$b.out" 2>&1 || { echo "FAIL $d ($t)"; head -n 15 "$b.out"; return; }
  done
  grep -q '^#define ATS_DYNLOADFLAG 0' "$d" || grep -o '^[A-Za-z0-9_]*__dynload()' "${b}_dats.c" | head -n 1 | sed 's/()$//; s/.*/DL(&)/' > "$b.dl"
}
spawn() { while [ "$(jobs -rp | wc -l)" -ge "${MP_TEST_JOBS:-5}" ]; do wait -n; done; one "$@" & }
PROGS=(tests/os/contract.dats tests/os/pace.dats tests/os/ticks.dats)
for d in "${NEUTRAL[@]}" "${APP[@]}" "${PROGS[@]}"; do spawn "$d" posix win; done
spawn src/sys/stdio.dats posix win fault
for d in "${POSIX[@]:1}" "${FAKE[@]}"; do spawn "$d" posix; done
for d in "${WIN[@]:1}"; do spawn "$d" win fault; done
wait
for d in "${PROGS[@]}"; do rm -f "$(base "$d").dl"; done
cat "$WORK"/*.dl > "$WORK/os_dl.h" 2> /dev/null

objs() { local t="$1" d; shift; for d in "$@"; do echo "$(base "$d").$t.o"; done; }
WARN=(-Wall -Wextra -Wshadow -Werror -I "$WORK" -I tests/os)
CHK="$WORK/libchkstk.a"
"$MINEPAINT_DLLTOOL" -m i386:x86-64 -d cmake/windows_chkstk.def -l "$CHK" || exit 1
fail_link() { echo "FAIL baglama $1"; grep -E "error|undefined" "$WORK/$1.out" | head -n 20; exit 1; }
link_p() { local o="$1"; shift; clang "${CFLAGS[@]}" "${P_FLAGS[@]}" "${WARN[@]}" -o "$WORK/$o" "$@" > "$WORK/$o.out" 2>&1 || fail_link "$o"; }
# cmake/windows.cmake ile ayni baglama secenekleri
link_w() {
  local o="$1"; shift
  "$W_CC" "${W_FLAGS[@]}" "${CFLAGS[@]}" "${WARN[@]}" -nostdlib -fuse-ld=lld -Wl,--subsystem,windows -o "$WORK/$o" "$MINEPAINT_MINGW_LIB/crt2.o" \
    "$@" tests/os/win_std.c "-L$MINEPAINT_MINGW_LIB" -lmingw32 -lmingwex -lucrt "$CHK" -lkernel32 -luser32 > "$WORK/$o.out" 2>&1 || fail_link "$o"
}
mapfile -t N_P < <(objs posix "${NEUTRAL[@]}"); mapfile -t N_W < <(objs win "${NEUTRAL[@]}")
mapfile -t A_P < <(objs posix "${APP[@]}"); mapfile -t A_W < <(objs win "${APP[@]}")
mapfile -t O_P < <(objs posix "${POSIX[@]}"); mapfile -t O_F < <(objs posix "${FAKE[@]}")
mapfile -t O_W < <(objs win "${WIN[@]}"); mapfile -t O_X < <(objs fault "${WIN[@]}")
C="$(base tests/os/contract.dats)" P="$(base tests/os/pace.dats)" X=tests/os/win_fault.c
link_p posix "$C.posix.o" "${N_P[@]}" "${O_P[@]}"
link_p fake "$C.posix.o" "${N_P[@]}" "${O_F[@]}" tests/os/fake/fake_fs.c tests/os/fake/fake_full.c
link_p session tests/os/session_io.c "${A_P[@]}" "${N_P[@]}" "${O_P[@]}"
link_w contract.exe "$C.win.o" "${N_W[@]}" "${O_W[@]}"
link_w pace.exe "$P.win.o" "${N_W[@]}" "${O_W[@]}"
link_w ticks.exe "$(base tests/os/ticks.dats).win.o" "${N_W[@]}" "${O_W[@]}"
link_w session.exe tests/os/session_io.c "${A_W[@]}" "${N_W[@]}" "${O_W[@]}"
link_w contract_x.exe "$C.win.o" "${N_W[@]}" "${O_X[@]}" "$X"
link_w pace_x.exe "$P.win.o" "${N_W[@]}" "${O_X[@]}" "$X"
link_w session_x.exe tests/os/session_io.c "${A_W[@]}" "${N_W[@]}" "${O_X[@]}" "$X"

"$MINEPAINT_WINE" wineboot -i > "$WORK/boot.out" 2>&1 < /dev/null || { echo "FAIL wineboot"; tail -n 5 "$WORK/boot.out"; exit 1; }

total=0 fail=0
ok() { total=$((total + 1)); echo "ok   $1"; }
bad() { local f; total=$((total + 1)); fail=$((fail + 1)); echo "FAIL $1"; shift; for f in "$@"; do [ ! -e "$f" ] || { echo "  -- ${f##*/}"; head -n 12 "$f" | cut -c 1-300; }; done; }
same() { if cmp -s "$2" "$3"; then ok "$1"; else bad "$1" "$2" "$3"; fi; }
dos() { echo "Z:${1//\//\\}"; }
# win PROGRAM CIKTI APPDATA [arguman...]: cikti .out, gunluk .err, cikis kodu $rc
win() { local e="$1" o="$WORK/$2" a="$3"; shift 3; OS_APPDATA="$a" timeout 60 "$MINEPAINT_WINE" "$WORK/$e" "$@" > "$o.out" 2> "$o.err" < /dev/null; rc=$?; }
# full_win PROGRAM CIKTI ESKI [arguman...]: win gibi, ama APPDATA'da ESKI dosyasi ve bos yeri olmayan 8 KB'lik tmpfs. Sonuc
# dizini $WORK/CIKTI.after'a kopyalanir. Kendi wineserver'i ayni ad alaninda kossun diye prefix'in kopyasi kullanilir.
full_win() {
  local e="$1" o="$2" old="$3"; shift 3
  mkdir -p "$WORK/disk" "$WORK/$o.after"
  [ -d "$WORK/prefix_full" ] || cp -a "$WINEPREFIX" "$WORK/prefix_full"
  # shellcheck disable=SC2016
  WINEPREFIX="$WORK/prefix_full" OS_APPDATA="$(dos "$WORK/disk")" unshare --map-current-user --keep-caps --mount bash -c '
    set -e
    disk="$1" old="$2" after="$3" wine="$4"; shift 4
    mount -t tmpfs -o size=8k tmpfs "$disk"
    mkdir "$disk/MinePaint"; cp "$old" "$disk/MinePaint/session.conf"
    cat /dev/zero > "$disk/dolgu" 2> /dev/null || true
    r=0; timeout 60 "$wine" "$@" || r=$?
    "$(dirname "$wine")/wineserver" -w
    cp -a "$disk/MinePaint/." "$after/"
    exit $r' full "$WORK/disk" "$old" "$WORK/$o.after" "$MINEPAINT_WINE" "$WORK/$e" "$@" > "$WORK/$o.out" 2> "$WORK/$o.err" < /dev/null; rc=$?
}
line() { printf '{"level":"error","event":"%s","status":"failed","reason":"%s","fallback":"keep_previous_file"}\n' "$1" "$2"; }

# --- 1. Sozlesme ---
printf 'gunluk satiri\n' > "$WORK/log_line"
for s in files full; do
  h="$WORK/home_posix_$s"; mkdir -p "$h" "$WORK/home_win_$s"
  if [ "$s" = full ]; then
    mkdir -p "$h/.config/minepaint"; printf 'eski\n' | tee "$WORK/eski" > "$h/.config/minepaint/session.conf"
    ln -s /dev/full "$h/.config/minepaint/session.conf.tmp"
    OS_TEST=full full_win contract.exe c_win_full "$WORK/eski"
  else
    OS_TEST="$s" win contract.exe "c_win_$s" "$(dos "$WORK/home_win_$s")"
  fi
  OS_TEST="$s" HOME="$h" "$WORK/posix" > "$WORK/c_posix_$s" 2> /dev/null
  OS_TEST="$s" "$WORK/fake" > "$WORK/c_fake_$s" 2> /dev/null
  grep -q '^os_contract: GECTI$' "$WORK/c_posix_$s" || bad "sozlesme $s: posix" "$WORK/c_posix_$s"
  same "sozlesme $s: os_win = os_posix" "$WORK/c_win_$s.out" "$WORK/c_posix_$s"
  same "sozlesme $s: os_win = sahte" "$WORK/c_win_$s.out" "$WORK/c_fake_$s"
  same "sozlesme $s: gunluk baytlari" "$WORK/c_win_$s.err" "$WORK/log_line"
done

# --- 2. Oturum ---
: > "$WORK/empty"
mkdir -p "$WORK/lh"
HOME="$WORK/lh" "$WORK/session" 0.3 save > "$WORK/l1.out" 2> "$WORK/l1.err"; cp "$WORK/lh/.config/minepaint/session.conf" "$WORK/ref1"
HOME="$WORK/lh" "$WORK/session" load 0.7123 save load > "$WORK/l2.out" 2> "$WORK/l2.err"; cp "$WORK/lh/.config/minepaint/session.conf" "$WORK/ref2"
if [ -s "$WORK/ref1" ] && ! cmp -s "$WORK/ref1" "$WORK/ref2" && [ ! -s "$WORK/l1.err" ] && [ ! -s "$WORK/l2.err" ]; then ok "Linux oturumu yazildi"; else bad "Linux oturumu" "$WORK/l1.err" "$WORK/l2.err"; fi

# oturum AD DIZIN: kaydet; yukle, degistir, kaydet, yukle
oturum() {
  local n="$1" d="$2" f="$2/MinePaint/session.conf"
  mkdir -p "$d"
  win session.exe "$n.1" "$(dos "$d")" 0.3 save
  same "$n: ilk kayit Linux'unkiyle ayni" "$f" "$WORK/ref1"
  same "$n: ilk kayitta gunluk bos" "$WORK/$n.1.err" "$WORK/empty"
  win session.exe "$n.2" "$(dos "$d")" load 0.7123 save load
  same "$n: yukle + kaydet Linux'unkiyle ayni" "$f" "$WORK/ref2"
  same "$n: yukleme sonucu" "$WORK/$n.2.out" "$WORK/l2.out"
  same "$n: gunluk bos" "$WORK/$n.2.err" "$WORK/empty"
  if [ "$(find "$d" -mindepth 1 | wc -l)" = 2 ]; then ok "$n: baska dosya yok"; else bad "$n: artik dosya"; find "$d"; fi
}
oturum duz "$WORK/a/Roaming"
oturum turkce "$WORK/a/Çağrı Şükrü/Roaming"
oturum japonca "$WORK/a/日本 太郎/Roaming"
oturum bmp_disi "$WORK/a/😀 ğ/Roaming"

# Tam sinir: %APPDATA% + "\MinePaint\session.conf.tmp" (27 birim) + sonlandirici = 260 birim (MAX_PATH).
dir_of() { # DOS yolu tam $1 birim olan dizin
  local d="$WORK/uzun_$1" left
  left=$(($1 - 2 - ${#d}))
  while [ "$left" -gt 60 ]; do d="$d/$(printf 'x%.0s' $(seq 1 49))"; left=$((left - 50)); done
  echo "$d/$(printf 'y%.0s' $(seq 1 $((left - 1))))"
}
oturum sinirda "$(dir_of 232)"
no_path() { # AD APPDATA DIZIN [yuklemede de ret]
  win session.exe "$1" "$2" load 0.3 save
  { [ -z "${4:-}" ] || printf '{"level":"warn","event":"session_load","status":"rejected","reason":"no_session_path","fallback":"defaults"}\n'
    printf '{"level":"error","event":"session_save","status":"failed","reason":"no_session_path","fallback":"session_not_saved"}\n'; } > "$WORK/$1.want"
  same "$1: tipli ret" "$WORK/$1.err" "$WORK/$1.want"
  if [ "$rc" = 0 ] && { [ -z "$3" ] || [ -z "$(find "$3" -name 'session.conf*')" ]; }; then ok "$1: dosya yazilmadi"; else bad "$1: rc=$rc ya da dosya yazildi"; fi
}
long="$(dir_of 233)"; mkdir -p "$long"
no_path bir_fazla "$(dos "$long")" "$long"       # session.conf sigar (okunur, yok), .tmp sigmaz
long="$(dir_of 400)"; mkdir -p "$long"
no_path cok_uzun "$(dos "$long")" "$long" evet
no_path appdata_yok "-" "" evet
no_path appdata_bos "=" "" evet

# --- Basarisiz dosya islemleri: eski dosya bayt bayt kalir, tek satir log ---
kept() { # AD NEDEN: win'den sonra
  line session_save "$2" > "$WORK/$1.want"
  same "$1: gunluk $2" "$WORK/$1.err" "$WORK/$1.want"
  same "$1: eski dosya yerinde" "$WORK/$1/MinePaint/session.conf" "$WORK/ref1"
}
prep() { mkdir -p "$WORK/$1/MinePaint"; cp "$WORK/ref1" "$WORK/$1/MinePaint/session.conf"; }
prep hedef_salt_okunur; chmod 444 "$WORK/hedef_salt_okunur/MinePaint/session.conf"
win session.exe hedef_salt_okunur "$(dos "$WORK/hedef_salt_okunur")" 0.9 save; kept hedef_salt_okunur rename_failed
[ ! -e "$WORK/hedef_salt_okunur/MinePaint/session.conf.tmp" ] && ok "hedef_salt_okunur: gecici dosya silindi" || bad "hedef_salt_okunur: gecici dosya kaldi"
prep tmp_salt_okunur; echo eski > "$WORK/tmp_salt_okunur/MinePaint/session.conf.tmp"; chmod 444 "$WORK/tmp_salt_okunur/MinePaint/session.conf.tmp"
win session.exe tmp_salt_okunur "$(dos "$WORK/tmp_salt_okunur")" 0.9 save; kept tmp_salt_okunur open_tmp_failed
prep tmp_dizin; mkdir "$WORK/tmp_dizin/MinePaint/session.conf.tmp"
win session.exe tmp_dizin "$(dos "$WORK/tmp_dizin")" 0.9 save; kept tmp_dizin open_tmp_failed
full_win session.exe disk_dolu "$WORK/ref1" 0.9 save
line session_save sync_failed > "$WORK/disk_dolu.want"
same "disk_dolu: gunluk sync_failed" "$WORK/disk_dolu.err" "$WORK/disk_dolu.want"
same "disk_dolu: eski dosya yerinde" "$WORK/disk_dolu.after/session.conf" "$WORK/ref1"
[ ! -e "$WORK/disk_dolu.after/session.conf.tmp" ] && ok "disk_dolu: gecici dosya silindi" || bad "disk_dolu: gecici dosya kaldi"
for f in flush:sync_failed sync:sync_failed close:write_failed move:rename_failed; do
  n="hata_${f%%:*}"; prep "$n"
  OS_FAULT="${f%%:*}" win session_x.exe "$n" "$(dos "$WORK/$n")" 0.9 save; kept "$n" "${f##*:}"
  [ ! -e "$WORK/$n/MinePaint/session.conf.tmp" ] && ok "$n: gecici dosya silindi" || bad "$n: gecici dosya kaldi"
done

# --- 3. Saat, uyku, gunluk ---
paced() { # AD: pace ciktisi butun iddialar ok, gecen sure dis saatle tutarli
  local us wall="$2"
  us="$(sed -n 's/^us //p' "$WORK/$1.out")"
  if [ "$rc" = 0 ] && [ "$(grep -c '^ok ' "$WORK/$1.out")" = 7 ] && [ ! -s "$WORK/$1.err" ] && [ "${us:-0}" -ge 302504 ] && [ "$us" -le "$wall" ]; then
    ok "$1: hicbir uyku kisa degil, saat geri gitmiyor (uykularin toplami 302504, gecen $us, disaridan $wall us)"
  else bad "$1 (rc=$rc, dis saat $wall us)" "$WORK/$1.out" "$WORK/$1.err"; fi
}
now() { echo "${EPOCHREALTIME/[.,]/}"; }
t0="$(now)"; win pace.exe uyku -; paced uyku $(($(now) - t0))
win ticks.exe adim -
[ "$rc" = 0 ] && [ "$(grep -c '^ok ' "$WORK/adim.out")" = 1 ] && ok "adim: $(sed 's/^ok *//' "$WORK/adim.out" | tr -d '\r')" || bad "adim (rc=$rc)" "$WORK/adim.out"
export OS_DEBUG_OUT="$(dos "$WORK/debug")"
for f in timer timer_set timer_wait timer_close; do
  rm -f "$WORK/debug"; t0="$(now)"
  OS_FAULT="$f" win pace_x.exe "uyku_$f" -; paced "uyku_$f" $(($(now) - t0))
  [ ! -e "$WORK/debug" ] && ok "uyku_$f: her zamanlayici kapatildi" || bad "uyku_$f" "$WORK/debug"
done
printf '{"level":"warn","event":"clock_read","status":"rejected","reason":"performance_counter_failed","fallback":"time_zero"}\n' > "$WORK/clock.want"
for f in counter counter_negative frequency frequency_zero; do
  OS_FAULT="$f" win pace_x.exe "saat_$f" -
  same "saat_$f: tipli ret ve nedeni" "$WORK/saat_$f.err" "$WORK/clock.want"
done
mkdir -p "$WORK/g"
for f in write_partial write write_stall stderr_null stderr_invalid; do
  rm -rf "$WORK/debug" "$WORK/g/MinePaint"
  OS_FAULT="$f" OS_TEST=files win contract_x.exe "gunluk_$f" "$(dos "$WORK/g")"
  [ -e "$WORK/debug" ] || : > "$WORK/debug"
  same "gunluk_$f: program surer" "$WORK/gunluk_$f.out" "$WORK/c_posix_files"
  if [ "$f" = write_partial ]; then
    same "gunluk_$f: satir butun" "$WORK/gunluk_$f.err" "$WORK/log_line"; same "gunluk_$f: ikinci kez yazilmadi" "$WORK/debug" "$WORK/empty"
  else
    same "gunluk_$f: satir hata ayiklayicida" "$WORK/debug" "$WORK/log_line"; same "gunluk_$f: stderr bos" "$WORK/gunluk_$f.err" "$WORK/empty"
  fi
done

echo "os_win_tests: total=$total fail=$fail"
[ "$fail" -eq 0 ]
