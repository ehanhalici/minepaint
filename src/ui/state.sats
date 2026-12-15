// src/ui/state.sats
// Arayuz durumunun deger kuruculari ve sinir donusumleri (gerceklemesi ui/state.dats): secim, renk ornegi secimi,
// surukleme, ret kaydi ve kayitli secim kodlari. Acik yuz (eskiden ui/state.dats icinde `extern` bildirimleriydi ve
// tuketiciler .dats'i staload ediyordu).
staload "ui/slider_id.sats"
staload "ui/widget_drag.sats"
staload "brushes/brush_group.sats"
staload "ui/ui.sats"

fun sel_none():<> Selection = "ext#sel_none"

fun sel_at{k:nat}(k: int(k)):<> Selection = "ext#sel_at"

// Firca secimi grubuyla (ui.sats BrushSel): kurucu indeksin grubun sayisinin altinda oldugunu ister.
fun brush_sel_none():<> BrushSel = "ext#brush_sel_none"
fun brush_sel_at{n:nat | n <= 36}{k:nat | k < n}(g: BrushGroupN(n), k: int(k)):<> BrushSel = "ext#brush_sel_at"
// Kayitli kod (selection_code bicimi: ~1 secim yok, [0, n) secim) g grubunda: baska her kod @(false, secim yok).
fun brush_sel_of_code{n:nat | n <= 36}(g: BrushGroupN(n), code: int):<> @(bool, BrushSel) = "ext#brush_sel_of_code"
// Gorunen sekme g'nin i. karosu secili mi: secim var, grubu g ve indeksi i.
fun brush_sel_shows{n:int}(s: BrushSel, g: BrushGroupN(n), i: int):<> bool = "ext#brush_sel_shows"
// Kayitli kod: ~1 secim yok, aksi indeks.
fun brush_sel_code(s: BrushSel):<> [r:int | r >= ~1] int(r) = "ext#brush_sel_code"

fun swatch_sel_none():<> SwatchSel = "ext#swatch_sel_none"

fun swatch_sel_at{k:nat | k < 12}(k: int(k)):<> SwatchSel = "ext#swatch_sel_at"

fun drag_none():<> WidgetDrag = "ext#drag_none"

fun drag_hue():<> WidgetDrag = "ext#drag_hue"

fun drag_sv():<> WidgetDrag = "ext#drag_sv"
fun drag_bg_hue():<> WidgetDrag = "ext#drag_bg_hue"
fun drag_bg_sv():<> WidgetDrag = "ext#drag_bg_sv"

fun drag_slider(s: SliderId):<> WidgetDrag = "ext#drag_slider"

fun ui_rejects_none():<> UiRejects = "ext#ui_rejects_none"

fun selection_of_code(code: int, limit: int):<> @(bool, Selection) = "ext#selection_of_code"

fun swatch_selection_of_code(code: int):<> @(bool, SwatchSel) = "ext#swatch_selection_of_code"

fun selection_code(s: Selection):<> [r:int | r >= ~1] int(r) = "ext#selection_code"

fun selection_is_at(s: Selection, i: int):<> bool = "ext#selection_is_at"

// HSV <-> RGB (draw_engine/color.sats donusumlerinin etiketli kayit yuzu). rgb_hsv tonu [0, 1)'e indirger (F9:
// motorun rgb_to_hsv'si yuvarlamayla 1.0 verebilir; 1.0 ile 0 ayni tondur ve kaydet/yukle sonrasi imlec sicramasin).
fun hsv_rgb(c: Hsv):<> Rgb = "ext#ui_hsv_rgb"
fun rgb_hsv(c: Rgb):<> Hsv = "ext#ui_rgb_hsv"

// Arkaplan rengi <-> 24 bitlik hex (0xRRGGBB): bayt = en yakin tamsayi (x * 255 + 0.5, [0, 255]'e doyurulur).
fun hex_of_rgb(r: float, g: float, b: float):<> HexVal = "ext#ui_hex_of_rgb"
fun rgb_of_hex(v: HexVal):<> @(float, float, float) = "ext#ui_rgb_of_hex"
