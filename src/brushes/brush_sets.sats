// src/brushes/brush_sets.sats
// Firca setlerinin giris noktalari (her set kendi .dats veri dosyasinda); yalniz catalog.dats tarafindan cagrilir.
// Firca sayisi dogal sayidir (tipte): ad/uygulama indeksi [0, sayi) araligindadir, disi tasarim ihlalidir.
// Uygulama BRUSH_LIVE kanitli fircaya yazar (catalog_apply_brush tutamaci bir kez claim eder).
staload "draw_engine/brush_view.sats"

fun dieterle_brush_count(): [n:nat] int(n) = "ext#dieterle_brush_count"
fun dieterle_brush_name(i: int): string = "ext#dieterle_brush_name"
fun dieterle_apply{b:nat | b < BRUSH_CAP}(pf: !BRUSH_LIVE(b) | b: BrushId(b), i: int, ba: !BrushArena): void = "ext#dieterle_apply"

fun classic_brush_count(): [n:nat] int(n) = "ext#classic_brush_count"
fun classic_brush_name(i: int): string = "ext#classic_brush_name"
fun classic_apply{b:nat | b < BRUSH_CAP}(pf: !BRUSH_LIVE(b) | b: BrushId(b), i: int, ba: !BrushArena): void = "ext#classic_apply"

fun deevad_brush_count(): [n:nat] int(n) = "ext#deevad_brush_count"
fun deevad_brush_name(i: int): string = "ext#deevad_brush_name"
fun deevad_apply{b:nat | b < BRUSH_CAP}(pf: !BRUSH_LIVE(b) | b: BrushId(b), i: int, ba: !BrushArena): void = "ext#deevad_apply"

fun favorites_brush_count(): [n:nat] int(n) = "ext#favorites_brush_count"
fun favorites_brush_name(i: int): string = "ext#favorites_brush_name"
fun favorites_apply{b:nat | b < BRUSH_CAP}(pf: !BRUSH_LIVE(b) | b: BrushId(b), i: int, ba: !BrushArena): void = "ext#favorites_apply"

fun ramon_brush_count(): [n:nat] int(n) = "ext#ramon_brush_count"
fun ramon_brush_name(i: int): string = "ext#ramon_brush_name"
fun ramon_apply{b:nat | b < BRUSH_CAP}(pf: !BRUSH_LIVE(b) | b: BrushId(b), i: int, ba: !BrushArena): void = "ext#ramon_apply"

fun experimental_brush_count(): [n:nat] int(n) = "ext#experimental_brush_count"
fun experimental_brush_name(i: int): string = "ext#experimental_brush_name"
fun experimental_apply{b:nat | b < BRUSH_CAP}(pf: !BRUSH_LIVE(b) | b: BrushId(b), i: int, ba: !BrushArena): void = "ext#experimental_apply"

fun tanda_brush_count(): [n:nat] int(n) = "ext#tanda_brush_count"
fun tanda_brush_name(i: int): string = "ext#tanda_brush_name"
fun tanda_apply{b:nat | b < BRUSH_CAP}(pf: !BRUSH_LIVE(b) | b: BrushId(b), i: int, ba: !BrushArena): void = "ext#tanda_apply"

fun kaerhon_brush_count(): [n:nat] int(n) = "ext#kaerhon_brush_count"
fun kaerhon_brush_name(i: int): string = "ext#kaerhon_brush_name"
fun kaerhon_apply{b:nat | b < BRUSH_CAP}(pf: !BRUSH_LIVE(b) | b: BrushId(b), i: int, ba: !BrushArena): void = "ext#kaerhon_apply"
