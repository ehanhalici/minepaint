// src/win_x11/xi2_pure.dats
// XInput2 kalem yolunun saf kararlari (yuz: win_x11/xi2_pure.sats). Etki kaniti yoktur; davranis eski win_x11/xi2.dats
// gerceklemesiyle birebir aynidir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/narrow.hats"
#include "sys/airlock.hats"
staload "sys/nzfloat.sats"
staload "win_x11/xi2_pure.sats"

#define XI2_HIERARCHY_CHANGED 11
#define XI2_DEVICE_CHANGED 1
#define XI2_RAW_MOTION 17
#define XI2_RAW_BUTTON_PRESS 15
#define XI2_RAW_BUTTON_RELEASE 16

fn slot_keep_ignored(s: DevSlot):<> DevSlot =
    case+ s of
    | DevIgnored() => DevIgnored()
    | DevUnknown() => DevUnknown()
    | DevMouse() => DevUnknown()
    | DevStylus() => DevUnknown()
    | DevEraser() => DevUnknown()

implement rej_unchanged(same, n, prev_n, over, prev_over) =
    same && (n = prev_n) && (over = prev_over)

implement slot_after_clear(s, cause) =
    case+ cause of
    | ScanFresh() => DevUnknown()
    | ScanKeepIgnored() => slot_keep_ignored(s)

implement slot_with_pressure(s) =
    case+ s of
    | DevEraser() => DevEraser()
    | DevStylus() => DevStylus()
    | DevMouse() => DevStylus()
    | DevUnknown() => DevStylus()
    | DevIgnored() => DevStylus()

implement slot_route(s) =
    case+ s of
    | DevUnknown() => RouteRescan()
    | DevStylus() => RouteStylus()
    | DevEraser() => RouteEraser()
    | DevMouse() => RouteDrop()
    | DevIgnored() => RouteDrop()

implement rescan_verdict(s) =
    case+ s of
    | DevUnknown() => RescanStillUnknown()
    | DevIgnored() => RescanFound()
    | DevMouse() => RescanFound()
    | DevStylus() => RescanFound()
    | DevEraser() => RescanFound()

implement pressure_normalize(raw_val, min_v, max_v) = let
    val range = g0float_sub(max_v, min_v)
    // Bolen sinifi sahipte (sys/nzfloat dbl_range_div) kurulur: range <= 0 -> bolen 1.0 (eski `if range <= 0 then
    // 1.0`), range > 0 -> range, NaN (iki karsilastirma da yanlis) -> range; NaN bolen sifir degildir.
    val @(cls, q) = dbl_range_div(g0float_sub(raw_val, min_v), range)
    val norm: double = (
        case+ cls of
        | RangePos() => q
        // Bos ya da ters aralik: q = (raw - min) / 1.0 (eski davranis).
        | RangeNonPos() => q
        // NaN aralik: q NaN; asagidaki kirpmalar NaN'i degistirmez, sonuc NaN (eski davranisla ayni bitler).
        | RangeNaN() => q
    )
    (* clamp: normalize basinc [0, 1] olcegidir (surucu araligin disina cikabilir), ret anlami yoktur *)
    val cl1 = if g0float_lt(norm, 0.0) then 0.0 else norm
    (* clamp: ust sinir, ayni olcek politikasi *)
    val cl2 = if g0float_gt(cl1, 1.0) then 1.0 else cl1
in
    double2float_round(cl2)
end

implement xi2_ev_kind_of(evtype) =
    if evtype = XI2_HIERARCHY_CHANGED then
        Xi2EvHierarchy()
    else if evtype = XI2_DEVICE_CHANGED then
        Xi2EvDeviceChanged()
    else if evtype = XI2_RAW_BUTTON_PRESS then
        Xi2EvRawPress()
    else if (evtype = XI2_RAW_MOTION) || (evtype = XI2_RAW_BUTTON_RELEASE) then
        Xi2EvRawOther()
    else
        Xi2EvOther()

implement pressure_for_event(k, norm) =
    case+ k of
    (* clamp: basma aninda en az 0.05 basinc (dokunus sifir basincla kaybolmaz); ret anlami yoktur *)
    | Xi2EvRawPress() => if g0float_lt(norm, 0.05f) then 0.05f else norm
    | Xi2EvRawOther() => norm
    | Xi2EvHierarchy() => norm
    | Xi2EvDeviceChanged() => norm
    | Xi2EvOther() => norm

implement axis_max_of(min_v, max_v) =
    if g0float_lte(max_v, min_v) then
        g0float_add(min_v, 1.0)
    else
        max_v

// --- Sinir ayristiricilari ---
implement xi2_card16_try(i) = let
    val k = airlock_int(i)
in
    if k < 0 then
        @(Card16Negative(), 0)
    else if k <= XI2_CARD16_MAX then
        @(Card16Ok(), k)
    else
        @(Card16TooLarge(), 0)
end

implement xi2_mask_len_try(i) = let
    val k = airlock_int(i)
in
    if (k >= 0) * (k <= XI2_MASK_LEN_MAX) then
        @(true, k)
    else
        @(false, 0)
end
