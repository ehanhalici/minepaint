// src/sys/text_io.dats
// Text(n) yazicilari: her ham C yazicisi yalniz `!TextRaw(n)` odunc alir (n baytlik array_v; NUL garantisi yok); sarmalayici
// once text_unseal (Text >> TextRaw, yalniz gorunum), sonra text_seal (son bayta ATS'te 0) yapar. Bir sarmalayici muhru
// unutursa `!Text(n)` parametresi cikista geri kazanilamaz ve derleme basarisiz olur. Boylece sscanf/fopen/mkdir/
// rename/fputs tuketicilerinin NUL onkosulu derleyici tarafindan kanitlanir.
// snprintf ailesi dogrudan `mac#snprintf` ile baglanir (kapasite tamponun statik indeksinden size_t(n); G18).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/bounded_int.hats"
staload "sys/buf.sats"
staload "sys/fs_io.sats"
staload "sys/text_io.sats"

// snprintf(3) dogrudan baglanir (C yardimcisi yoktur): degisken argumanli oldugundan her arguman turu icin ayri bir
// ATS bildirimi vardir (hepsi `mac#snprintf`). Kapasite tamponun statik indeksinden gelen `size_t(n)`'dir (n >= 1);
// negatif donus (bicimleme hatasi) ATS'te ~1'e indirgenir (fmt_len).
extern fun c_snprintf_d{l:addr}{n:pos}(
    b: !TextRawAt(l, n),
    cap: size_t(n),
    fmt: string,
    v: double
):<!wrt> int = "mac#snprintf"
extern fun c_snprintf_i{l:addr}{n:pos}(
    b: !TextRawAt(l, n),
    cap: size_t(n),
    fmt: string,
    v: int
):<!wrt> int = "mac#snprintf"
extern fun c_snprintf_ddd{l:addr}{n:pos}(
    b: !TextRawAt(l, n),
    cap: size_t(n),
    fmt: string,
    x: double,
    y: double,
    z: double
):<!wrt> int = "mac#snprintf"
extern fun c_snprintf_iddd{l:addr}{n:pos}(
    b: !TextRawAt(l, n),
    cap: size_t(n),
    fmt: string,
    i: int,
    x: double,
    y: double,
    z: double
):<!wrt> int = "mac#snprintf"
extern fun c_snprintf_ss{l:addr}{n:pos}(
    b: !TextRawAt(l, n),
    cap: size_t(n),
    fmt: string,
    s1: string,
    s2: string
):<!wrt> int = "mac#snprintf"

// snprintf donusu: >= 0 yazilmak istenen bayt sayisi, < 0 bicimleme hatasi (-> ~1).
fn fmt_len(r: int):<> FmtLen = let
    val k = airlock_int(r)
in
    if k >= 0 then k else ~1
end

implement mp_snprintf_f{n}(b, cap, fmt, v) = let
    val () = text_unseal(b)
    val r = c_snprintf_d(b, g1int2uint_int_size(cap), fmt, v)
    val () = text_seal(b, cap)
in
    fmt_len(r)
end

implement mp_snprintf_i{n}(b, cap, fmt, v) = let
    val () = text_unseal(b)
    val r = c_snprintf_i(b, g1int2uint_int_size(cap), fmt, v)
    val () = text_seal(b, cap)
in
    fmt_len(r)
end

implement mp_snprintf_fff{n}(b, cap, fmt, x, y, z) = let
    val () = text_unseal(b)
    val r = c_snprintf_ddd(b, g1int2uint_int_size(cap), fmt, x, y, z)
    val () = text_seal(b, cap)
in
    fmt_len(r)
end

implement mp_snprintf_ifff{n}(b, cap, fmt, i, x, y, z) = let
    val () = text_unseal(b)
    val r = c_snprintf_iddd(b, g1int2uint_int_size(cap), fmt, i, x, y, z)
    val () = text_seal(b, cap)
in
    fmt_len(r)
end

implement mp_format_path{n}(b, cap, s1, s2) = let
    val () = text_unseal(b)
    val r = c_snprintf_ss(b, g1int2uint_int_size(cap), "%s%s", s1, s2)
    val () = text_seal(b, cap)
in
    fmt_len(r)
end

// Muhurlu satir okuyucu: bildirimi dosya sistemi yuzundedir (sys/fs_io.sats, FS_IO ister); muhur burada, Text
// SOYUTKEN yazilir. text_io.sats bu yuzden fs_io.sats'i ice almaz (saf bicimleyici yuzu).
implement fgets{n}(pf | b, cnt, f) = let
    val () = text_unseal(b)
    val r = c_fgets_raw(pf | b, cnt, f)
    val () = text_seal(b, cnt)
in
    ptr_isnot_null(r)
end
