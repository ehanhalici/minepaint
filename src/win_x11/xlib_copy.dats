// src/win_x11/xlib_copy.dats
// TEK guvenilen okuma baglamasi (sozlesme: win_x11/xlib_copy.sats). Bu dosya disinda c_memcpy / "mac#memcpy" gecemez
// (scripts/check_rules.py G31); asagidaki sarmalayicilar tek kullanicisidir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "win_x11/event.sats"
staload "sys/buf.sats"
staload "win_x11/xlib_copy.sats"

// GUVENILEN BAGLAMA: memcpy(dst, src, sizeof(a)). dst ATS'in sahip oldugu degiskendir (&a? >> a), uzunluk tipte
// sizeof(a)'ya esittir; src ham C isaretcisidir. Guven: src en az sizeof(a) okunabilir bayt ve bir `a` tasir (Xlib/XI2
// dizileri kendi sayac alanlarinin soyledigi kadar uzundur). Donus: dst (ISO C 7.24.2.1).
extern fun c_memcpy{a:t0p}(dst: &a? >> a, src: ptr, n: size_t(sizeof(a))):<!wrt> ptr = "mac#memcpy"

// GUVENILEN BAGLAMA: strncpy(dst, src, n) (ISO C 7.24.2.4): dst'ye en cok n bayt yazar (dizge n'den uzunsa NUL
// eklemez; muhur ATS'te, text_seal), src NUL'lu dizgedir. Donus: dst. Yalniz xcopy_cstr kullanir.
extern fun c_strncpy{l:addr}{n:pos}(
    dst: !TextRawAt(l, n),
    src: ptr,
    n: size_t(n)
):<!wrt> ptr = "mac#strncpy"

implement copy_ret_both(a, b) =
    case+ a of
    | CopyOk() => b
    | CopyOdd() => CopyOdd()

// src ham C adresidir (guvenilen sinir: sozlesme yukarida); yalniz bu dosyanin sarmalayicilari verir.
fn{a:t0p} copy_one(dst: &a? >> a, src: ptr):<!wrt> CopyRet = let
    val q = c_memcpy{a}(dst, src, sizeof<a>)
in
    if q = addr@(dst) then CopyOk() else CopyOdd()
end

// base[i]: adres prelude ptr_add<a> (i * sizeof(a) bayt; i dogal, tipte i < n).
fn{a:t0p} copy_at{l:agz}{n:int}{i:nat | i < n}(
    dst: &a? >> a,
    base: ptr(l),
    i: int(i),
    n: int(n)
):<!wrt> CopyRet = copy_one<a>(dst, ptr_add<a>(base, g1int2uint_int_size(i)))

implement xcopy_visual_info(dst, src) = copy_one<XVisualInfo>(dst, src)

implement xcopy_raw_event(dst, src) = copy_one<XIRawEvent>(dst, src)

implement xcopy_any_class(dst, src) = copy_one<XIAnyClassInfo>(dst, src)

implement xcopy_valuator_class(dst, src) = copy_one<XIValuatorClassInfo>(dst, src)

implement xcopy_device_at(dst, base, i, n) = copy_at<XIDeviceInfo>(dst, base, i, n)

implement xcopy_ptr_at(dst, base, i, n) = copy_at<Ptr0>(dst, base, i, n)

implement xcopy_uchar_at(dst, base, i, n) = copy_at<uchar>(dst, base, i, n)

implement xcopy_double_at(dst, base, i, n) = copy_at<double>(dst, base, i, n)

implement xcopy_cstr(dst, src, n) = let
    val () = text_unseal(dst)
    val q = c_strncpy(dst, src, g1int2uint_int_size(n))
    val r = (if q = text_raw_addr(dst) then CopyOk() else CopyOdd()): CopyRet
    val () = text_seal(dst, n)
in
    r
end
