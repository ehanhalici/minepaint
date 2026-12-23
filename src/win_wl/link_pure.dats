// src/win_wl/link_pure.dats
// SAF: baglanti kabugunun kararlari (yuz: win_wl/link_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
#include "sys/airlock.hats"
staload "sys/screen_px.sats"
staload "sys/time_units.sats"
staload "win/win_event_pure.sats"
staload "win_wl/wire_pure.sats"
staload "win_wl/req_pure.sats"
staload "win_wl/keymap_pure.sats"
staload "win_wl/wl_pure.sats"
staload "win_wl/link_pure.sats"

implement keymap_len(w) = if w <= 1048576u then uint2int_exact(w) else 0

implement table_len(w) = if w <= 65536u then uint2int_exact(w) else IN_CAP

implement name_tag(pid0, k) = let
    val pid = airlock_int(pid0)
in
    if (pid >= 0) * (pid <= 4194304) then pid + k * 8388608 else k
end

implement extent_of(n) = let
    val @(ok, e) = screen_extent_try(n)
in
    if ok then e else SCREEN_PX_MAX
end

implement ev_input(e, now) = let
    var i: WinInput = e.inp
    val () = i.now := now
in
    i
end

implement budget_left(b) = b.idle + b.busy > 0

implement budget_spend(b, moved) =
    if moved then (
        if b.busy > 0 then @{idle = b.idle, busy = b.busy - 1} else @{idle = 0, busy = 0}
    ) else (
        if b.idle > 0 then @{idle = b.idle - 1, busy = b.busy} else @{idle = 0, busy = 0}
    )

fn met(b: bool):<> GoalFate = if b then GoalMet() else GoalWaiting()

implement goal_fate(r, g) =
    if r.lost then
        GoalLost()
    else (
        case+ g of
        | GoalSynced() => met(wl_synced(r))
        | GoalConfigured() => met(wl_configured(r))
        | GoalGpu() => met(r.gpu.done)
    )

implement lost_line(l) =
    case+ l of
    | LostClosed() =>
        "{\"level\":\"error\",\"event\":\"wl_protocol\",\"status\":\"failed\",\"reason\":\"connection_closed\",\"fallback\":\"save_and_quit\"}"
    | LostIo() =>
        "{\"level\":\"error\",\"event\":\"wl_protocol\",\"status\":\"failed\",\"reason\":\"send_failed\",\"fallback\":\"save_and_quit\"}"
    | LostMalformed() =>
        "{\"level\":\"error\",\"event\":\"wl_protocol\",\"status\":\"failed\",\"reason\":\"malformed_message\",\"fallback\":\"save_and_quit\"}"
    | LostProtocol() =>
        "{\"level\":\"error\",\"event\":\"wl_protocol\",\"status\":\"failed\",\"reason\":\"compositor_error\",\"fallback\":\"save_and_quit\"}"
    | LostFds() =>
        "{\"level\":\"error\",\"event\":\"wl_protocol\",\"status\":\"failed\",\"reason\":\"missing_descriptor\",\"fallback\":\"save_and_quit\"}"
    | LostImport() =>
        "{\"level\":\"error\",\"event\":\"wl_gpu\",\"status\":\"failed\",\"reason\":\"buffer_import_failed\",\"fallback\":\"save_and_quit\"}"

// y c + x < 72 c <= 5184: (71 - y) c >= 0 oldugundan y c <= 71 c.
implement cursor_at{c,x,y}(c, x, y) = let
    prval lo = mul_make{y,c}()
    prval up = mul_make{71-y,c}()
    prval () = mul_gte_gte_gte{71-y,c}()
    prval all = mul_distribute2(lo, up)
    prval () = mul_elim(all)
    prval () = mul_nat_nat_nat(lo)
    prval () = mul_nat_nat_nat(up)
    prval () = mul_elim(lo)
in
    4 * (bounded_mul(y, c) + x)
end

fun cursor_row{c:nat | 24 <= c; c <= 72}{y:nat | y < c}{x:nat | x <= c} .<c-x>. (
    b: !Bytes(CURSOR_BYTES), c: int(c), y: int(y), x: int(x)
):<!wrt> void =
    if x < c then let
        val () = wire_put(b, cursor_at(c, x, y), cursor_word(c, x, y))
    in
        cursor_row(b, c, y, x + 1)
    end else
        ()

fun cursor_rows{c:nat | 24 <= c; c <= 72}{y:nat | y <= c} .<c-y>. (b: !Bytes(CURSOR_BYTES), c: int(c), y: int(y)):<!wrt> void =
    if y < c then let
        val () = cursor_row(b, c, y, 0)
    in
        cursor_rows(b, c, y + 1)
    end else
        ()

implement cursor_draw(b, c) = cursor_rows(b, c, 0)
