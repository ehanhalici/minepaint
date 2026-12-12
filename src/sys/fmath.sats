// src/sys/fmath.sats
// Uygulamanin kullandigi libm islevlerinin ATS2 portlari (yuz). Her port, bu makinede bugun calisan glibc 2.42
// FMA ifunc kolunun (x86-64-v3: __expf_fma ...) sonucunu TUM 2^32 girdide bit bit verir (tests/fmath/run.sh kapsamli
// karsilastirma). Algoritmalar ARM optimized-routines'ten (MIT; THIRD_PARTY_NOTICES) ATS'e tasinmistir; bit kopyasi
// (float <-> tamsayi bit yorumu) yoktur: us ve anlamli aritmetikle okunur. Gerceklemesi sys/fmath.dats'tadir.
// Bilerek kabul edilen farklar: fm_fabsf NaN'in isaret bitini korur (libm temizler); errno yazilmaz.

// |x|: x <= 0 ise 0 - x (-0 -> +0, -inf -> +inf), degilse x. NaN girdi oldugu gibi doner.
fun fm_fabsf(x: float):<> float
// floorf(x): -0, NaN (sessizlestirilmis, yuk korunur), +-inf, |x| >= 2^23 ve alt normaller dahil libm ile bit bit ayni.
fun fm_floorf(x: float):<> float
// expf(x): glibc 2.42 __expf_fma ile bit bit ayni (tasma/alttan tasma kollari dahil; errno yok).
fun fm_expf(x: float):<> float
// sqrtf(x): derleyici yerlesigi __builtin_sqrtf; -fno-math-errno ile tek vsqrtss komutu (IEEE dogru yuvarlanmis karekok,
// libm sqrtf ile tum girdilerde bit bit ayni; errno yok).
fun fm_sqrtf(x: float):<> float
