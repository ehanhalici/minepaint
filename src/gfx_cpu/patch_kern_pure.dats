// src/gfx_cpu/patch_kern_pure.dats
// SAF: 64 x 64 yama kopyasi ve takasi (patch_kern_pure.sats). Satir j, sutun i: tile indeksi (py + j) 1024 + px + i, yuva
// indeksi 4096 s + 64 j + i (s: parca icindeki yuva).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "canvas/layer_box.sats"
staload "canvas/history_pure.sats"
staload "gfx_cpu/px.sats"
staload "gfx_cpu/patch_kern_pure.sats"

fun save_row{a,b:nat | a + 64 <= TILE_N; b + 64 <= TILE_N}{i:nat | i <= 64} .<64-i>. (
    px: !TilePx1024,
    undo: !TilePx1024,
    a: int(a),
    b: int(b),
    i: int(i)
):<!wrt> void =
    if i < 64 then let
        val p = arrayptr_get_at(px, a + i)
        val () = arrayptr_set_at(undo, b + i, p)
    in
        save_row(px, undo, a, b, i + 1)
    end else
        ()

fun swap_row{a,b:nat | a + 64 <= TILE_N; b + 64 <= TILE_N}{i:nat | i <= 64} .<64-i>. (
    px: !TilePx1024,
    undo: !TilePx1024,
    a: int(a),
    b: int(b),
    i: int(i)
):<!wrt> void =
    if i < 64 then let
        val p = arrayptr_get_at(px, a + i)
        val q = arrayptr_get_at(undo, b + i)
        val () = arrayptr_set_at(px, a + i, q)
        val () = arrayptr_set_at(undo, b + i, p)
    in
        swap_row(px, undo, a, b, i + 1)
    end else
        ()

// Blok kosesi (px, py) = (64 bx, 64 by): blogun tile icinde kaldigi bx, by < 16'dan gelir.
fun save_rows{bx,by:nat | bx < BLOCKS_PER_SIDE; by < BLOCKS_PER_SIDE}{s:nat | s < CHUNK_PATCHES}{j:nat | j <= 64} .<64-j>. (
    px: !TilePx1024,
    undo: !TilePx1024,
    bx: int(bx),
    by: int(by),
    s: int(s),
    j: int(j)
):<!wrt> void =
    if j < 64 then let
        val () = save_row(px, undo, (by * 64 + j) * 1024 + bx * 64, s * PATCH_N + j * 64, 0)
    in
        save_rows(px, undo, bx, by, s, j + 1)
    end else
        ()

fun swap_rows{bx,by:nat | bx < BLOCKS_PER_SIDE; by < BLOCKS_PER_SIDE}{s:nat | s < CHUNK_PATCHES}{j:nat | j <= 64} .<64-j>. (
    px: !TilePx1024,
    undo: !TilePx1024,
    bx: int(bx),
    by: int(by),
    s: int(s),
    j: int(j)
):<!wrt> void =
    if j < 64 then let
        val () = swap_row(px, undo, (by * 64 + j) * 1024 + bx * 64, s * PATCH_N + j * 64, 0)
    in
        swap_rows(px, undo, bx, by, s, j + 1)
    end else
        ()

implement chunk_allowed(n) = n <= UNDO_LIMIT

implement patch_chunk(p) = p.slot / CHUNK_PATCHES

implement patch_save(px, undo, p) = save_rows(px, undo, p.bx, p.by, p.slot mod CHUNK_PATCHES, 0)

implement patch_swap(px, undo, p) = swap_rows(px, undo, p.bx, p.by, p.slot mod CHUNK_PATCHES, 0)
