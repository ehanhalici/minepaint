// src/x11/xi2_axis.dats
// XI2 ham olayinda valuator ekseni okuma: algoritma saf ATS (maske sayimi, eksen indeksi, secim);
// C tarafinda yalniz hava kilidiyle sinirli salt okur alan erisimcileri vardir (xi2_raw.cats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "x11/raw_box.sats"

extern fun c_xi2_raw_mask_len(pf: !RAW_LIVE | data: MpRaw): int = "mac#xi2_raw_mask_len"
extern fun c_xi2_raw_mask_byte(pf: !RAW_LIVE | data: MpRaw, i: int): int = "mac#xi2_raw_mask_byte"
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

// 2^r * acc; r bayt ici bit konumudur (r < 8), sonuc pozitiftir (bolen olarak guvenli).
fun pow2_acc{r:nat | r < 8}{a:pos} .<r>. (r: int(r), acc: int(a)): [p:pos] int(p) =
    if r > 0 then pow2_acc(r - 1, 2 * acc) else acc

fn pow2{r:nat | r < 8}(r: int(r)): [p:pos] int(p) = pow2_acc(r, 1)

// k. bit (bayt k/8, bit k mod 8); aralik disi bayt C okuyucusunda 0 okunur. k dogal sayidir (tipte).
fn bit_set{k:nat}(pf: !RAW_LIVE | data: MpRaw, k: int(k)): bool = let
    val byte = c_xi2_raw_mask_byte(pf | data, k / 8)
    val (_ | b) = g1int_nmod2(k, 8)
in
    (byte / pow2(b)) mod 2 = 1
end

// acc + [k - rem, k) araligindaki kurulu bit sayisi (biriktiricili kuyruk ozyineleme).
fun count_set{k:nat}{r:nat | r <= k}{c:nat} .<r>. (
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
fn count_below{k:nat}(pf: !RAW_LIVE | data: MpRaw, k: int(k)): [m:nat] int(m) = count_set(pf | data, k, k, 0)

// Maske bit sayisi: bayt uzunlugu dis veridir ve dogal sayiya bir kez ayristirilir. Negatif uzunluk
// reddedilir ve bos maske sayilir (fallback=empty_mask); bu durumda C okuyucusu her bayti 0 okudugu icin
// bit_set hic dogru olmaz, yani xi2_axis_read bu yola ulasmaz. Olay basina yol oldugu icin loglanmaz.
fn mask_bits(pf: !RAW_LIVE | data: MpRaw): [n:nat] int(n) = let
    val @(ok, len) = nat_try(c_xi2_raw_mask_len(pf | data))
in
    if ok then 8 * len else 0
end

fn count_all(pf: !RAW_LIVE | data: MpRaw): [m:nat] int(m) = count_below(pf | data, mask_bits(pf | data))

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

// Eksen numarasi dogal sayidir: "eksen yok" (~1) cagiranda (xi2.dats) tipten elenir.
extern fun xi2_axis_has{a:nat}(pf: !RAW_LIVE | data: MpRaw, axis: int(a)): bool = "ext#xi2_axis_has"

implement xi2_axis_has(pf | data, axis) = bit_set(pf | data, axis)

extern fun xi2_axis_read{a:nat}(pf: !RAW_LIVE | data: MpRaw, axis: int(a)): double = "ext#xi2_axis_read"

implement xi2_axis_read(pf | data, axis) =
    if bit_set(pf | data, axis) then
        axis_value(pf | data, count_below(pf | data, axis), count_all(pf | data))
    else
        0.0
