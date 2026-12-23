// src/win_x11/xlib_copy.sats
// Xlib/XI2'nin dondurdugu bellegin TEK okuma yolu: her okuma, ATS'in sahip oldugu bir degiskene (win_x11/event.sats
// `$extype_struct` ya da duz C tipi) TEK guvenilen baglamayla (win_x11/xlib_copy.dats c_memcpy, `memcpy(dst, src,
// sizeof(a))`) yapilan kopyadir. Uzunluk hedef tipe statik baglidir (sizeof(a)); dizi elemaninin indeksi tipte `i < n`
// ve `n` C yapisinin KENDI sayac alanidir (XIQueryDevice'in *ndev'i, num_classes, mask_len ...). Gorunum (view)
// donduren baglama yoktur: kaynak ham `ptr`'dir.
// GUVENILEN (tipte degil): Xlib/XI2 diziyi kendi sayac alaninin soyledigi uzunlukta dondurur ve kaynak adresi okuma
// aninda canlidir (XI2 ham olay verisi icin cagiran !RAW_LIVE tutar). c_memcpy yalniz win_x11/xlib_copy.dats'ta gecebilir
// (scripts/check_rules.py G31).
// memcpy hedefi dondurur (ISO C 7.24.2.1): donus hedefin adresiyle karsilastirilir; baska deger CopyOdd'dur (tipli
// sonuc, cagiran tek satir loglar ya da ret raporuna yazar). Normal kosuda hic olusmaz.
staload "win_x11/event.sats"
staload "sys/buf.sats"

datatype CopyRet =
    | CopyOk
    | CopyOdd

fun copy_ret_both(a: CopyRet, b: CopyRet):<> CopyRet = "ext#mp_copy_ret_both"

fun xcopy_visual_info{l:agz}(
    dst: &XVisualInfo? >> XVisualInfo,
    src: ptr(l)
):<!wrt> CopyRet = "ext#mp_xcopy_visual_info"
fun xcopy_raw_event{l:agz}(
    dst: &XIRawEvent? >> XIRawEvent,
    src: ptr(l)
):<!wrt> CopyRet = "ext#mp_xcopy_raw_event"
fun xcopy_any_class{l:agz}(
    dst: &XIAnyClassInfo? >> XIAnyClassInfo,
    src: ptr(l)
):<!wrt> CopyRet = "ext#mp_xcopy_any_class"
fun xcopy_valuator_class{l:agz}(
    dst: &XIValuatorClassInfo? >> XIValuatorClassInfo,
    src: ptr(l)
):<!wrt> CopyRet = "ext#mp_xcopy_valuator_class"
// Dizi elemanlari: base[i], i < n (n C yapisinin sayac alani).
fun xcopy_device_at{l:agz}{n:int}{i:nat | i < n}(
    dst: &XIDeviceInfo? >> XIDeviceInfo,
    base: ptr(l),
    i: int(i),
    n: int(n)
):<!wrt> CopyRet = "ext#mp_xcopy_device_at"
fun xcopy_ptr_at{l:agz}{n:int}{i:nat | i < n}(
    dst: &Ptr0? >> Ptr0,
    base: ptr(l),
    i: int(i),
    n: int(n)
):<!wrt> CopyRet = "ext#mp_xcopy_ptr_at"
fun xcopy_uchar_at{l:agz}{n:int}{i:nat | i < n}(
    dst: &uchar? >> uchar,
    base: ptr(l),
    i: int(i),
    n: int(n)
):<!wrt> CopyRet = "ext#mp_xcopy_uchar_at"
// Xlib'in sahip oldugu NUL'lu dizge (ornek XResourceManagerString): strncpy ile en cok n bayt dst'ye kopyalanir, son
// bayt ATS'te muhurlenir (text_seal: dizge n - 1 bayttan uzunsa kesilir). Donus strncpy'nin hedefi degilse CopyOdd.
// Guven: src NUL'lu bir dizgedir ve okuma aninda canlidir (Display'e ait bellek).
fun xcopy_cstr{ld:addr}{l:agz}{n:pos}(dst: !TextAt(ld, n), src: ptr(l), n: int(n)):<!wrt> CopyRet = "ext#mp_xcopy_cstr"
fun xcopy_double_at{l:agz}{n:int}{i:nat | i < n}(
    dst: &double? >> double,
    base: ptr(l),
    i: int(i),
    n: int(n)
):<!wrt> CopyRet = "ext#mp_xcopy_double_at"
