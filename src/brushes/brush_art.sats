// src/brushes/brush_art.sats
// Firca onizleme resimlerinin vektor karsiligi (MyPaint *_prev.png -> renkli dikdortgen kumesi; uretici:
// scripts/gen_brush_art.py, veri: art_<set>.dats). Her firca: zemin rengi, <= 8 renkli palet ve <= ART_MAX dikdortgen
// (32 x 32 hucre izgarasinda). Tum islevler toplamdir (aralik disi indeks tipte yok); veri tablolari kod olarak (case)
// durur, tahsis yoktur.
staload "brushes/brush_group.sats"
staload "brushes/brush_sets.sats"

#define ART_MAX 160
#define ART_COLORS 8
// Dikdortgen kodu: renk * 2^20 + x * 2^15 + y * 2^10 + (w - 1) * 2^5 + (h - 1) (renk < 8, x/y/w-1/h-1 < 32).
typedef ArtCode = [v:nat | v < 8388608] int(v)
// Renk: 0xRRGGBB.
typedef ArtRgb = [v:nat | v < 16777216] int(v)

// Ayni islevler ham indeksle (sahne blogu firca indeksini int olarak tasir): aralik disi indeks / k icin 0 doner
// (kullanilmamasi gereken kol; sahne yalniz gorunen fircalar icin bloklari acar).
fun art_count_at{n:int}(g: BrushGroupN(n), i: int):<> natLte(ART_MAX) = "ext#art_count_at"
fun art_rect_at{n:int}(g: BrushGroupN(n), i: int, k: int):<> ArtCode = "ext#art_rect_at"
fun art_bg_at{n:int}(g: BrushGroupN(n), i: int):<> ArtRgb = "ext#art_bg_at"
fun art_color_at{n:int}(g: BrushGroupN(n), i: int, c: int):<> ArtRgb = "ext#art_color_at"

fun art_count{n:int}(g: BrushGroupN(n), i: natLt(n)):<> natLte(ART_MAX) = "ext#art_count"
fun art_rect{n:int}(g: BrushGroupN(n), i: natLt(n), k: natLt(ART_MAX)):<> ArtCode = "ext#art_rect"
fun art_bg{n:int}(g: BrushGroupN(n), i: natLt(n)):<> ArtRgb = "ext#art_bg"
fun art_color{n:int}(g: BrushGroupN(n), i: natLt(n), c: natLt(ART_COLORS)):<> ArtRgb = "ext#art_color"

fun dieterle_art_count(i: natLt(DIETERLE_N)):<> natLte(ART_MAX) = "ext#dieterle_art_count"
fun dieterle_art_rect(i: natLt(DIETERLE_N), k: natLt(ART_MAX)):<> ArtCode = "ext#dieterle_art_rect"
fun dieterle_art_bg(i: natLt(DIETERLE_N)):<> ArtRgb = "ext#dieterle_art_bg"
fun dieterle_art_color(i: natLt(DIETERLE_N), c: natLt(ART_COLORS)):<> ArtRgb = "ext#dieterle_art_color"
fun classic_art_count(i: natLt(CLASSIC_N)):<> natLte(ART_MAX) = "ext#classic_art_count"
fun classic_art_rect(i: natLt(CLASSIC_N), k: natLt(ART_MAX)):<> ArtCode = "ext#classic_art_rect"
fun classic_art_bg(i: natLt(CLASSIC_N)):<> ArtRgb = "ext#classic_art_bg"
fun classic_art_color(i: natLt(CLASSIC_N), c: natLt(ART_COLORS)):<> ArtRgb = "ext#classic_art_color"
fun deevad_art_count(i: natLt(DEEVAD_N)):<> natLte(ART_MAX) = "ext#deevad_art_count"
fun deevad_art_rect(i: natLt(DEEVAD_N), k: natLt(ART_MAX)):<> ArtCode = "ext#deevad_art_rect"
fun deevad_art_bg(i: natLt(DEEVAD_N)):<> ArtRgb = "ext#deevad_art_bg"
fun deevad_art_color(i: natLt(DEEVAD_N), c: natLt(ART_COLORS)):<> ArtRgb = "ext#deevad_art_color"
fun ramon_art_count(i: natLt(RAMON_N)):<> natLte(ART_MAX) = "ext#ramon_art_count"
fun ramon_art_rect(i: natLt(RAMON_N), k: natLt(ART_MAX)):<> ArtCode = "ext#ramon_art_rect"
fun ramon_art_bg(i: natLt(RAMON_N)):<> ArtRgb = "ext#ramon_art_bg"
fun ramon_art_color(i: natLt(RAMON_N), c: natLt(ART_COLORS)):<> ArtRgb = "ext#ramon_art_color"
fun experimental_art_count(i: natLt(EXPERIMENTAL_N)):<> natLte(ART_MAX) = "ext#experimental_art_count"
fun experimental_art_rect(i: natLt(EXPERIMENTAL_N), k: natLt(ART_MAX)):<> ArtCode = "ext#experimental_art_rect"
fun experimental_art_bg(i: natLt(EXPERIMENTAL_N)):<> ArtRgb = "ext#experimental_art_bg"
fun experimental_art_color(i: natLt(EXPERIMENTAL_N), c: natLt(ART_COLORS)):<> ArtRgb = "ext#experimental_art_color"
fun tanda_art_count(i: natLt(TANDA_N)):<> natLte(ART_MAX) = "ext#tanda_art_count"
fun tanda_art_rect(i: natLt(TANDA_N), k: natLt(ART_MAX)):<> ArtCode = "ext#tanda_art_rect"
fun tanda_art_bg(i: natLt(TANDA_N)):<> ArtRgb = "ext#tanda_art_bg"
fun tanda_art_color(i: natLt(TANDA_N), c: natLt(ART_COLORS)):<> ArtRgb = "ext#tanda_art_color"
fun kaerhon_art_count(i: natLt(KAERHON_N)):<> natLte(ART_MAX) = "ext#kaerhon_art_count"
fun kaerhon_art_rect(i: natLt(KAERHON_N), k: natLt(ART_MAX)):<> ArtCode = "ext#kaerhon_art_rect"
fun kaerhon_art_bg(i: natLt(KAERHON_N)):<> ArtRgb = "ext#kaerhon_art_bg"
fun kaerhon_art_color(i: natLt(KAERHON_N), c: natLt(ART_COLORS)):<> ArtRgb = "ext#kaerhon_art_color"
