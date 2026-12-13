// src/sys/fmath.sats
// Uygulamanin kullandigi libm islevlerinin ATS2 portlari (yuz). Her port, bu makinede bugun calisan glibc 2.42
// FMA ifunc kolunun (x86-64-v3: __expf_fma ...) sonucunu TUM 2^32 girdide bit bit verir (tests/fmath/run.sh kapsamli
// karsilastirma). Algoritmalar ARM optimized-routines'ten (MIT; THIRD_PARTY_NOTICES) ATS'e tasinmistir; bit kopyasi
// (float <-> tamsayi bit yorumu) yoktur: us ve anlamli aritmetikle okunur. Gerceklemesi sys/fmath.dats'tadir.
// Tanim kumesi (alan) tipte kisitli olan portlar (fm_logf, fm_fmodf) yalniz alanda libm ile bit bit aynidir; alan disi
// girdi tipte yoktur (sys/nzfloat.sats siniflari). Bilerek kabul edilen farklar: fm_fabsf NaN'in isaret bitini korur (libm temizler); errno yazilmaz.
staload "sys/nzfloat.sats"

// |x|: x <= 0 ise 0 - x (-0 -> +0, -inf -> +inf), degilse x. NaN girdi oldugu gibi doner.
fun fm_fabsf(x: float):<> float
// floorf(x): -0, NaN (sessizlestirilmis, yuk korunur), +-inf, |x| >= 2^23 ve alt normaller dahil libm ile bit bit ayni.
fun fm_floorf(x: float):<> float
// expf(x): glibc 2.42 __expf_fma ile bit bit ayni (tasma/alttan tasma kollari dahil; errno yok).
fun fm_expf(x: float):<> float
// sqrtf(x): derleyici yerlesigi __builtin_sqrtf; -fno-math-errno ile tek vsqrtss komutu (IEEE dogru yuvarlanmis karekok,
// libm sqrtf ile tum girdilerde bit bit ayni; errno yok).
fun fm_sqrtf(x: float):<> float
// logf(x). ALAN: x >= 0 (-0 dahil), +inf ya da NaN (her isaretle): NzF(s), s >= 1 (PosF) ya da s = ~2 (NnF). Alanda glibc
// 2.42 __logf_fma ile bit bit ayni (+-0 -> -inf, +inf -> +inf, NaN sessizlesir). Negatif sayi tipte yok.
fun fm_logf{s:int | s >= 1 || s == ~2}(x: NzF(s)):<> float
// fmodf(x, y). ALAN: x >= 0 (-0 dahil), +inf ya da NaN (NzF(s1), s1 >= 1 ya da ~2); y > 0 (alt normal dahil), +inf ya da NaN
// (NzF(s2), s2 >= 1). Alanda libm fmodf ile bit bit ayni (kesin sonuc; x = +inf -> NaN, y = +inf -> x).
fun fm_fmodf{s1,s2:int | s1 >= 1 || s1 == ~2; s2 >= 1}(x: NzF(s1), y: NzF(s2)):<> float
// hypotf(x, y): tum girdiler; libm hypotf ile bit bit ayni, tek fark: bir arguman +-inf, digeri sinyal NaN ise +inf (libm NaN).
fun fm_hypotf(x: float, y: float):<> float
