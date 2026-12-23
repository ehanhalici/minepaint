// src/surf_cpu_wl/slots_pure.dats
// SAF: ekran tamponu yerleri (yuz: surf_cpu_wl/slots_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "win/image_box.sats"
staload "gfx_cpu/frame_pure.sats"
staload "win_wl/wl_pure.sats"
staload "surf_cpu_wl/slots_pure.sats"

implement slot_use(here, same, busy) =
    if here then (
        if same then (if busy then UseHeld() else UseReady()) else (if busy then UseOldHeld() else UseOld())
    ) else
        UseEmpty()

fn is_ready(s: SlotUse):<> bool =
    case+ s of
    | UseReady() => true
    | UseEmpty() => false
    | UseHeld() => false
    | UseOld() => false
    | UseOldHeld() => false

fn is_empty(s: SlotUse):<> bool =
    case+ s of
    | UseEmpty() => true
    | UseReady() => false
    | UseHeld() => false
    | UseOld() => false
    | UseOldHeld() => false

fn is_held(s: SlotUse):<> bool =
    case+ s of
    | UseHeld() => true
    | UseReady() => false
    | UseEmpty() => false
    | UseOld() => false
    | UseOldHeld() => false

fun first_ready{k:nat | k <= BUF_N} .<BUF_N-k>. (u: &Uses, k: int(k)):<> natLte(BUF_N) =
    if k < BUF_N then (if is_ready(u.[k]) then k else first_ready(u, k + 1)) else BUF_N

fun first_empty{k:nat | k <= BUF_N} .<BUF_N-k>. (u: &Uses, k: int(k)):<> natLte(BUF_N) =
    if k < BUF_N then (if is_empty(u.[k]) then k else first_empty(u, k + 1)) else BUF_N

fun held_from{k,c:nat | c <= k; k <= BUF_N} .<BUF_N-k>. (u: &Uses, k: int(k), c: int(c)):<> natLte(BUF_N) =
    if k < BUF_N then (if is_held(u.[k]) then held_from(u, k + 1, c + 1) else held_from(u, k + 1, c)) else c

implement slot_ready(u) = first_ready(u, 0)

implement slot_to_make(u) =
    if first_ready(u, 0) < BUF_N then BUF_N
    else if held_from(u, 0, 0) < 2 then first_empty(u, 0)
    else BUF_N

implement slot_real(k) = k < BUF_N

implement send_due(owed, a, b, pend) =
    pend || not(clip_is_none(owed)) || not(clip_is_none(a)) || not(clip_is_none(b))

implement slot_missing(c, a, b, copied) = if copied then clip_none() else clip_join(c, clip_join(a, b))

fn dmg_of(c: Clip):<> Dmg = @{x0 = c.x0, y0 = c.y0, x1 = c.x1, y1 = c.y1}

implement frame_dmg(owed, a, b, d) = @{p = dmg_of(clip_in(clip_join(owed, a), d)), q = dmg_of(clip_in(b, d))}

implement owed_next(owed, a, b, sent) = if sent then clip_none() else clip_join(owed, clip_join(a, b))

implement clip_full(d) = let
    val @(_ | w, h) = d
in
    @{x0 = 0, x1 = w, y0 = 0, y1 = h}
end
