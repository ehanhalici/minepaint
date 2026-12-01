// Tipli firca tablolari: veri dosya duzeyinde sabit `val` DEGILDIR (G25: surec omurlu tahsis yok). Her set dosyasi
// tablolarini ureten fonksiyonlar tasir; X_apply bir yukleme icin dogrusal BrushData'yi kurar, uygular ve serbest
// birakir (brush_data_free); adlar yigin dizisinden okunur (X_names_at). Erisim `Ix(n)` ile.
// Aralik disi indeks ve ters [lo, hi) araligi tasarim ihlalidir (anth_die); sessiz varsayilan donulmez.
#ifndef BRUSH_HELPERS_HATS
#define BRUSH_HELPERS_HATS

staload "draw_engine/setting_id.sats"
staload "draw_engine/input_id.sats"
staload "draw_engine/brush_view.sats"
staload "draw_engine/brush_load.sats"
#include "sys/airlock.hats"
#include "sys/arena.hats"

// Bir koleksiyonun ayar/egri/nokta tablolari (boyutlar tipte).
vtypedef BrushData(s:int,c:int,p:int) = @{
    ns = int(s),
    nc = int(c),
    np = int(p),
    sids = arrayptr(int, s),
    bases = arrayptr(float, s),
    c0s = arrayptr(int, s),
    c1s = arrayptr(int, s),
    inps = arrayptr(int, c),
    p0s = arrayptr(int, c),
    pns = arrayptr(int, c),
    xs = arrayptr(float, p),
    ys = arrayptr(float, p)
}

fn table_iget{n:pos}(t: !arrayptr(int, n), n: int(n), k: int): int = let
    val @(ok, i) = ix_try(k, n)
in
    if ok then
        t[i]
    else
        anth_die_int(DieContractViolation())
end

fn table_fget{n:pos}(t: !arrayptr(float, n), n: int(n), k: int): float = let
    val @(ok, i) = ix_try(k, n)
in
    if ok then
        t[i]
    else
        g0float2float_double_float(anth_die_dbl(DieContractViolation()))
end

// Ad tablosu indeksi (set dosyasindaki X_names_at yigin dizisine; eskiden ad dizisinden okuyan table_sget): aralik
// disi indeks tasarim ihlalidir.
fn table_sget{n:pos}(n: int(n), k: int): Ix(n) = let
    val @(ok, i) = ix_try(k, n)
in
    if ok then
        i
    else
        anth_die_flat<Ix(n)>(DieContractViolation())
end

// Bir yuklemenin tablolarini birakir (X_apply sonunda): yukleme basina kurulan dogrusal kayit sizdirilamaz.
fn brush_data_free{s,c,p:int}(d: &BrushData(s, c, p) >> BrushData(s, c, p)?): void = let
    val () = arrayptr_free(d.sids)
    val () = arrayptr_free(d.bases)
    val () = arrayptr_free(d.c0s)
    val () = arrayptr_free(d.c1s)
    val () = arrayptr_free(d.inps)
    val () = arrayptr_free(d.p0s)
    val () = arrayptr_free(d.pns)
    val () = arrayptr_free(d.xs)
in
    arrayptr_free(d.ys)
end

// Tablo araligi [lo, hi) uzunlugu: ust sinir alt sinirdan kucuk olamaz. Ters aralik sabit tablonun
// bozuk uretildigi anlamina gelir (tasarim ihlali, anth_die); sessizce 0'a kirpilmaz.
fn table_span(lo: int, hi: int): [r:nat] int(r) = let
    val d = airlock_int(hi - lo)
in
    if d >= 0 then
        d
    else
        anth_die_flat<intGte(0)>(DieContractViolation())
end

// Tablodaki sayac (egri nokta sayisi) dogal sayidir; negatif deger bozuk tablodur.
fn table_count(n: int): [r:nat] int(r) = table_span(0, n)

