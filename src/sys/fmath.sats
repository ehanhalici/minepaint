// src/sys/fmath.sats
// Matematik islevleri (yuz; gerceklemesi sys/fmath.dats). Hedef MATEMATIKSEL DOGRULUK, libm degil: her islev alaninda
// gercek degerin en yakina-cifte yuvarlanmis binary32'sini verir (alt normaller ve tasma dahil; tek istisna powf_unit:
// sadik, < 1 ulp). Denetim:
// tests/fmath/run.sh MPFR'a (24 bit, RNDN, mpfr_subnormalize) karsi; tek degiskenliler TUM alanda, iki degiskenliler yogun
// kume + rastgele; fm_floorf / fm_fabsf ayrica CBMC ozellikleriyle (tests/proofs/fmath_exact.c).
// fm_expf/fm_logf CORE-MATH'ten (MIT; THIRD_PARTY_NOTICES) tasinmistir; bit kopyasi yoktur (us ve anlamli
// aritmetikle). Tanim kumesi (alan) tipte kisitli olan islevlerde (fm_logf, fm_fmodf, powf_unit) alan disi girdi tipte
// yoktur (sys/nzfloat.sats siniflari). errno yazilmaz.
staload "sys/nzfloat.sats"

// |x|: NaN olmayan her x icin tam |x| (+-0 -> +0, +-inf -> +inf); NaN girdi -> NaN (isaret belirsiz). Govde aritmetik
// (`if x <= 0 then 0 - x else x`). CBMC: fmath_exact.c p_fabsf_exact.
fun fm_fabsf(x: float):<> float
// floor(x): IEEE 754 roundToIntegralTowardNegative (kesin): sonlu x icin r tamsayi, r <= x < r + 1, isaret x'inki (+-0
// korunur); +-inf aynen; NaN sessizlesir (yuk korunur). CBMC: fmath_exact.c; MPFR mpfr_floor ile tum 2^32 girdi.
fun fm_floorf(x: float):<> float
// exp(x): dogru yuvarlanmis (CORE-MATH cr_expf); tum 2^32 girdide MPFR ile ayni (tasma -> +inf, alttan tasma alt normal/0).
fun fm_expf(x: float):<> float
// sqrt(x): derleyici yerlesigi __builtin_sqrtf, -fno-math-errno ile tek vsqrtss komutu. IEEE 754 (5.4.1) squareRoot'u
// dogru yuvarlanmis islem olarak zorunlu kilar ve vsqrtss bunu donanimda saglar; tum 2^32 girdide MPFR mpfr_sqrt ile ayni.
fun fm_sqrtf(x: float):<> float
// log(x). ALAN: x >= 0 (-0 dahil), +inf ya da NaN (her isaretle): NzF(s), s >= 1 (PosF) ya da s = ~2 (NnF). Dogru
// yuvarlanmis (CORE-MATH cr_logf; +-0 -> -inf, +inf -> +inf, NaN sessizlesir); alandaki tum girdilerde MPFR ile ayni.
// Negatif sayi tipte yok.
fun fm_logf{s:int | s >= 1 || s == ~2}(x: NzF(s)):<> float
// fmod(x, y). ALAN: x >= 0 (-0 dahil), +inf ya da NaN (NzF(s1), s1 >= 1 ya da ~2); y > 0 (alt normal dahil), +inf ya da
// NaN (NzF(s2), s2 >= 1). KESIN: sonlu x, y icin r = x - n y, n tamsayi, 0 <= r < y (her zaman temsil edilir); x = +inf
// -> NaN, y = +inf -> x. MPFR mpfr_fmod ile yogun kume + rastgele.
fun fm_fmodf{s1,s2:int | s1 >= 1 || s1 == ~2; s2 >= 1}(x: NzF(s1), y: NzF(s2)):<> float
fun fm_hypotf(x: float, y: float):<> float
// b^e. ALAN: b ve e UnitF (0 <= . <= 1, -0 dahil, ya da NaN). SADIK (dogru yuvarlama degil): sonuc gercek b^e'yi
// kusatan iki binary32'den biri (< 1 ulp; alt normal dahil); sonuc UnitF (NaN yalniz NaN girdiden). IEEE 754 pow ozel
// degerleri: pow(1, e) = 1 ve pow(b, +-0) = 1 (NaN arguman olsa da); e = 1 -> b aynen. CBMC: fmath_exact.c p_powf_unit
// (kollar, sinif); sinir: el argumani (fmath.dats) + MPFR (tests/fmath).
fun powf_unit(b: UnitF, e: UnitF):<> UnitF
