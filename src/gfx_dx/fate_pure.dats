// src/gfx_dx/fate_pure.dats
// SAF: siniflar ve kararlar (fate_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/airlock.hats"
staload "gfx_dx/fate_pure.sats"

fn hr_is_lost(r: int):<> bool = (r = HR_REMOVED) + (r = HR_HUNG) + (r = HR_RESET) + (r = HR_DRIVER)

implement hr_kind(r) =
    if r = HR_OCCLUDED then HrOccluded()
    else if r >= 0 then HrOk()
    else if r = HR_NOMEM then HrNoMemory()
    else if hr_is_lost(r) then HrLost()
    else HrFailed()

implement hr_ok(r) = r >= 0

implement health_new() = @{lost = false, told = false, short = false}

implement health_after(h, r) =
    case+ hr_kind(r) of
    | HrOk() => h
    | HrOccluded() => h
    | HrNoMemory() => h
    | HrLost() => @{lost = true, told = h.told, short = h.short}
    | HrFailed() => h

implement health_lost(h) = h.lost

implement health_news(h) = h.lost * not(h.told)

implement health_told(h) = @{lost = h.lost, told = true, short = h.short}

implement health_short(h, short) = @{lost = h.lost, told = h.told, short = short}

implement fit_plan(ow, oh, w, h, seen, health) = let
    val a = airlock_int(w)
    val b = airlock_int(h)
in
    if health.lost + (a < 1) + (b < 1) + seen * (a = ow) * (b = oh) then
        @{act = FitKeep(), w = 1, h = 1}
    else if (1 <= a) * (a <= SIDE_MAX) * (1 <= b) * (b <= SIDE_MAX) then
        @{act = FitMake(), w = a, h = b}
    else
        @{act = FitTooBig(), w = 1, h = 1}
end

implement dx_line(f) =
    case+ f of
    | DxNoWindow() =>
        "{\"level\":\"error\",\"event\":\"dx_device\",\"status\":\"failed\",\"reason\":\"no_window\",\"fallback\":\"app_create_aborted\"}"
    | DxNoDevice() =>
        "{\"level\":\"error\",\"event\":\"dx_device\",\"status\":\"failed\",\"reason\":\"create_failed\",\"fallback\":\"app_create_aborted\"}"
    | DxNoFactory() =>
        "{\"level\":\"error\",\"event\":\"dx_device\",\"status\":\"failed\",\"reason\":\"no_dxgi_factory\",\"fallback\":\"app_create_aborted\"}"
    | DxNoChain() =>
        "{\"level\":\"error\",\"event\":\"dx_swap_chain\",\"status\":\"failed\",\"reason\":\"create_failed\",\"fallback\":\"app_create_aborted\"}"
    | DxNoShader() =>
        "{\"level\":\"error\",\"event\":\"dx_shader\",\"status\":\"failed\",\"reason\":\"compile_failed\",\"fallback\":\"app_create_aborted\"}"
    | DxNoObject() =>
        "{\"level\":\"error\",\"event\":\"dx_objects\",\"status\":\"failed\",\"reason\":\"create_failed\",\"fallback\":\"app_create_aborted\"}"
    | DxNoPool() =>
        "{\"level\":\"error\",\"event\":\"dx_undo_pool\",\"status\":\"failed\",\"reason\":\"out_of_video_memory\",\"fallback\":\"app_create_aborted\"}"
    | DxLost() =>
        "{\"level\":\"error\",\"event\":\"dx_device\",\"status\":\"failed\",\"reason\":\"device_lost\",\"fallback\":\"drawing_stopped\"}"
