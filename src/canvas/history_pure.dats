// src/canvas/history_pure.dats
// SAF (M008): geri al / yinele defteri (canvas/history_pure.sats). Etki kaniti, GL, log ve saat yoktur; tum tamsayi
// aritmetigi sys/bounded_int.hats ile (tasma tipte kanitli). Sayaclar uc ayri tipli kayittir (HistRing, HistPool,
// HistStroke): gecis fonksiyonlari degeri alir ve yeni degeri dondurur, dizilere yalniz yazan govdeler dokunur.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "canvas/layer_box.sats"
staload "canvas/dab_pure.sats"
staload "sys/nzfloat.sats"
staload "sys/units.sats"
staload "canvas/tile_pure.sats"
staload "canvas/mark_pure.sats"
staload "canvas/history_pure.sats"

// --- Halka indeksleri ---
fn ent_slot(hd: HistIx, i: HistCount):<> HistIx = (hd + i) mod HIST_CAP

// Halkadaki yama yuvasi: eldeki parcalarin (ck) yuvalarinda sarar.
fn pat_slot{ck:int | 1 <= ck; ck <= UNDO_CHUNKS}(ck: int(ck), p: PatchIx, k: natLte(32768)):<> natLt(CHUNK_PATCHES * ck) =
    (p + k) mod (ck * CHUNK_PATCHES)

// Atlas konumu: atlas = yuva / 4096, ax = (yuva mod 64) * 64, ay = ((yuva / 64) mod 64) * 64.
fn slot_atlas(slot: PatchIx):<> @(AtlasIx, AtlasPx, AtlasPx) = let
    val a = slot / ATLAS_PATCHES
    val cx = slot mod BLOCK
    val cy = (slot / BLOCK) mod BLOCK
in
    @(a, cx * BLOCK, cy * BLOCK)
end

// --- Sayac gecisleri (saf) ---
fn ring_empty():<> HistRing = @{head = 0, len = 0, cursor = 0}

fn pool_empty{ck:pos}(ck: int(ck)):<> HistPool(ck) = @{ptail = 0, phead = 0, pused = 0, chunks = ck}

// Kayit halkasi, en eski kayit atildiktan sonra (ln >= 1).
fn ring_dropped{hd,ln,cu:int | 0 <= hd; hd < HIST_CAP; 1 <= ln; ln <= HIST_CAP; 0 <= cu; cu <= ln}(
    hd: int(hd),
    ln: int(ln),
    cu: int(cu)
):<> HistRing = let
    val hd2 = (hd + 1) mod HIST_CAP
in
    if cu <= 0 then
        @{head = hd2, len = ln - 1, cursor = 0}
    else
        @{head = hd2, len = ln - 1, cursor = cu - 1}
end

// En eski kaydi atar: head ilerler, len ve cursor azalir, yamalari ptail'den serbest kalir. Kayit yoksa degismez.
// Havuz sayaci kayitla tutarsizsa (tipte kanitlanamaz, olmamali) her sey temizlenir.
fn drop_oldest{ck:int | 1 <= ck; ck <= UNDO_CHUNKS}(
    es: !arrayptr(HEntry, HIST_CAP),
    rg: HistRing,
    pl: HistPool(ck)
):<> @(HistRing, HistPool(ck)) = let
    val @{head = hd, len = ln, cursor = cu} = rg
    val @{ptail = pt, phead = ph, pused = pu, chunks = ck} = pl
in
    if ln <= 0 then
        @(rg, pl)
    else let
        val @{pstart = ps, pcount = pc} = arrayptr_get_at(es, hd)
    in
        if pc <= pu then let
            val pt2 = pat_slot(ck, pt, pc)
            val pu2 = pu - pc
            val pl2: HistPool(ck) = @{ptail = pt2, phead = ph, pused = pu2, chunks = ck}
        in
            @(ring_dropped(hd, ln, cu), pl2)
        end else
            @(ring_empty(), pool_empty(ck))
    end
end

