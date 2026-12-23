// src/win_x11/xi2_axis.dats
// XI2 ham olayinda valuator ekseni okuma: algoritma saf ATS (maske sayimi, eksen indeksi, secim). Xlib bellegi
// (maske baytlari, deger dizileri) yalniz win_x11/xlib_copy.sats ile kopyalanarak, `!RAW_LIVE` altinda okunur; dizi
// indeksi tipte `i < n` ve n XIRawEvent'in kendi sayacidir (maske: mask_len bayt; degerler: maskede kurulu bit sayisi).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/bounded_int.hats"
staload "win_x11/event.sats"
staload "win_x11/raw_box.sats"
staload "win_x11/xi2_pure.sats"
staload "win_x11/xlib_copy.sats"

// 2^r (r <= 8; r < 8 bayt ici bit konumu), sonuc pozitiftir (bolen olarak guvenli). Tablo: aritmetik yok.
fn pow2{r:nat | r <= 8}(r: int(r)):<> [p:pos | p <= 256] int(p) =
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

// Maskenin j. bayti (0..255): j < len ve maske NULL degilse Xlib'den kopya; aksi 0 (eski C okuyucusuyla ayni).
fn mask_byte{n,j:nat | n <= XI2_MASK_LEN_MAX}(
    pf: !RAW_LIVE | raw: &XIRawEvent,
    len: int(n),
    j: int(j)
):<!wrt> @([b:nat | b <= 255] int(b), CopyRet) = let
    val m = raw.valuators.mask
in
    if (j < len) * ptr_isnot_null(m) then let
        var b: uchar
        val cr = xcopy_uchar_at(b, m, j, len)
        // unsigned char -> int her zaman [0, 255]'tir; prelude donusumu bunu tipte tasimaz, aralik bir kez ayristirilir
        // (ikinci kol olusmaz).
        val v = airlock_int(uchar2int0(b))
    in
        if (v >= 0) * (v <= 255) then
            @(v, cr)
        else
            @(0, cr)
    end else
        @(0, CopyOk())
end

// k. bit (bayt k/8, bit b = k mod 8); aralik disi bayt 0 okunur. k dogal sayidir (tipte).
// Bit b kurulu <=> byte mod 2^(b+1) >= 2^b (yalniz kalan ve karsilastirma; bolum isaretine kanit gerekmez).
fn bit_set{n,k:nat | n <= XI2_MASK_LEN_MAX}(
    pf: !RAW_LIVE | raw: &XIRawEvent,
    len: int(n),
    k: int(k)
):<!wrt> @(bool, CopyRet) = let
    val @(byte, cr) = mask_byte(pf | raw, len, k / 8)
    val b = k mod 8
in
    @((byte mod pow2(b + 1)) >= pow2(b), cr)
end

// acc + [k - rem, k) araligindaki kurulu bit sayisi (biriktiricili kuyruk ozyineleme). Sayac incelenen bit
// sayisini asmaz (c + r <= k <= XI2_MASK_BITS_MAX): `acc + 1` tasmasiz. Kopya sonucu birikir (cr).
fun count_set
    {n:nat | n <= XI2_MASK_LEN_MAX}
    {k:nat | k <= XI2_MASK_BITS_MAX}
    {r:nat | r <= k}
    {c:nat | c + r <= k}
    .<r>.
(
    pf: !RAW_LIVE | raw: &XIRawEvent,
    len: int(n),
    k: int(k),
    rem: int(r),
    acc: int(c),
    cr: CopyRet
):<!wrt> @([m:nat] int(m), CopyRet) =
    if rem <= 0 then
        @(acc, cr)
    else let
        val @(set, cr1) = bit_set(pf | raw, len, k - rem)
    in
        if set then
            count_set(pf | raw, len, k, rem - 1, acc + 1, copy_ret_both(cr, cr1))
        else
            count_set(pf | raw, len, k, rem - 1, acc, copy_ret_both(cr, cr1))
    end

