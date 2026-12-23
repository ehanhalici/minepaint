// tests/history/hist_glue.dats
// modul: canvas
// Geri al / yinele defterinin (src/canvas/history_pure.dats) C surucusu icin ince sarmalayicilari: tamsayi kodlari
// alir (tipli indekse BIR kez ayristirir), sonuclari duz tamsayi donusleri ve C geri cagrilariyla (histc_*) verir.
// Senaryo ve referans model tests/history/hist_main.c'dedir (tests/history/run.sh derler).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "canvas/layer_box.sats"
staload "canvas/surface_target.sats"
staload "canvas/dab_pure.sats"
staload "canvas/mark_pure.sats"
staload "canvas/history_pure.sats"

// Surucu parca sayisini bilmez.
vtypedef HistAny = [k:int] Hist(k)

// --- C geri cagrilari (tests/history/hist_main.c) ---
extern fun histc_claim(slot: int, atlas: int, ax: int, ay: int): void = "ext#histc_claim"
extern fun histc_range(found: int, pstart: int, pcount: int): void = "ext#histc_range"
extern fun histc_patch(
    slot: int,
    tile: int,
    bx: int,
    by: int,
    atlas: int,
    ax: int,
    ay: int,
    px: int,
    py: int
): void = "ext#histc_patch"
extern fun histc_blocks(any: int, bx0: int, bx1: int, by0: int, by1: int): void = "ext#histc_blocks"

fn bool_code(b: bool): int = if b then 1 else 0

// --- Vurus ---
extern fun histt_begin(h: !HistAny): void = "ext#histt_begin"

implement histt_begin(h) = hist_begin(h)

// Parca istegi (hist_room): doner eldeki parca sayisi, isteniyorsa + 1000; arguman aralik disi -1. Kabugun yaptigi gibi claim'den once
// sorulur, yanit histt_grow ile verilir.
extern fun histt_room(h: !HistAny, tile: int, bx: int, by: int): int = "ext#histt_room"

implement histt_room(h, tile, bx, by) = let
    val @(ok0, t) = ix_try(tile, TILE_ARR)
    val @(ok1, x) = ix_try(bx, BLOCKS_PER_SIDE)
    val @(ok2, y) = ix_try(by, BLOCKS_PER_SIDE)
in
    if ok0 && ok1 && ok2 then let
        val q = hist_room(h, t, x, y)
    in
        if q.want then q.need + 999 else q.need - 1
    end else
        ~1
end

// Yeni parca: sayfayi surucu verir (icerigi coptur: isaretler okunmadan once silinmelidir).
extern fun histc_page(): MarkPage = "ext#histc_page"
extern fun histt_grow{k:int}(h: !Hist(k) >> Hist(i)): #[i:int] void = "ext#histt_grow"

implement histt_grow(h) = let
    val p = histc_page()
in
    if hist_chunks(h) < UNDO_CHUNKS then hist_grow(h, p) else arrayptr_free(p)
end

extern fun histt_chunks(h: !HistAny): int = "ext#histt_chunks"

implement histt_chunks(h) = hist_chunks(h)

// Doner: 0 ClaimSkip, 1 ClaimOverflow, 2 ClaimSlot (histc_claim ile ayrintilar), -1 argumanlar aralik disi.
extern fun histt_claim(h: !HistAny, tile: int, bx: int, by: int): int = "ext#histt_claim"

implement histt_claim(h, tile, bx, by) = let
    val @(ok0, t) = ix_try(tile, TILE_ARR)
    val @(ok1, x) = ix_try(bx, BLOCKS_PER_SIDE)
    val @(ok2, y) = ix_try(by, BLOCKS_PER_SIDE)
in
    if ok0 && ok1 && ok2 then let
        val r = hist_claim(h, t, x, y)
    in
        case+ r.kind of
        | ClaimSkip() => 0
        | ClaimOverflow() => 1
        | ClaimSlot() => let
                val () = histc_claim(r.slot, r.atlas, r.ax, r.ay)
            in
                2
            end
    end else
        ~1
