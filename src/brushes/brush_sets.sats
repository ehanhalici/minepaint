// src/brushes/brush_sets.sats
// Firca setlerinin giris noktalari (her set kendi .dats veri dosyasinda); yalniz catalog.dats tarafindan cagrilir.
// Firca sayisi tipte sabittir (X_N): ad/uygulama indeksi tipte [0, X_N) araligindadir, catalog.dats disaridan gelen
// int'i bir kez ix_try ile ayristirir (tipli ret). Uygulama tipli tutamacli (b < n) fircaya yazar. favorites bos settir (FAVORITES_N = 0): adi ve uygulamasi yoktur, katalog o grupta
// her indeksi reddeder.
staload "draw_engine/brush_view.sats"

#define DIETERLE_N 19
#define CLASSIC_N 35
#define DEEVAD_N 36
#define RAMON_N 28
#define EXPERIMENTAL_N 23
#define TANDA_N 35
#define KAERHON_N 20
#define FAVORITES_N 0

fun dieterle_brush_count():<> int(DIETERLE_N) = "ext#dieterle_brush_count"
fun dieterle_brush_name(i: natLt(DIETERLE_N)):<> string = "ext#dieterle_brush_name"
fun dieterle_apply{b,n:nat | b < n}(
    b: BrushId(b),
    i: natLt(DIETERLE_N),
    ba: !BrushArena(n)
):<!wrt> void = "ext#dieterle_apply"

fun classic_brush_count():<> int(CLASSIC_N) = "ext#classic_brush_count"
fun classic_brush_name(i: natLt(CLASSIC_N)):<> string = "ext#classic_brush_name"
fun classic_apply{b,n:nat | b < n}(
    b: BrushId(b),
    i: natLt(CLASSIC_N),
    ba: !BrushArena(n)
):<!wrt> void = "ext#classic_apply"

fun deevad_brush_count():<> int(DEEVAD_N) = "ext#deevad_brush_count"
fun deevad_brush_name(i: natLt(DEEVAD_N)):<> string = "ext#deevad_brush_name"
fun deevad_apply{b,n:nat | b < n}(
    b: BrushId(b),
    i: natLt(DEEVAD_N),
    ba: !BrushArena(n)
):<!wrt> void = "ext#deevad_apply"

fun ramon_brush_count():<> int(RAMON_N) = "ext#ramon_brush_count"
fun ramon_brush_name(i: natLt(RAMON_N)):<> string = "ext#ramon_brush_name"
fun ramon_apply{b,n:nat | b < n}(
    b: BrushId(b),
    i: natLt(RAMON_N),
    ba: !BrushArena(n)
):<!wrt> void = "ext#ramon_apply"

fun experimental_brush_count():<> int(EXPERIMENTAL_N) = "ext#experimental_brush_count"
fun experimental_brush_name(i: natLt(EXPERIMENTAL_N)):<> string = "ext#experimental_brush_name"
fun experimental_apply{b,n:nat | b < n}(
    b: BrushId(b),
    i: natLt(EXPERIMENTAL_N),
    ba: !BrushArena(n)
):<!wrt> void = "ext#experimental_apply"

fun tanda_brush_count():<> int(TANDA_N) = "ext#tanda_brush_count"
fun tanda_brush_name(i: natLt(TANDA_N)):<> string = "ext#tanda_brush_name"
fun tanda_apply{b,n:nat | b < n}(
    b: BrushId(b),
    i: natLt(TANDA_N),
    ba: !BrushArena(n)
):<!wrt> void = "ext#tanda_apply"

fun kaerhon_brush_count():<> int(KAERHON_N) = "ext#kaerhon_brush_count"
fun kaerhon_brush_name(i: natLt(KAERHON_N)):<> string = "ext#kaerhon_brush_name"
fun kaerhon_apply{b,n:nat | b < n}(
    b: BrushId(b),
    i: natLt(KAERHON_N),
    ba: !BrushArena(n)
):<!wrt> void = "ext#kaerhon_apply"

fun favorites_brush_count():<> int(FAVORITES_N) = "ext#favorites_brush_count"