// [0, k) araligindaki kurulu bit sayisi.
fn count_below{n:nat | n <= XI2_MASK_LEN_MAX}{k:nat | k <= XI2_MASK_BITS_MAX}(
    pf: !RAW_LIVE | raw: &XIRawEvent,
    len: int(n),
    k: int(k)
):<!wrt> @([m:nat] int(m), CopyRet) = count_set(pf | raw, len, k, k, 0, CopyOk())

// Deger dizisinin idx. elemani: dizi NULL degilse ve idx < nval (nval = maskedeki kurulu bit sayisi: XI2'nin dizi
// uzunlugu) ise Xlib'den kopya; aksi 0.0 (eski C okuyucusuyla ayni).
fn value_at{i,m:nat}(
    pf: !RAW_LIVE | vals: Ptr0,
    idx: int(i),
    nval: int(m)
):<!wrt> @(double, CopyRet) =
    if (idx < nval) * ptr_isnot_null(vals) then let
        var d: double
        val cr = xcopy_double_at(d, vals, idx, nval)
    in
        @(d, cr)
    end else
        @(0.0, CopyOk())

// Kullanilabilir deger yoksa v, sonra ham deger, yoksa 0.0 (v <= 0 yolu).
fn fallback_value(has_v: bool, has_r: bool, in_range: bool, v: double, r: double):<> double =
    if has_v * in_range then
        v
    else if has_r * in_range then
        r
    else
        0.0

fn axis_value{i,m:nat}(
    pf: !RAW_LIVE | raw: &XIRawEvent,
    idx: int(i),
    nval: int(m)
):<!wrt> @(double, CopyRet) = let
    val @(v, cr1) = value_at(pf | raw.valuators.values, idx, nval)
    val @(r, cr2) = value_at(pf | raw.raw_values, idx, nval)
    val cr = copy_ret_both(cr1, cr2)
    val in_range = idx < nval
in
    if v > 0.0 then
        @(v, cr)
    else if r > 0.0 then
        @(r, cr)
    else
        @(
            fallback_value(
                ptr_isnot_null(raw.valuators.values),
                ptr_isnot_null(raw.raw_values),
                in_range,
                v,
                r
            ),
            cr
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
    pf: !RAW_LIVE | raw: &XIRawEvent,
    axis: int(a),
    len: int(n)
):<!wrt> @(AxisSample, double, CopyRet) = let
    val @(present, cr0) = bit_set(pf | raw, len, axis)
in
    if present then let
        val @(idx, cr1) = count_below(pf | raw, len, axis)
        val @(nval, cr2) = count_below(pf | raw, len, 8 * len)
        val @(v, cr3) = axis_value(pf | raw, idx, nval)
    in
        @(AxisPresent(), v, copy_ret_both(copy_ret_both(cr0, cr1), copy_ret_both(cr2, cr3)))
    end else
        @(AxisAbsent(), 0.0, cr0)
end

// Eksen numarasi [0, XI2_CARD16_MAX]: "eksen yok" (~1) cagiranda (xi2.dats) tipten elenir. Maske NULL ise uzunluk 0
// sayilir (eski C okuyucusuyla ayni). CopyRet: bu ornekte yapilan Xlib kopyalarinin birlesik sonucu.
extern fun xi2_axis_sample{a:nat | a <= XI2_CARD16_MAX}(
    pf: !RAW_LIVE | raw: &XIRawEvent,
    axis: int(a)
):<!wrt> @(AxisSample, double, CopyRet) = "ext#xi2_axis_sample"

implement xi2_axis_sample(pf | raw, axis) = let
    // NULL maske 0 bayttir (eski C okuyucusuyla ayni): eksen yok sayilir (AxisAbsent), ret degildir.
    val mask_len = (
        if ptr_isnot_null(raw.valuators.mask) then
            raw.valuators.mask_len
        else
            0
    ): int
    val @(ok, len) = xi2_mask_len_try(mask_len)
in
    if ok then
        axis_read_in(pf | raw, axis, len)
    else
        @(AxisMaskRejected(), 0.0, CopyOk())
end