end

// Doner: 0 CommitNone, 1 CommitEntry, 2 CommitOverflow.
extern fun histt_commit(h: !HistAny): int = "ext#histt_commit"

implement histt_commit(h) =
    case+ hist_commit(h) of
    | CommitNone() => 0
    | CommitEntry() => 1
    | CommitOverflow() => 2

fn emit_range(r: EntryRange): int = let
    val () = histc_range(bool_code(r.found), r.pstart, r.pcount)
in
    bool_code(r.found)
end

extern fun histt_undo(h: !HistAny): int = "ext#histt_undo"

implement histt_undo(h) = emit_range(hist_undo(h))

extern fun histt_redo(h: !HistAny): int = "ext#histt_redo"

implement histt_redo(h) = emit_range(hist_redo(h))

// Doner: 1 tamam (histc_patch yazildi), 0 argumanlar aralik disi.
extern fun histt_patch(h: !HistAny, pstart: int, k: int): int = "ext#histt_patch"

implement histt_patch(h, pstart, k) = let
    val @(ok0, ps) = ix_try(pstart, PATCH_CAP)
    val @(ok1, kk) = ix_try(k, PATCH_CAP)
in
    if ok0 && ok1 then let
        val p = hist_patch_at(h, ps, kk)
        val () = histc_patch(p.slot, p.tile, p.bx, p.by, p.atlas, p.ax, p.ay, p.px, p.py)
    in
        1
    end else
        0
end

extern fun histt_len(h: !HistAny): int = "ext#histt_len"

implement histt_len(h) = hist_len(h)

extern fun histt_cursor(h: !HistAny): int = "ext#histt_cursor"

implement histt_cursor(h) = hist_cursor(h)

extern fun histt_pused(h: !HistAny): int = "ext#histt_pused"

implement histt_pused(h) = hist_pused(h)

// --- Dab geometrisi ---
fn emit_blocks(b: BlockRange): void = histc_blocks(bool_code(b.any), b.bx0, b.bx1, b.by0, b.by1)

extern fun histt_disk(lx: float, ly: float, r: float): void = "ext#histt_disk"

implement histt_disk(lx, ly, r) = emit_blocks(disk_blocks(@{fx = lx, fy = ly}, r))

fn mk_fan(radius: float): DabFan = let
    val c = premul_of(@{sr = 0.0f, sg = 0.0f, sb = 0.0f}, 1.0f)
in
    @{radius = radius, inner = c, outer = c}
end

// Elle kurulmus dab komutu (kip: boya; silginin 4 kati yaricap soft_r'a zaten yazilidir). Tile (tx, ty) yalniz
// [0, 1000) araligindadir.
extern fun histt_dab(
    x: float,
    y: float,
    soft_r: float,
    hard_r: float,
    hard: int,
    scale: int,
    sx: float,
    sy: float,
    tx: int,
    ty: int
): int = "ext#histt_dab"

implement histt_dab(x, y, soft_r, hard_r, hard, scale, sx, sy, tx, ty) = let
    val @(ok0, ttx) = ix_try(tx, 1000)
    val @(ok1, tty) = ix_try(ty, 1000)
    val xf = @{
        x = x,
        y = y,
        rotate = false,
        angle_deg = 0.0f,
        scale = (scale != 0),
        sx = sx,
        sy = sy
    }: DabXform
    val cmd = @{
        mode = DrawPaint(),
        xform = xf,
        shade = @{rgb = @{sr = 0.0f, sg = 0.0f, sb = 0.0f}, opaque = 0.0f, hardness = 0.0f},
        hard = (hard != 0),
        hard_fan = mk_fan(hard_r),
        soft_fan = mk_fan(soft_r)
    }: DabCmd
in
    if ok0 && ok1 then let
        val () = emit_blocks(dab_blocks(cmd, ttx, tty))
    in
        1
    end else
        0
end
