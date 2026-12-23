// src/gfx_cpu/spare_pure.dats
// SAF: yedek tile yigini ve tile yerleri (spare_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "canvas/layer_box.sats"
staload "canvas/tile_pure.sats"
staload "gfx_cpu/px.sats"
staload "gfx_cpu/spare_pure.sats"

// --- Yedek yigini: ilk k yer dolu, kalani bos ---
implement spare_new() = let
    val (pf, pfm | p) = array_ptr_alloc<TilePx1024>(i2sz(SPARE_N))
in
    SPARE(array_v_nil(), pf, pfm | p, 0)
end

implement spare_count(s) = let
    val+ @SPARE(_, _, _ | _, k) = s
    val n = k
    prval () = fold@(s)
in
    n
end

implement spare_push(s, t) = let
    val+ @SPARE(full, rest, pfm | p, k) = s
    prval @(at, rest1) = array_v_uncons(rest)
    val () = ptr_set<TilePx1024>(at | ptr_add<TilePx1024>(p, k), t)
    prval () = full := array_v_extend(full, at)
    prval () = rest := rest1
    val () = k := k + 1
    prval () = fold@(s)
in
    ()
end

implement spare_pop(s) = let
    val+ @SPARE(full, rest, pfm | p, k) = s
    val () = k := k - 1
    prval @(full1, at) = array_v_unextend(full)
    val t = ptr_get<TilePx1024>(at | ptr_add<TilePx1024>(p, k))
    prval () = full := full1
    prval () = rest := array_v_cons(at, rest)
    prval () = fold@(s)
in
    t
end

// Sifir oge ilerisi dizinin basidir (k carpani cozucuye dogrusal degildir: MUL ile acilir).
prfn at_base{a:vt@ype}{l:addr}{k:int | k == 0}{n:int}(pf: array_v(a, l + k * sizeof(a), n)): array_v(a, l, n) = let
    prval MULbas() = mul_make{k,sizeof(a)}()
in
    pf
end

fun spare_drain{k:nat | k <= SPARE_N} .<k>. (s: Spare(k)):<!wrt> void = let
    var sv = s
    val k = spare_count(sv)
in
    if k > 0 then let
        val () = arrayptr_free(spare_pop(sv))
    in
        spare_drain(sv)
    end else let
        val+ ~SPARE{l}(full, rest, pfm | p, _) = sv
        prval () = array_v_unnil(full)
        prval rest = at_base{TilePx1024?}{l}{k}(rest)
    in
        array_ptr_free(rest, pfm | p)
    end
end

implement spare_free(s) = spare_drain(s)

// --- Tile yerleri ---
implement px_here(p) = ptr_isnot_null(ptrcast(p))

fun cells_clear{l:addr}{n:nat | n <= TILE_ARR}{i:nat | i <= n} .<n-i>. (
    done: array_v(TileCell?, l, i),
    rest: array_v(TileCell, l + i * sizeof(TileCell), n - i) | p: ptr(l + i * sizeof(TileCell)),
    i: int(i),
    n: int(n)
):<!wrt> (array_v(TileCell?, l, n) | void) =
    if i < n then let
        prval @(at, rest) = array_v_uncons(rest)
        val () = arrayptr_free(ptr_get<TileCell>(at | p))
    in
        cells_clear(array_v_extend(done, at), rest | ptr_succ<TileCell>(p), i + 1, n)
    end else let
        prval () = array_v_unnil(rest)
    in
        (done | ())
    end

implement cells_free(a, n) = let
    val p = ptrcast(a)
    prval pf = arrayptr_takeout(a)
    val (pf | ()) = cells_clear(array_v_nil(), pf | p, 0, n)
    prval () = arrayptr_addback(pf | a)
in
    arrayptr_free(a)
end

// Yer ile x yer degistirir (iki isaretci; piksel kopyasi yok). Dizinin gorunumu ispatla ayrilip geri konur; prelude'un
// arrayptr bicimi bildirilmis ama gerceklenmemistir.
fn cell_exch{n:int}(cs: !arrayptr(TileCell, n), i: natLt(n), x: &TileCell >> _):<!wrt> void = let
    val p = ptrcast(cs)
    prval pf = arrayptr_takeout(cs)
    val () = array_exch_at_gint<TileCell><intknd>(!p, i, x)
    prval () = arrayptr_addback(pf | cs)
in
    ()
end

implement cell_borrow{l}{n}{i}(cs, i) = let
    val p = ptrcast(cs)
    prval pf = arrayptr_takeout(cs)
    prval @(at, back) = array_v_takeout{TileCell}{l}{n}{i}(pf)
in
    (at, back | ptr_add<TileCell>(p, i))
end

implement cell_put(cs, i, x) = let
    var y: TileCell = x
    val () = cell_exch(cs, i, y)
in
    arrayptr_free(y)
end
