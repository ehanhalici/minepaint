// src/gfx_dx/tiles.dats
// Tile dokularinin yigini (tiles.sats): ilk k yer dolu, kalani bos.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "canvas/layer_box.sats"
staload "gfx_dx/d3d.sats"
staload "gfx_dx/tiles.sats"

implement tileset_new{d}() = let
    val (pf, pfm | p) = array_ptr_alloc<TileGpu(d)>(i2sz(TILE_ARR))
in
    TILE_SET(array_v_nil(), pf, pfm | p, 0)
end

implement tileset_count(s) = let
    val+ @TILE_SET(_, _, _ | _, k) = s
    val n = k
    prval () = fold@(s)
in
    n
end

implement tileset_push{d}{k}(s, t) = let
    val+ @TILE_SET(full, rest, pfm | p, k) = s
    prval @(at, rest1) = array_v_uncons(rest)
    val () = ptr_set<TileGpu(d)>(at | ptr_add<TileGpu(d)>(p, k), t)
    val () = k := k + 1
    prval () = rest := rest1
    prval () = full := array_v_extend(full, at)
    prval () = fold@(s)
in
    ()
end

implement tileset_pop{d}{k}(s) = let
    val+ @TILE_SET(full, rest, pfm | p, k) = s
    val () = k := k - 1
    prval @(full1, at) = array_v_unextend(full)
    val top = ptr_get<TileGpu(d)>(at | ptr_add<TileGpu(d)>(p, k))
    prval () = rest := array_v_cons(at, rest)
    prval () = full := full1
    prval () = fold@(s)
in
    top
end

// Sifir oge ilerisi dizinin basidir (k carpani cozucuye dogrusal degildir: MUL ile acilir).
prfn rest_first{l:addr}{k:int | k == 0}{d:addr}{n:int}(pf: array_v(TileGpu(d)?, l + k * sizeof(TileGpu(d)), n)): array_v(TileGpu(d)?, l, n) = let
    prval MULbas() = mul_make{k,sizeof(TileGpu(d))}()
in
    pf
end

implement tileset_free{d}(s) = let
    val+ ~TILE_SET{d,l}(full, rest, pfm | p, _) = s
    prval () = array_v_unnil(full)
    prval rest = rest_first{l}{0}{d}(rest)
in
    array_ptr_free(rest, pfm | p)
end

implement tileset_at{d,l}{k}{i}(full | p, i) = let
    prval @(at, back) = array_v_takeout{TileGpu(d)}{l}{k}{i}(full)
in
    (at, back | ptr_add<TileGpu(d)>(p, i))
end

implement tile_seek(m, t, k) = let
    val j = arrayptr_get_at(m, t)
in
    if (1 <= j) * (j <= k) then j - 1 else ~1
end

implement tile_here(i) = i >= 0

implement tile_made(m) = m > 0

implement tiles_room(s) = tileset_count(s) < TILE_ARR
