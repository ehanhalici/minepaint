// src/surf_gl_wl/gpu_line_pure.dats
// SAF: ekran karti yuzeyinin sayilari (yuz: surf_gl_wl/gpu_line_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/bounded_uint.hats"
#include "sys/narrow.hats"
staload "sys/screen_px.sats"
staload "win_wl/wire_pure.sats"
staload "win_wl/proto_pure.sats"
staload "win_wl/gpu_pure.sats"
staload "win_wl/wl_pure.sats"
staload "surf_gl_wl/gpu_line_pure.sats"

// major: bit 8..19 ve 44..63; minor: bit 0..7 ve 20..43.
implement dev_major(hi, lo) = bounded_uadd((lo / 256u) mod 4096u, bounded_umul(hi / 4096u, 4096u))

implement dev_minor(hi, lo) =
    bounded_uadd(bounded_uadd(lo mod 256u, bounded_umul(lo / 1048576u, 256u)), bounded_umul(hi mod 4096u, 1048576u))

implement word_double(w) = card32_to_double(g1uint2uint_uint_ulint(w))

// Bit bit kopya: hicbir adim tasamaz (tipte: toplanan bit, toplamin altinda kalan yerden kucuk). Olcu: i.
fun bits_up{i:nat | i <= 32} .<i>. (w: ulint, q: Mod, p: Mod, acc: ulint, i: int(i)):<> ulint =
    if i > 0 then let
        val bit = (if g0uint_land_ulint(w, q) > 0UL then p else 0UL): ulint
    in
        bits_up(w, g1uint_div_ulint(q, 2UL), g1uint_div_ulint(p, 2UL), g0uint_lor_ulint(acc, bit), i - 1)
    end else
        acc

fun bits_down{i,q,a:nat | i <= 32; a <= UINT_MAX; a + 2 * q <= UINT_MAX + 1} .<i>. (m: Mod, p: Mod, q: uint(q), acc: uint(a), i: int(i)):<> Word =
    if i > 0 then let
        val sum = (if g0uint_land_ulint(m, p) > 0UL then bounded_uadd(acc, q) else acc): [b:nat | b <= UINT_MAX; b <= a + q] uint(b)
    in
        bits_down(m, g1uint_div_ulint(p, 2UL), g1uint_div_uint(q, 2u), sum, i - 1)
    end else
        acc

implement mod_join(hi, lo) = bits_up(g1uint2uint_uint_ulint(hi), 2147483648UL, 9223372036854775808UL, g1uint2uint_uint_ulint(lo), 32)
implement mod_high(m) = bits_down(m, 9223372036854775808UL, 2147483648u, 0u, 32)
implement mod_low(m) = bits_down(m, 2147483648UL, 2147483648u, 0u, 32)
implement mod_said(count, m) =
    if count > 0 then @{hi = mod_high(m), lo = mod_low(m)}
    else @{hi = DRM_FORMAT_MOD_INVALID_HI, lo = DRM_FORMAT_MOD_INVALID_LO}

implement mod_vague(e) = e.use * mod_implicit(e.hi, e.lo)
implement mod_fits(e, planes) = e.use * (planes = 1) * not(mod_implicit(e.hi, e.lo))

implement size_eq(a, b) = (a.w = b.w) * (a.h = b.h)
implement size_word(n) = g1int2uint_int_uint(n)
implement dmg_all(s) = @{x0 = 0, y0 = 0, x1 = s.w, y1 = s.h}
implement dmg_none() = @{x0 = 0, y0 = 0, x1 = 0, y1 = 0}

(* clamp: surucu dizinin boyundan cok yazmaz; soylerse fazlasi okunmaz, eksi sayi bicim yok demektir *)
implement count_in(k, n) = if k < 0 then 0 else if k <= n then k else n

implement layout_of(count, rest) = if count > 0 then LayoutListed() else rest
implement egl_ok(r) = r > 0u
implement gbm_yes(r) = r != 0

implement fit_news(was, now) =
    case+ now of
    | FitSame() => false
    | FitNew() => false
    | FitShort() => (
        case+ was of
        | FitSame() => true
        | FitNew() => true
        | FitShort() => false
    )

implement frame_news(was, now) =
    case+ now of
    | FrameShown() => false
    | FrameHeld() => false
    | FrameLost() => (
        case+ was of
        | FrameShown() => true
        | FrameHeld() => true
        | FrameLost() => false
    )

implement frame_after(was, now) =
    case+ now of
    | FrameShown() => FrameShown()
    | FrameHeld() => was
    | FrameLost() => FrameLost()

implement is_visual(got, v, want) = (got > 0u) * (v = want)

implement one_plane(planes) = planes = 1

implement gpu_line(f) =
    case+ f of
    | GpuNoDmabuf() =>
        "{\"level\":\"error\",\"event\":\"wl_gpu\",\"status\":\"failed\",\"reason\":\"no_dmabuf_feedback\",\"fallback\":\"app_create_aborted\"}"
    | GpuNoFeedback() =>
        "{\"level\":\"error\",\"event\":\"wl_gpu\",\"status\":\"failed\",\"reason\":\"feedback_incomplete\",\"fallback\":\"app_create_aborted\"}"
    | GpuNoDevice() =>
        "{\"level\":\"error\",\"event\":\"wl_gpu\",\"status\":\"failed\",\"reason\":\"device_not_opened\",\"fallback\":\"app_create_aborted\"}"
    | GpuNoEgl() =>
        "{\"level\":\"error\",\"event\":\"wl_gpu\",\"status\":\"failed\",\"reason\":\"egl_display_failed\",\"fallback\":\"app_create_aborted\"}"
    | GpuNoConfig() =>
        "{\"level\":\"error\",\"event\":\"wl_gpu\",\"status\":\"failed\",\"reason\":\"gl_context_failed\",\"fallback\":\"app_create_aborted\"}"
    | GpuNoSurface() =>
        "{\"level\":\"error\",\"event\":\"wl_gpu\",\"status\":\"failed\",\"reason\":\"window_surface_failed\",\"fallback\":\"app_create_aborted\"}"
    | GpuResize() =>
        "{\"level\":\"warn\",\"event\":\"wl_buffer\",\"status\":\"failed\",\"reason\":\"gpu_surface\",\"fallback\":\"keep_old_frame\"}"
    | GpuFrame() =>
        "{\"level\":\"warn\",\"event\":\"wl_buffer\",\"status\":\"failed\",\"reason\":\"gpu_frame_export\",\"fallback\":\"keep_old_frame\"}"
