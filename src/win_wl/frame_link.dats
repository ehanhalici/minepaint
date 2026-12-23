// src/win_wl/frame_link.dats
// Yuzeylerin baglantiyla isi (yuz: win_wl/frame_link.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "win/image_box.sats"
staload "win_wl/posix.sats"
staload "win_wl/sock.sats"
staload "win_wl/gpu_pure.sats"
staload "win_wl/wl_pure.sats"
staload "win_wl/frame_link.sats"
staload "win_state.sats"

implement link_busy(c, k) = let
    val+ @WL_LINK(_, _, r) = c
    val b = wl_slot_busy(r, k)
    prval () = fold@(c)
in
    b
end

implement link_live(c) = let
    val+ @WL_LINK(_, _, r) = c
    val b = not(r.lost)
    prval () = fold@(c)
in
    b
end

implement link_pending(c) = let
    val+ @WL_LINK(_, _, r) = c
    val b = r.cfg.pend
    prval () = fold@(c)
in
    b
end

implement link_size(c) = let
    val+ @WL_LINK(_, _, r) = c
    val s = r.cfg.np
    prval () = fold@(c)
in
    s
end

implement link_drop(c, k) = let
    val+ @WL_LINK(_, _, r) = c
    val () = wl_drop_buffer(r, k)
    prval () = fold@(c)
in
end

fn went(f: IoFate):<> bool =
    case+ f of
    | IoMoved() => true
    | IoNone() => false
    | IoLost() => false

implement link_shm(cio | c, k, g, d) = let
    val+ @WL_LINK(f, _, r) = c
    val asked = wl_shm_buffer(r, k, d)
    val sent = (if asked then sock_send_fd(cio | f, g, r) else IoLost()): IoFate
    prval () = fold@(c)
in
    went(sent)
end

implement link_dma(cio | c, k, g, b) = let
    val+ @WL_LINK(f, _, r) = c
    val asked = wl_dma_buffer(r, k, b)
    val sent = (if asked then sock_send_fd(cio | f, g, r) else IoLost()): IoFate
    prval () = fold@(c)
in
    went(sent)
end

implement link_commit(cio | c, k, img, a, b) = let
    val+ @WL_LINK(f, _, r) = c
    val ok = wl_commit(r, k, img, a, b)
    val sent = sock_send(cio | f, r, 0)
    prval () = fold@(c)
in
    case+ sent of
    | IoMoved() => ok
    | IoNone() => ok
    | IoLost() => false
end

implement link_gpu_ask(c) = let
    val+ @WL_LINK(_, _, r) = c
    val ok = wl_gpu_ask(r)
    prval () = fold@(c)
in
    ok
end

implement link_gpu(c) = let
    val+ @WL_LINK(_, _, r) = c
    val g = r.gpu
    prval () = fold@(c)
in
    g
end

implement link_mod(c, i) = let
    val+ @WL_LINK(_, _, r) = c
    val e = mod_at(r.mods, i)
    prval () = fold@(c)
in
    e
end