// Yineleme dalini keser: len := cursor; kesilen kayitlarin yamalari phead'den geri birakilir. Kalan yamalar
// ptail'den son tutulan kaydin sonuna kadardir (kesilen kayitlar >= 1 yama tasidigindan fark belirsiz degildir).
fn cut_redo{ck:int | 1 <= ck; ck <= UNDO_CHUNKS}(
    es: !arrayptr(HEntry, HIST_CAP),
    rg: HistRing,
    pl: HistPool(ck)
):<> @(HistRing, HistPool(ck)) = let
    val @{head = hd, len = ln, cursor = cu} = rg
    val @{ptail = pt, phead = ph, pused = pu, chunks = ck} = pl
in
    if cu >= ln then
        @(rg, pl)
    else if cu <= 0 then
        @(@{head = hd, len = 0, cursor = 0}, @{ptail = pt, phead = pt, pused = 0, chunks = ck})
    else let
        val @{pstart = ps, pcount = pc} = arrayptr_get_at(es, ent_slot(hd, cu - 1))
        val used = pat_slot(ck, ps, pc + (ck * CHUNK_PATCHES - pt))
        val ph2 = pat_slot(ck, pt, used)
    in
        @(@{head = hd, len = cu, cursor = cu}, @{ptail = pt, phead = ph2, pused = used, chunks = ck})
    end
end

// Havuz doluysa en eski kaydi atar (bir kayit >= 1 yama tasir).
fn make_room{ck:int | 1 <= ck; ck <= UNDO_CHUNKS}(
    es: !arrayptr(HEntry, HIST_CAP),
    rg: HistRing,
    pl: HistPool(ck)
):<> @(HistRing, HistPool(ck)) = let
    val @{ptail = pt, phead = ph, pused = pu, chunks = ck} = pl
in
    if pu < ck * CHUNK_PATCHES then
        @(rg, pl)
    else
        drop_oldest(es, rg, pl)
end

// Henuz yama alinmamis vurusta (cc = 0) yineleme dalini keser.
fn cut_if_fresh{ck:int | 1 <= ck; ck <= UNDO_CHUNKS}(
    es: !arrayptr(HEntry, HIST_CAP),
    rg: HistRing,
    pl: HistPool(ck),
    cc: PatchCount
):<> @(HistRing, HistPool(ck)) =
    if cc <= 0 then
        cut_redo(es, rg, pl)
    else
        @(rg, pl)

// Kayit halkasi doluysa en eski kaydi atar (commit oncesi).
fn drop_if_full{ck:int | 1 <= ck; ck <= UNDO_CHUNKS}(
    es: !arrayptr(HEntry, HIST_CAP),
    rg: HistRing,
    pl: HistPool(ck)
):<> @(HistRing, HistPool(ck)) = let
    val @{head = hd, len = ln, cursor = cu} = rg
in
    if ln >= HIST_CAP then
        drop_oldest(es, rg, pl)
    else
        @(rg, pl)
end

implement hist_new() =
    HIST(@{
        entries = arrayptr_make_elt<HEntry>(i2sz(HIST_CAP), @{pstart = 0, pcount = 0}),
        patches = arrayptr_make_elt<HPatch>(i2sz(PATCH_CAP), @{tile = 0, bx = 0, by = 0}),
        home = arrayptr_make_elt<PatchIx>(i2sz(TILE_ARR), 0),
        marks = mark_new(),
        ring = ring_empty(),
        pool = pool_empty(1),
        stroke = @{first = 0, count = 0, overflow = false}
    })

implement hist_free(h) = let
    val+ ~HIST(r) = h
    val () = arrayptr_free(r.entries)
    val () = arrayptr_free(r.patches)
    val () = mark_free(r.marks)
in
    arrayptr_free(r.home)
end

// --- hist_begin ---
// Commit edilmemis vurusun yamalarini geri verir: pused -= count, phead kalan bolgenin sonu (= vurusun ilk yamasi;
// tutarsizsa her sey temizlenir).
fn rollback_stroke{ck:int | 1 <= ck; ck <= UNDO_CHUNKS}(rg: HistRing, pl: HistPool(ck), sk: HistStroke):<> @(HistRing, HistPool(ck)) = let
    val @{ptail = pt, phead = ph, pused = pu, chunks = ck} = pl
    val @{first = cf, count = cc, overflow = ov} = sk
in
    if cc <= 0 then
        @(rg, pl)
    else if cc <= pu then let
        val ph2 = pat_slot(ck, pt, pu - cc)
    in
        @(rg, @{ptail = pt, phead = ph2, pused = pu - cc, chunks = ck})
    end else
        @(ring_empty(), pool_empty(ck))
