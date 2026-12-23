// src/os_posix/os_pure.sats
// SAF: POSIX isletim sistemi arka ucunun hesaplari. Kapali dizindir (kural M005): yalniz src/os_posix ice alir.
staload "sys/buf.sats"
staload "sys/fs_io.sats"

// timespec -> saniye: sec + nsec / 1e9.
fun timespec_seconds(sec: lint, nsec: lint):<> double
// nanosleep istegi: usec -> (tv_sec, tv_nsec) (isaretsiz bolme/kalan/carpma). Bolme ve kalan prelude g1 imzasinda
// kanitlidir (bolen 1e6 > 0); carpma (usec mod 1e6) * 1000 < 1e9 <= UINT_MAX bounded_umul ile kanitlanir.
fun usec_to_sec{u:nat}(usec: uint(u)):<> lint
fun usec_to_nsec{u:nat}(usec: uint(u)):<> lint

// 0 donen C cagrisi basarilidir; sonuc tipte r'ye baglidir (kalicilik kanitlari bununla acilir).
fun call_ok{r:int}(r: int(r)):<> bool(r == 0)

// Ayar dosyalari HOME altindadir: ~/.config/minepaint/session.conf ve ayni dizindeki gecici hali.
fun config_suffix{k:int}(which: ConfigFile(k)):<> string
fun mode_text{m:int}(mode: FileMode(m)):<> string
// home + suffix yolunu tampona yazar. home bossa ya da yol NUL'uyla sigmazsa false (tampon o zaman kullanilmaz).
fun config_path{n:pos}(buf: !Text(n), cap: int(n), home: string, suffix: string):<!wrt> bool
