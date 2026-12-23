// src/canvas/mark_pure.dats
// SAF: acik vurusun blok isaretleri (mark_pure.sats). Ilk k sayfa yeri dolu, kalani bostur.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/bounded_uint.hats"
staload "canvas/layer_box.sats"
staload "canvas/mark_pure.sats"

implement page_here(p) = ptr_isnot_null(ptrcast(p))

implement row_has(w, bx) = (w land bounded_ubit(bx)) != 0u
implement row_add(w, bx) = w lor bounded_ubit(bx)

fn page_new():<!wrt> MarkPage = let
    val n = i2sz(MARK_N)
    val (pf, pfm | p) = array_ptr_alloc<uint>(n)
    val () = array_initize_elt<uint>(!p, n, 0u)
in
    arrayptr_encode(pf, pfm | p)
end

implement mark_new() = let
    val (pf, pfm | p) = array_ptr_alloc<MarkPage>(i2sz(UNDO_CHUNKS))
    var m = MARKS(array_v_nil(), pf, pfm | p, 0)
    val () = mark_push(m, page_new())
in
    m
end

implement mark_push(m, x) = let
    val+ @MARKS(full, rest, pfm | p, k) = m
    prval @(at, rest1) = array_v_uncons(rest)
    val () = ptr_set<MarkPage>(at | ptr_add<MarkPage>(p, k), x)
    prval () = full := array_v_extend(full, at)
    prval () = rest := rest1
    val () = k := k + 1
    prval () = fold@(m)
in
    ()
end

fun pages_clear{l:addr}{k:nat | k <= UNDO_CHUNKS}{i:nat | i <= k} .<k-i>. (
    done: array_v(MarkPage?, l, i),
    rest: array_v(MarkPage, l + i * sizeof(MarkPage), k - i) | p: ptr(l + i * sizeof(MarkPage)),
    i: int(i),
    k: int(k)
):<!wrt> (array_v(MarkPage?, l, k) | void) =
    if i < k then let
        prval @(at, rest) = array_v_uncons(rest)
        val () = arrayptr_free(ptr_get<MarkPage>(at | p))
    in
        pages_clear(array_v_extend(done, at), rest | ptr_succ<MarkPage>(p), i + 1, k)
    end else let
        prval () = array_v_unnil(rest)
    in
        (done | ())
    end

implement mark_free(m) = let
    val+ ~MARKS(full, rest, pfm | p, k) = m
    val (full | ()) = pages_clear(array_v_nil(), full | p, 0, k)
    prval pf = array_v_unsplit(full, rest)
in
    array_ptr_free(pf, pfm | p)
end

// Sayfa i odunc alinir: back, sayfayi yerine koyar.
fn page_at{l:addr}{k:int}{i:nat | i < k}(
    full: array_v(MarkPage, l, k) | p: ptr(l), i: int(i)
):<> [m:addr] (MarkPage @ m, MarkPage @ m -<lin,prf> array_v(MarkPage, l, k) | ptr(m)) = let
    prval @(at, back) = array_v_takeout{MarkPage}{l}{k}{i}(full)
in
    (at, back | ptr_add<MarkPage>(p, i))
end

// --- Yuvanin satirlari: sayfa s / 256, satir (s mod 256) * 16 + by ---
fun rows_zero{b:nat | b + BLOCKS_PER_SIDE <= MARK_N}{i:nat | i <= BLOCKS_PER_SIDE} .<BLOCKS_PER_SIDE-i>. (
    pg: !MarkPage,
    b: int(b),
    i: int(i)
):<!wrt> void =
    if i < BLOCKS_PER_SIDE then let
        val () = arrayptr_set_at(pg, b + i, 0u)
    in
        rows_zero(pg, b, i + 1)
    end else
        ()

implement mark_clear(m, s) = let
    val+ @MARKS(full, rest, pfm | p, k) = m
    val (at, back | q) = page_at(full | p, s / CHUNK_PATCHES)
    val () = rows_zero(!q, (s mod CHUNK_PATCHES) * BLOCKS_PER_SIDE, 0)
    prval () = full := back(at)
    prval () = fold@(m)
in
    ()
end

implement mark_add(m, s, bx, by) = let
    val+ @MARKS(full, rest, pfm | p, k) = m
    val j = (s mod CHUNK_PATCHES) * BLOCKS_PER_SIDE + by
    val (at, back | q) = page_at(full | p, s / CHUNK_PATCHES)
    val w = arrayptr_get_at(!q, j)
    val () = arrayptr_set_at(!q, j, row_add(w, bx))
    prval () = full := back(at)
    prval () = fold@(m)
in
    ()
end

implement mark_has(m, s, bx, by) = let
    val+ @MARKS(full, rest, pfm | p, k) = m
    val j = (s mod CHUNK_PATCHES) * BLOCKS_PER_SIDE + by
    val (at, back | q) = page_at(full | p, s / CHUNK_PATCHES)
    val w = arrayptr_get_at(!q, j)
    prval () = full := back(at)
    prval () = fold@(m)
in
    row_has(w, bx)
end