end

implement hist_begin(h) = let
    val+ @HIST(r) = h
    val @(rg, pl) = rollback_stroke(r.ring, r.pool, r.stroke)
    val () = r.ring := rg
    val () = r.pool := pl
    val () = r.stroke := @{first = 0, count = 0, overflow = false}
    prval () = fold@(h)
in
    ()
end

// --- hist_claim ---
fn claim_none(k: ClaimKind):<> ClaimResult = @{kind = k, slot = 0, atlas = 0, ax = 0, ay = 0}

fn claim_overflow{ck:int}(r: &HistRec(ck), sk: HistStroke):<!wrt> ClaimResult = let
    val @{first = cf, count = cc, overflow = ov} = sk
    val () = r.stroke := @{first = cf, count = cc, overflow = true}
in
    claim_none(ClaimOverflow())
end

implement stroke_holds(cap, first, count, s) =
    if s >= first then
        s - first < count
    else
        s + cap - first < count

// Tile'in acik vurustaki ilk yamasi (history_pure.sats HIST degismezi): found = false ise vurus tile'dan bir sey almadi.
fn tile_home{ck:int | 1 <= ck; ck <= UNDO_CHUNKS}(
    r: &HistRec(ck),
    tile: TileIx
):<> @(bool, natLt(CHUNK_PATCHES * ck)) = let
    val s = arrayptr_get_at(r.home, tile)
    val cap = r.pool.chunks * CHUNK_PATCHES
    val @{first = cf, count = cc, overflow = ov} = r.stroke
    val @{tile = t, bx = bx, by = by} = arrayptr_get_at(r.patches, s)
in
    if (t = tile) * (s < cap) * (cf < cap) then
        @(stroke_holds(cap, cf, cc, s), s)
    else
        @(false, 0)
end

// Blok bu vurusta alindi mi.
fn is_claimed{ck:int | 1 <= ck; ck <= UNDO_CHUNKS}(
    r: &HistRec(ck),
    tile: TileIx,
    bx: BlockIx,
    by: BlockIx
):<> bool = let
    val @(found, s) = tile_home(r, tile)
in
    if found then mark_has(r.marks, s, bx, by) else false
end

// Isaret, tile'in vurustaki ilk yamasinin yuvasina konur; ilk yama buysa (yuva ph) isaretler once silinir.
fn mark_claim{ck:int | 1 <= ck; ck <= UNDO_CHUNKS}{ph:nat | ph < CHUNK_PATCHES * ck}(
    r: &HistRec(ck),
    ph: int(ph),
    tile: TileIx,
    bx: BlockIx,
    by: BlockIx
):<!wrt> void = let
    val @(found, s) = tile_home(r, tile)
in
    if found then
        mark_add(r.marks, s, bx, by)
    else let
        val () = arrayptr_set_at(r.home, tile, ph)
        val () = mark_clear(r.marks, ph)
    in
        mark_add(r.marks, ph, bx, by)
    end
end

// Havuzda yer varken yamayi yazar: isaret + yama halkasi + sayaclar. Yer acilamadiysa (vurus eldeki yuvalara sigmadi)
// tasma.
fn claim_place{ck:int | 1 <= ck; ck <= UNDO_CHUNKS}(
    r: &HistRec(ck),
    pl: HistPool(ck),
    sk: HistStroke,
    tile: TileIx,
    bx: BlockIx,
    by: BlockIx
):<!wrt> ClaimResult = let
    val @{ptail = pt, phead = ph, pused = pu, chunks = ck} = pl
    val @{first = cf, count = cc, overflow = ov} = sk
in
    if (pu < ck * CHUNK_PATCHES) * (cc < PATCH_CAP) then let
        val () = mark_claim(r, ph, tile, bx, by)
        val () = arrayptr_set_at(r.patches, ph, @{tile = tile, bx = bx, by = by})
        val ph2 = pat_slot(ck, ph, 1)
        val np: HistPool(ck) = @{ptail = pt, phead = ph2, pused = pu + 1, chunks = ck}
        val () = r.pool := np
        val first2 = (if cc <= 0 then ph else cf): PatchIx
        val ns: HistStroke = @{first = first2, count = cc + 1, overflow = false}
        val () = r.stroke := ns
        val @(a, ax, ay) = slot_atlas(ph)
    in
        @{kind = ClaimSlot(), slot = ph, atlas = a, ax = ax, ay = ay}
    end else
        claim_overflow(r, sk)
