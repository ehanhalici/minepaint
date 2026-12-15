// src/sys/ret.sats
// Etki kaniti tutan baglama islevlerinin (libc.dats, window/effects.dats) donus degerini sinifladigi SAF yuz. Kanit tutan
// islev yalniz YORUMLAR (kural M009): `= 0`, `>= 0`, `&&` gibi karar ve zaman/boyut aritmetigi burada, etkisiz yazilir.
// Ifadeler eski cagri yerlerindekilerin aynisidir (ayni karsilastirma, ayni islem sirasi).
staload "sys/nzfloat.sats"

// POSIX donusu basari (0) mu?
fun ret_zero(r: int):<> bool
// fputs donusu basari (>= 0) mu?
fun ret_nonneg(r: int):<> bool
// Genel int siniflayicilar (cagiran X sabitini ikinci arguman olarak verir).
fun ret_eq(r: int, expected: int):<> bool
fun ret_ne(r: int, other: int):<> bool
fun ret_pos(r: int):<> bool
fun ret_nonzero(r: int):<> bool
// r, a ya da b'ye esit mi (iki taraf da onceden hesaplanmis sabit; kisa devre gozlenmez).
fun ret_eq_either(r: int, a: int, b: int):<> bool
// ulong sifir mu (X atomu None = 0).
fun ulint_is_zero(u: ulint):<> bool
// Iki ham adres esit mi (strncpy donusu hedefe esit mi).
fun ptr_same(a: ptr, b: ptr):<> bool
// Iki onceden hesaplanmis sonucun birlesimi (iki taraf da zaten degerlendirilmistir; kisa devre yok).
fun ret_both(a: bool, b: bool):<> bool
// mp_format_path sonucu kapasiteye sigdi mi: 0 <= r < cap.
fun ret_fits(r: int, cap: int):<> bool
// timespec -> saniye: sec + nsec / 1e9.
fun timespec_seconds(sec: lint, nsec: lint):<> double
// nanosleep istegi: usec -> (tv_sec, tv_nsec) (isaretsiz bolme/kalan/carpma, ayni C anlami). Bolme ve kalan prelude g1
// imzasinda kanitlidir (bolen 1e6 > 0); carpma (usec mod 1e6) * 1000 < 1e9 <= UINT_MAX bounded_umul ile kanitlanir.
fun usec_to_sec{u:nat}(usec: uint(u)):<> lint
fun usec_to_nsec{u:nat}(usec: uint(u)):<> lint
