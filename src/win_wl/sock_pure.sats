// src/win_wl/sock_pure.sats
// SAF: soket kabugunun (win_wl/sock.dats) kararlari: soket yolu ve C donuslerinin siniflari.
#define SUN_PATH_N 108

// WAYLAND_DISPLAY: bos ise "wayland-0"; '/' ile basliyorsa tam yoldur, degilse XDG_RUNTIME_DIR/ad. Yol NUL'uyla birlikte
// SUN_PATH_N bayta sigmazsa ya da dizin gerekip bossa false (dizi o zaman kullanilmaz; her durumda butun baytlari yazilidir).
fun sun_path_set(p: &(@[char][SUN_PATH_N])? >> @[char][SUN_PATH_N], dir: string, name: string):<!wrt> bool = "ext#wl_sun_path_set"

// C donuslerinin ve boylarin siniflari (kabuk yalniz yorumlar; sonuc tipte kanittir).
fun some_bytes{n:int}(n: int(n)):<> bool(n > 0) = "ext#wl_some_bytes"
fun call_ok{r:int}(r: int(r)):<> bool(r == 0) = "ext#wl_call_ok"           // 0 donen C cagrisi
// Olcum basarili ve dosyada en az n bayt var.
fun size_holds{r,s,n:int}(r: int(r), s: lint(s), n: int(n)):<> bool(r == 0 && n <= s) = "ext#wl_size_holds"
fun has_room{e,n:int}(e: int(e), n: int(n)):<> bool(e < n) = "ext#wl_has_room"
fun poll_ready(r: int):<> bool = "ext#wl_poll_ready"                    // poll > 0: cagri beklemez
fun rights_cut(flags: int, bit: int):<> bool = "ext#wl_rights_cut"                 // MSG_CTRUNC: tanitici sigmadi, cekirdek kapatti