end

// Ilk gercek claim'de yineleme dali kesilir (cc = 0: henuz yama alinmamis), sonra gerekirse yer acilir.
fn claim_prepare{ck:int | 1 <= ck; ck <= UNDO_CHUNKS}(r: &HistRec(ck)):<!wrt> void = let
    val @{first = cf, count = cc, overflow = ov} = r.stroke
    val @(rg1, pl1) = cut_if_fresh(r.entries, r.ring, r.pool, cc)
    val @(rg2, pl2) = make_room(r.entries, rg1, pl1)
    val () = r.ring := rg2
in
    r.pool := pl2
end

fn claim_fresh{ck:int | 1 <= ck; ck <= UNDO_CHUNKS}(
    r: &HistRec(ck),
    tile: TileIx,
    bx: BlockIx,
    by: BlockIx
):<!wrt> ClaimResult = let
    val () = claim_prepare(r)
in
    claim_place(r, r.pool, r.stroke, tile, bx, by)
end

// --- Parca istegi ---
// Kullanilan bolge [pt, pt + pu) halkanin sonuna dayali mi (sarmamis ve son yuva dolu).
fn pool_at_end{ck:int | 1 <= ck; ck <= UNDO_CHUNKS}(pl: HistPool(ck)):<> bool = let
    val @{ptail = pt, phead = ph, pused = pu, chunks = ck} = pl
in
    pt + pu = ck * CHUNK_PATCHES
end

// Alma yineleme dalini kesecekse kesilen kayitlarin yuvalari yeter (bir kayit >= 1 yama): parca istenmez.
fn redo_frees(rg: HistRing, sk: HistStroke):<> bool = let
    val @{head = hd, len = ln, cursor = cu} = rg
    val @{first = cf, count = cc, overflow = ov} = sk
in
    (cc <= 0) * (cu < ln)
end

implement hist_room{ck}(h, tile, bx, by) = let
    val+ @HIST(r) = h
    val ck = r.pool.chunks
    val need = ck + 1
    val res = (
        if ck < UNDO_CHUNKS then
            (if pool_at_end(r.pool) * not(redo_frees(r.ring, r.stroke)) * not(r.stroke.overflow)
                * not(is_claimed(r, tile, bx, by)) then
                @{want = true, need = need}
            else
                @{want = false, need = need})
        else
            @{want = false, need = need}
    ): RoomAsk(ck)
    prval () = fold@(h)
in
    res
end

// Bolge sona dayaliyken eski son, yeni halkada siradaki bos yuvadir.
fn add_chunk{ck:int | 1 <= ck; ck < UNDO_CHUNKS}{pt,ph,pu:nat | pt < CHUNK_PATCHES * ck; pt + pu == CHUNK_PATCHES * ck}(
    r: &HistRec(ck) >> HistRec(ck + 1),
    pl: HistPoolI(pt, ph, pu, ck),
    p: MarkPage
):<!wrt> void = let
    val @{ptail = pt, phead = ph, pused = pu, chunks = ck} = pl
    val () = mark_push(r.marks, p)
in
    r.pool := @{ptail = pt, phead = pt + pu, pused = pu, chunks = ck + 1}
end

implement hist_grow(h, p) = let
    val+ @HIST(r) = h
    val pl = r.pool
in
    if (pl.chunks < UNDO_CHUNKS) * (pl.ptail + pl.pused = pl.chunks * CHUNK_PATCHES) then let
        val () = add_chunk(r, pl, p)
        prval () = fold@(h)
    in
        ()
    end else let
        prval () = fold@(h)
    in
        arrayptr_free(p)
    end
end

implement hist_claim(h, tile, bx, by) = let
    val+ @HIST(r) = h
    val res = (
        if is_claimed(r, tile, bx, by) then
            claim_none(ClaimSkip())
        else if r.stroke.overflow then
            claim_none(ClaimOverflow())
        else
            claim_fresh(r, tile, bx, by)
    ): ClaimResult
    prval () = fold@(h)
