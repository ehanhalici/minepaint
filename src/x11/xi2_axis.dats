// src/x11/xi2_axis.dats
// XI2 ham olayinda valuator ekseni okuma: algoritma saf ATS (maske sayimi, eksen indeksi, secim);
// C tarafinda yalniz hava kilidiyle sinirli salt okur alan erisimcileri vardir (xi2_raw.cats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/bounded_int.hats"
staload "x11/raw_box.sats"
staload "x11/xi2_pure.sats"

extern fun c_xi2_raw_mask_len(pf: !RAW_LIVE | data: MpRaw): int = "mac#xi2_raw_mask_len"
// Maske bayti C'de `unsigned char` okumasidir (ya da aralik disi indekste 0): deger C tipinden [0, 255].
extern fun c_xi2_raw_mask_byte(
    pf: !RAW_LIVE | data: MpRaw,
    i: int
): [b:nat | b <= 255] int(b) = "mac#xi2_raw_mask_byte"
extern fun c_xi2_raw_has_values(pf: !RAW_LIVE | data: MpRaw): int = "mac#xi2_raw_has_values"
extern fun c_xi2_raw_has_raw_values(pf: !RAW_LIVE | data: MpRaw): int = "mac#xi2_raw_has_raw_values"
extern fun c_xi2_raw_value_at(
    pf: !RAW_LIVE | data: MpRaw,
    idx: int,
    nval: int
): double = "mac#xi2_raw_value_at"
extern fun c_xi2_raw_rawvalue_at(
    pf: !RAW_LIVE | data: MpRaw,
    idx: int,
    nval: int
): double = "mac#xi2_raw_rawvalue_at"

// 2^r (r <= 8; r < 8 bayt ici bit konumu), sonuc pozitiftir (bolen olarak guvenli). Tablo: aritmetik yok.
fn pow2{r:nat | r <= 8}(r: int(r)): [p:pos | p <= 256] int(p) =
    if r = 0 then
        1
    else if r = 1 then
        2
    else if r = 2 then
        4
    else if r = 3 then
        8
    else if r = 4 then
        16
    else if r = 5 then
        32
    else if r = 6 then
        64
    else if r = 7 then
        128
    else
        256

// k. bit (bayt k/8, bit b = k mod 8); aralik disi bayt C okuyucusunda 0 okunur. k dogal sayidir (tipte).
// Bit b kurulu <=> byte mod 2^(b+1) >= 2^b (yalniz kalan ve karsilastirma; bolum isaretine kanit gerekmez).
fn bit_set{k:nat}(pf: !RAW_LIVE | data: MpRaw, k: int(k)): bool = let
    val byte = c_xi2_raw_mask_byte(pf | data, k / 8)
    val b = k mod 8
in
    (byte mod pow2(b + 1)) >= pow2(b)
end

// acc + [k - rem, k) araligindaki kurulu bit sayisi (biriktiricili kuyruk ozyineleme). Sayac incelenen bit
// sayisini asmaz (c + r <= k <= XI2_MASK_BITS_MAX): `acc + 1` tasmasiz.
fun count_set{k:nat | k <= XI2_MASK_BITS_MAX}{r:nat | r <= k}{c:nat | c + r <= k} .<r>. (
    pf: !RAW_LIVE | data: MpRaw,
    k: int(k),
    rem: int(r),
    acc: int(c)
): [m:nat] int(m) =
    if rem <= 0 then
        acc
    else if bit_set(pf | data, k - rem) then
        count_set(pf | data, k, rem - 1, acc + 1)
    else
        count_set(pf | data, k, rem - 1, acc)

// [0, k) araligindaki kurulu bit sayisi.
fn count_below{k:nat | k <= XI2_MASK_BITS_MAX}(
    pf: !RAW_LIVE | data: MpRaw,
    k: int(k)
): [m:nat] int(m) = count_set(pf | data, k, k, 0)

// Kullanilabilir deger yoksa v, sonra ham deger, yoksa 0.0 (v <= 0 yolu).
fn fallback_value(has_v: bool, has_r: bool, in_range: bool, v: double, r: double): double =
    if has_v * in_range then
        v
    else if has_r * in_range then
        r
    else
        0.0

fn axis_value(pf: !RAW_LIVE | data: MpRaw, idx: int, nval: int): double = let
    val v = c_xi2_raw_value_at(pf | data, idx, nval)
    val r = c_xi2_raw_rawvalue_at(pf | data, idx, nval)
    val in_range = (idx >= 0) * (idx < nval)
in
    if v > 0.0 then
        v
    else if r > 0.0 then
        r
    else
        fallback_value(
            c_xi2_raw_has_values(pf | data) > 0,
            c_xi2_raw_has_raw_values(pf | data) > 0,
            in_range,
            v,
            r
        )
end

// Olaydaki eksen ornegi: AxisPresent = eksen maskede, deger okundu; AxisAbsent = eksen bu olayda yok;
// AxisMaskRejected = maske bayt uzunlugu (dis veri) [0, XI2_MASK_LEN_MAX] disinda: bozuk olay reddedildi (tipli, gorunur sonuc; olay basina
// sicak yol oldugu ve LOG_IO burada olmadigi icin loglanmaz). Cagiran (xi2.dats xi2_axis_pressure) Absent ve
// MaskRejected'ta son bilinen basinci kullanir. Deger yalniz AxisPresent iken anlamlidir.
datatype AxisSample =
    | AxisPresent
    | AxisAbsent
    | AxisMaskRejected

// Maske uzunlugu bir kez aralik tipine ayristirildiktan sonra: eksenin maske indeksi ve maskedeki toplam bit sayisi
// (8 * len <= XI2_MASK_BITS_MAX) bu uzunluktan hesaplanir.
fn axis_read_in{a:nat | a <= XI2_CARD16_MAX}{n:nat | n <= XI2_MASK_LEN_MAX}(
    pf: !RAW_LIVE | data: MpRaw,
    axis: int(a),
    len: int(n)
): @(AxisSample, double) =
    if bit_set(pf | data, axis) then
        @(
            AxisPresent(),
            axis_value(pf | data, count_below(pf | data, axis), count_below(pf | data, 8 * len))
        )
    else
        @(AxisAbsent(), 0.0)

// Eksen numarasi [0, XI2_CARD16_MAX]: "eksen yok" (~1) cagiranda (xi2.dats) tipten elenir.
extern fun xi2_axis_sample{a:nat | a <= XI2_CARD16_MAX}(
    pf: !RAW_LIVE | data: MpRaw,
    axis: int(a)
): @(AxisSample, double) = "ext#xi2_axis_sample"

implement xi2_axis_sample(pf | data, axis) = let
    val @(ok, len) = xi2_mask_len_try(c_xi2_raw_mask_len(pf | data))
in
    if ok then
        axis_read_in(pf | data, axis, len)
    else
        @(AxisMaskRejected(), 0.0)
end
