// Tipli firca tablolari: veri dosya duzeyinde sabit `val` DEGILDIR (G25: surec omurlu tahsis yok) ve yukleme basina
// yigin (heap) tahsisi de YOKTUR: her set dosyasinin X_apply'i tablolarini yerel YIGIN dizileri (`var t = @[T][n](...)`)
// olarak kurar, uygular ve cercevesiyle birlikte birakir; adlar da yigin dizisinden okunur (X_brush_name). Bu yuzden
// firca listesine tiklamak (katalog yuklemesi) olay dongusunde ayirici cagirmaz (scripts/app_smoke.sh senaryo (g)).
//
// Tablo ogeleri TIPLIDIR ve tablolarin butunlugu derleme zamaninda kanitlanir (her literal dizi baslaticisinda T'ye
// karsi denetlenir; bozuk tablo derlenmez):
//   items  : Span(ns)       firca basina ayar araligi [lo, hi), lo <= hi <= ns
//   sids   : SettingIx      ayar kodu < 65
//   curves : Span(nc)       ayar basina egri araligi [lo, hi), lo <= hi <= nc
//   inps   : InputIx        girdi kodu < 18
//   points : PointSpan(np)  egri basina @(ilk nokta, nokta sayisi): ilk + sayi <= np, sayi CurveN (0 ya da [2, 64])
// Bu yuzden yuklemede aralik disi indeks, ters aralik ya da gecersiz kod DURUMU YOKTUR: calisma zamani denetimi ve
// olumcul dal bulunmaz.
#ifndef BRUSH_HELPERS_HATS
#define BRUSH_HELPERS_HATS

#include "sys/bounded_int.hats"

staload "draw_engine/setting_id.sats"
staload "draw_engine/input_id.sats"
staload "draw_engine/brush_view.sats"
staload "draw_engine/brush_load.sats"

// [lo, hi) araligi: lo <= hi <= n (bos aralik izinli, ters aralik temsil edilemez).
typedef Span(n:int) = [lo,hi:nat | lo <= hi; hi <= n] @(int(lo), int(hi))
// Egri noktalari: @(ilk, sayi), ilk + sayi <= n; sayi egri nokta sayisi tipindedir (CurveN).
typedef PointSpan(n:int) =
    [p,k:nat | p + k <= n; k <= MAPPING_CURVE_POINTS; k != 1] @(int(p), int(k))

// Egrinin noktalari: nokta i (< k <= 64) tablonun q + i (< q + k <= np) ogesidir; ikisi de tipte kanitli.
fun apply_points
    {p:pos | p <= INT_MAX}
    {bh,nb:nat | bh < nb}
    {q,k:nat | q + k <= p; k <= MAPPING_CURVE_POINTS}
    {i:nat | i <= k}
    .<k-i>.
(
    b: BrushId(bh),
    sid: SettingId,
    inp: InputId,
    xs: &(@[float][p]),
    ys: &(@[float][p]),
    q: int(q),
    k: int(k),
    i: int(i),
    ba: !BrushArena(nb)
):<!wrt> void =
    if i < k then let
        val () = draw_engine_brush_set_mapping_point(b, sid, inp, i, xs[q + i], ys[q + i], ba)
    in
        apply_points(b, sid, inp, xs, ys, q, k, i + 1, ba)
    end else
        ()

fn apply_curve{c,p:pos | c <= INT_MAX; p <= INT_MAX}{bh,nb:nat | bh < nb}(
    b: BrushId(bh),
    sid: SettingId,
    inps: &(@[InputIx][c]),
    points: &(@[PointSpan(p)][c]),
    xs: &(@[float][p]),
    ys: &(@[float][p]),
    cu: natLt(c),
    ba: !BrushArena(nb)
):<!wrt> void = let
    val inp = input_at(inps[cu])
    val @(q, k) = points[cu]
    val () = draw_engine_brush_set_mapping_n(b, sid, inp, k, ba)
in
    apply_points(b, sid, inp, xs, ys, q, k, 0, ba)
end

fun apply_curves
    {c,p:pos | c <= INT_MAX; p <= INT_MAX}
    {bh,nb:nat | bh < nb}
    {cu,hi:nat | cu <= hi; hi <= c}
    .<hi-cu>.
(
    b: BrushId(bh),
    sid: SettingId,
    inps: &(@[InputIx][c]),
    points: &(@[PointSpan(p)][c]),
    xs: &(@[float][p]),
    ys: &(@[float][p]),
    cu: int(cu),
    hi: int(hi),
    ba: !BrushArena(nb)
):<!wrt> void =
    if cu < hi then let
        val () = apply_curve(b, sid, inps, points, xs, ys, cu, ba)
    in
        apply_curves(b, sid, inps, points, xs, ys, cu + 1, hi, ba)
    end else
        ()

fn apply_setting{s,c,p:pos | s <= INT_MAX; c <= INT_MAX; p <= INT_MAX}{bh,nb:nat | bh < nb}(
    b: BrushId(bh),
    sids: &(@[SettingIx][s]),
    bases: &(@[float][s]),
    curves: &(@[Span(c)][s]),
    inps: &(@[InputIx][c]),
    points: &(@[PointSpan(p)][c]),
    xs: &(@[float][p]),
    ys: &(@[float][p]),
    k: natLt(s),
    ba: !BrushArena(nb)
):<!wrt> void = let
    val sid = setting_at(sids[k])
    val @(c0, c1) = curves[k]
    val () = draw_engine_brush_set_base_value(b, sid, bases[k], ba)
in
    apply_curves(b, sid, inps, points, xs, ys, c0, c1, ba)
end

fun brush_apply_range
    {s,c,p:pos | s <= INT_MAX; c <= INT_MAX; p <= INT_MAX}
    {bh,nb:nat | bh < nb}
    {k,hi:nat | k <= hi; hi <= s}
    .<hi-k>.
(
    b: BrushId(bh),
    sids: &(@[SettingIx][s]),
    bases: &(@[float][s]),
    curves: &(@[Span(c)][s]),
    inps: &(@[InputIx][c]),
    points: &(@[PointSpan(p)][c]),
    xs: &(@[float][p]),
    ys: &(@[float][p]),
    k: int(k),
    hi: int(hi),
    ba: !BrushArena(nb)
):<!wrt> void =
    if k < hi then let
        val () = apply_setting(b, sids, bases, curves, inps, points, xs, ys, k, ba)
    in
        brush_apply_range(b, sids, bases, curves, inps, points, xs, ys, k + 1, hi, ba)
    end else
        ()

// Koleksiyon girdisi i (tipte < n): yukleme oncesi ayarlar sifirlanir (prepare_load), sonra [lo, hi) araligindaki
// ayarlar uygulanir. Tablolar cagiranin yigin dizileridir (odunc; tahsis yok).
fn brush_apply_item{n,s,c,p:pos | s <= INT_MAX; c <= INT_MAX; p <= INT_MAX}{bh,nb:nat | bh < nb}(
    b: BrushId(bh),
    i: natLt(n),
    items: &(@[Span(s)][n]),
    sids: &(@[SettingIx][s]),
    bases: &(@[float][s]),
    curves: &(@[Span(c)][s]),
    inps: &(@[InputIx][c]),
    points: &(@[PointSpan(p)][c]),
    xs: &(@[float][p]),
    ys: &(@[float][p]),
    ba: !BrushArena(nb)
):<!wrt> void = let
    val @(lo, hi) = items[i]
    val () = draw_engine_brush_prepare_load(b, ba)
in
    brush_apply_range(b, sids, bases, curves, inps, points, xs, ys, lo, hi, ba)
end

#endif