in
    res
end

// --- hist_commit ---
fn commit_clear{ck:int | 1 <= ck; ck <= UNDO_CHUNKS}(r: &HistRec(ck)):<!wrt> CommitResult = let
    val @{first = cf, count = cc, overflow = ov} = r.stroke
    val @{ptail = pt, phead = ph, pused = pu, chunks = ck} = r.pool
    val () = r.ring := ring_empty()
    val () = r.pool := pool_empty(ck)
    val () = r.stroke := @{first = 0, count = 0, overflow = false}
in
    CommitOverflow()
end

// Kaydi iter: halka doluysa en eskisi atilir; kayit (first, count) yeni sona yazilir, imlec sona gelir.
fn commit_push{ck:int | 1 <= ck; ck <= UNDO_CHUNKS}(r: &HistRec(ck)):<!wrt> CommitResult = let
    val @{first = cf, count = cc, overflow = ov} = r.stroke
    val @(rg1, pl1) = drop_if_full(r.entries, r.ring, r.pool)
    val @{head = hd, len = ln, cursor = cu} = rg1
in
    if ln < HIST_CAP then let
        val () = arrayptr_set_at(r.entries, ent_slot(hd, ln), @{pstart = cf, pcount = cc})
        val () = r.ring := @{head = hd, len = ln + 1, cursor = ln + 1}
        val () = r.pool := pl1
        val () = r.stroke := @{first = cf, count = 0, overflow = false}
    in
        CommitEntry()
    end else
        commit_clear(r)
end

implement hist_commit(h) = let
    val+ @HIST(r) = h
    val @{first = cf, count = cc, overflow = ov} = r.stroke
    val res = (
        if ov then
            commit_clear(r)
        else if cc <= 0 then
            CommitNone()
        else
            commit_push(r)
    ): CommitResult
    prval () = fold@(h)
in
    res
end

// --- hist_undo / hist_redo ---
fn no_range():<> EntryRange = @{found = false, pstart = 0, pcount = 0}

// Vurus acikken (yama alinmisken) imlec oynamaz.
fn stroke_open(sk: HistStroke):<> bool = let
    val @{first = cf, count = cc, overflow = ov} = sk
in
    cc > 0
end

implement hist_undo(h) = let
    val+ @HIST(r) = h
    val @{head = hd, len = ln, cursor = cu} = r.ring
    val res = (
        if stroke_open(r.stroke) then
            no_range()
        else if cu <= 0 then
            no_range()
        else let
            val @{pstart = ps, pcount = pc} = arrayptr_get_at(r.entries, ent_slot(hd, cu - 1))
            val () = r.ring := @{head = hd, len = ln, cursor = cu - 1}
        in
            @{found = true, pstart = ps, pcount = pc}
        end
    ): EntryRange
    prval () = fold@(h)
in
    res
end

implement hist_redo(h) = let
    val+ @HIST(r) = h
    val @{head = hd, len = ln, cursor = cu} = r.ring
    val res = (
        if stroke_open(r.stroke) then
            no_range()
        else if cu >= ln then
            no_range()
        else let
            val @{pstart = ps, pcount = pc} = arrayptr_get_at(r.entries, ent_slot(hd, cu))
            val () = r.ring := @{head = hd, len = ln, cursor = cu + 1}
        in
            @{found = true, pstart = ps, pcount = pc}
        end
    ): EntryRange
    prval () = fold@(h)
in
    res
end

// --- Okuyucular ---
implement hist_patch_at(h, pstart, k) = let
    val+ @HIST(r) = h
    val @{ptail = pt, phead = ph, pused = pu, chunks = ck} = r.pool
    val slot = pat_slot(ck, pstart, k)
    val @{tile = t, bx = bx, by = by} = arrayptr_get_at(r.patches, slot)
    val @(a, ax, ay) = slot_atlas(slot)
    prval () = fold@(h)
in
    @{
        slot = slot,
        tile = t,
        bx = bx,
        by = by,
        atlas = a,
        ax = ax,
        ay = ay,
        px = bx * BLOCK,
        py = by * BLOCK
    }
end