fn apply_point_at{s,c,p:pos}{bh:nat | bh < BRUSH_CAP}(
    pf: !BRUSH_LIVE(bh) | b: BrushId(bh),
    sid: int,
    inp: int,
    d: &BrushData(s, c, p),
    idx: int,
    pi: int,
    ba: !BrushArena
): void =
    draw_engine_brush_set_mapping_point(
        pf | b,
        setting_of(sid),
        input_of(inp),
        pi,
        table_fget(d.xs, d.np, idx),
        table_fget(d.ys, d.np, idx),
        ba
    )

fun apply_points{s,c,p:pos}{bh:nat | bh < BRUSH_CAP}{r:nat} .<r>. (
    pf: !BRUSH_LIVE(bh) | b: BrushId(bh),
    sid: int,
    inp: int,
    d: &BrushData(s, c, p),
    p0: int,
    pi: int,
    rem: int(r),
    ba: !BrushArena
): void =
    if rem > 0 then let
        val () = apply_point_at(pf | b, sid, inp, d, p0 + pi, pi, ba)
    in
        apply_points(pf | b, sid, inp, d, p0, pi + 1, rem - 1, ba)
    end else
        ()

fn apply_curve{s,c,p:pos}{bh:nat | bh < BRUSH_CAP}(
    pf: !BRUSH_LIVE(bh) | b: BrushId(bh),
    sid: int,
    d: &BrushData(s, c, p),
    c: int,
    ba: !BrushArena
): void = let
    val inp = table_iget(d.inps, d.nc, c)
    val n = table_count(table_iget(d.pns, d.nc, c))
    val p0 = table_iget(d.p0s, d.nc, c)
    val () = draw_engine_brush_set_mapping_n(pf | b, setting_of(sid), input_of(inp), n, ba)
in
    apply_points(pf | b, sid, inp, d, p0, 0, n, ba)
end

fun apply_curves{s,c,p:pos}{bh:nat | bh < BRUSH_CAP}{r:nat} .<r>. (
    pf: !BRUSH_LIVE(bh) | b: BrushId(bh),
    sid: int,
    d: &BrushData(s, c, p),
    cu: int,
    rem: int(r),
    ba: !BrushArena
): void =
    if rem > 0 then let
        val () = apply_curve(pf | b, sid, d, cu, ba)
    in
        apply_curves(pf | b, sid, d, cu + 1, rem - 1, ba)
    end else
        ()

fn apply_setting{s,c,p:pos}{bh:nat | bh < BRUSH_CAP}(
    pf: !BRUSH_LIVE(bh) | b: BrushId(bh),
    d: &BrushData(s, c, p),
    k: int,
    ba: !BrushArena
): void = let
    val sid = table_iget(d.sids, d.ns, k)
    val c0 = table_iget(d.c0s, d.ns, k)
    val c1 = table_iget(d.c1s, d.ns, k)
    val () = draw_engine_brush_set_base_value(pf | b, setting_of(sid), table_fget(d.bases, d.ns, k), ba)
in
    apply_curves(pf | b, sid, d, c0, table_span(c0, c1), ba)
end

fun brush_apply_range{s,c,p:pos}{bh:nat | bh < BRUSH_CAP}{r:nat} .<r>. (
    pf: !BRUSH_LIVE(bh) | b: BrushId(bh),
    d: &BrushData(s, c, p),
    k: int,
    rem: int(r),
    ba: !BrushArena
): void =
    if rem > 0 then let
        val () = apply_setting(pf | b, d, k, ba)
    in
        brush_apply_range(pf | b, d, k + 1, rem - 1, ba)
    end else
        ()

// Koleksiyon girdisi i: [b0[i], b1[i]) araligindaki ayarlari uygular.
fn brush_apply_item{n,s,c,p:pos}{bh:nat | bh < BRUSH_CAP}(
    pf: !BRUSH_LIVE(bh) | b: BrushId(bh),
    i: int,
    lo: !arrayptr(int, n),
    hi: !arrayptr(int, n),
    n: int(n),
    d: &BrushData(s, c, p),
    ba: !BrushArena
): void = let
    val k0 = table_iget(lo, n, i)
    val k1 = table_iget(hi, n, i)
in
    brush_apply_range(pf | b, d, k0, table_span(k0, k1), ba)
end


#endif