implement hist_len(h) = let
    val+ @HIST(r) = h
    val @{head = hd, len = ln, cursor = cu} = r.ring
    prval () = fold@(h)
in
    ln
end

implement hist_cursor(h) = let
    val+ @HIST(r) = h
    val @{head = hd, len = ln, cursor = cu} = r.ring
    prval () = fold@(h)
in
    cu
end

implement hist_pused(h) = let
    val+ @HIST(r) = h
    val @{ptail = pt, phead = ph, pused = pu, chunks = ck} = r.pool
    prval () = fold@(h)
in
    pu
end

implement hist_chunks(h) = let
    val+ @HIST(r) = h
    val @{ptail = pt, phead = ph, pused = pu, chunks = ck} = r.pool
    prval () = fold@(h)
in
    ck
end

// --- Dab geometrisi ---
// Kenar payi (piksel): ucgen yelpazesi piksel merkezi kuraliyla taranir (GL_POLYGON_SMOOTH / cok ornekleme yok);
// pay kayan nokta yuvarlamasini ve yarim piksel tarama kenarini ortuler.
#define DAB_BLOCK_MARGIN 2.0f

// Kenar payli sinirlar float'ta hesaplanir (ayni islemler, ayni sira); her biri BIR kez doyurmali tabana cevrilir
// (sys/nzfloat.sats float_floor_sat: NaN -> bool false; +-inf ve dev degerler +-BLOCK_PX_LIM'e doyar).
#define BLOCK_PX_LIM 1073742848

typedef BlockPx = [k:int | ~1073742848 <= k; k <= 1073742848] int(k)

fn blk_of(v: BlockPx):<> BlockIx = let
    (* clamp: tile disina tasan kenar tile sinirina kirpilir; kirpma yazilan bloklari azaltmaz, disk tile ile kesisiyor *)
    val c = bounded_clamp(v, 0, 1023)
in
    bounded_fdiv64(c)
end

fn no_blocks():<> BlockRange = @{any = false, bx0 = 0, bx1 = 0, by0 = 0, by1 = 0}

// Tile icindeki [lo, hi] piksel araligi bir tile'a degiyor mu.
fn span_hits(lo: BlockPx, hi: BlockPx):<> bool = (hi >= 0) * (lo < 1024) * (lo <= hi)

implement disk_blocks(c, r) = let
    val @(ok0, lo_x) = float_floor_sat(c.fx - r - DAB_BLOCK_MARGIN, BLOCK_PX_LIM)
    val @(ok1, hi_x) = float_floor_sat(c.fx + r + DAB_BLOCK_MARGIN, BLOCK_PX_LIM)
    val @(ok2, lo_y) = float_floor_sat(c.fy - r - DAB_BLOCK_MARGIN, BLOCK_PX_LIM)
    val @(ok3, hi_y) = float_floor_sat(c.fy + r + DAB_BLOCK_MARGIN, BLOCK_PX_LIM)
in
    if ok0 * ok1 * ok2 * ok3 * span_hits(lo_x, hi_x) * span_hits(lo_y, hi_y) then
        @{
            any = true,
            bx0 = blk_of(lo_x),
            bx1 = blk_of(hi_x),
            by0 = blk_of(lo_y),
            by1 = blk_of(hi_y)
        }
    else
        no_blocks()
end

fn f_max(a: float, b: float):<> float = if a > b then a else b

// Dab'in yaricap ustu siniri: yumusak ve (sert ise) sert yelpazenin buyugu; olcek yalniz kucultur ama >= 1 olursa
// (genel durum) carpana girer. Doner, merkez donusumu da eslenir (donme merkezi etrafindadir, yaricap degismez).
implement dab_reach(cmd) = let
    val soft = cmd.soft_fan.radius
    val hard = if cmd.hard then cmd.hard_fan.radius else 0.0f
    val base = f_max(soft, hard)
    val xf = cmd.xform
    val s =
        if xf.scale then
            f_max(1.0f, f_max(xf.sx, xf.sy))
        else
            1.0f
in
    g0float_mul_float(base, s)
end

implement dab_blocks(cmd, tx, ty) =
    disk_blocks(world_to_fbo(tile_frame(tx, ty), @{wx = cmd.xform.x, wy = cmd.xform.y}), dab_reach(cmd))
