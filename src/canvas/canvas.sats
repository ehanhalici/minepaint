// src/canvas/canvas.sats
// Canvas'in acik yuzu: tutamac (canvas/canvas_id.sats CanvasId) ve arena STATIK indekslidir. CanvasArena(n, nb) = n
// olusturulmus canvas (0 <= n <= CANVAS_CAP) ve nb fircali firca arenasi; her cv_* islemi {c | c < n} tutamac alir:
// gecersiz (henuz olusturulmamis / aralik disi) tutamac DERLENMEZ, calisma zamani "yasiyor" denetimi yoktur.
// Tuketiciler (window/events, ui/widgets, ui/sidebar_state, window/step_pure) tutamaci kabukta (World kutusu)
// olusturuldugu andaki indeksiyle tasir (app/ui.dats ui_init -> canvas_create). Gerceklemesi canvas/canvas.dats.
staload "gl/gl_io.sats"
staload "brushes/brush_group.sats"
staload "draw_engine/brush_view.sats"
staload "draw_engine/setting_id.sats"
staload "sys/screen_px.sats"
staload "canvas/canvas_id.sats"

// n canvas'li arenada gecerli tutamac (c < n).
typedef CanvasIn(n:int) = [c:nat | c < n] CanvasId(c)

// Canvas arenasi: canvas kayitlari ile katman, cizgi kuyrugu ve firca arenalarinin dogrusal sahibi (G25: surec omurlu
// global yok). Kabuk (app/ui.dats) acilista canvas_arena_new ile kurar (firca arenasini devralir), olay dongusu boyunca
// `!` ile odunc verir ve kapanista canvas_arena_free ile serbest birakir. Temsili yalniz canvas/canvas.dats'ta acik.
// Firca arenasi en az bir firca tasimalidir (canvas kayitlari tipli firca tutamaci saklar).
absvtype CanvasArena(n:int,nb:int) = ptr

fun canvas_arena_new{nb:pos}(ba: BrushArena(nb)):<!wrt> CanvasArena(0, nb) = "ext#canvas_arena_new"
fun canvas_arena_free{n,nb:int}(ca: CanvasArena(n, nb)):<!wrt> void = "ext#canvas_arena_free"

// Girdi tamsayilari (pencere boyutu, imlec konumu, fare dugmesi) burada X olayindaki haliyle alinir ve canvas'ta BIR
// kez aralik tipine ayristirilir (sys/screen_px.sats ScreenExtent / ScreenPos, canvas/view_pure.sats ButtonCode);
// tekerlek adimi [-1, 1] (sys/screen_px.sats WheelStep). Aralik disi deger olayi islemez ve cv_take_input_reject ile
// raporlanir.
fun cv_render{n,nb:int}(
    gio: !GL_IO | c: CanvasIn(n),
    canvas_w: int,
    canvas_h: int,
    ca: !CanvasArena(n, nb)
):<!exn,!ref,!wrt> void = "ext#cv_render"
fun cv_on_wheel{n,nb:int}(
    c: CanvasIn(n),
    mx: int,
    my: int,
    dy: int,
    ca: !CanvasArena(n, nb)
):<!wrt> void = "ext#cv_on_wheel"
fun cv_on_mouse_down{n,nb:int}(
    gio: !GL_IO | c: CanvasIn(n),
    mx: float,
    my: float,
    btn: int,
    is_pan: int,
    pressure: float,
    now: double,
    ca: !CanvasArena(n, nb)
):<!exn,!ref,!wrt> void = "ext#cv_on_mouse_down"
fun cv_on_mouse_move{n,nb:int}(
    gio: !GL_IO | c: CanvasIn(n),
    mx: float,
    my: float,
    btn: int,
    is_pan: int,
    pressure: float,
    now: double,
    ca: !CanvasArena(n, nb)
):<!exn,!ref,!wrt> void = "ext#cv_on_mouse_move"
fun cv_on_mouse_up{n,nb:int}(
    gio: !GL_IO | c: CanvasIn(n),
    mx: float,
    my: float,
    btn: int,
    is_pan: int,
    ca: !CanvasArena(n, nb)
):<!exn,!ref,!wrt> void = "ext#cv_on_mouse_up"
fun cv_set_brush_color{n,nb:int}(
    c: CanvasIn(n),
    r: float,
    g: float,
    b: float,
    ca: !CanvasArena(n, nb)
):<!wrt> void = "ext#cv_set_brush_color"
// Ayar kimligi tipli indekstir (draw_engine/setting_id.sats SettingIx: derleme zamaninda < 65); cagiran
// setting_ix(SettingId) ile uretir, ret yolu yoktur.
fun cv_set_brush_setting{n,nb:int}(
    c: CanvasIn(n),
    id: SettingIx,
    v: float,
    ca: !CanvasArena(n, nb)
):<!wrt> void = "ext#cv_set_brush_setting"
fun cv_apply_startup{n,nb:int}(
    c: CanvasIn(n),
    ca: !CanvasArena(n, nb)
):<!wrt> void = "ext#cv_apply_startup"
fun cv_apply_catalog_brush{n,nb:int}{m:int}(
    c: CanvasIn(n),
    g: BrushGroupN(m),
    i: natLt(m),
    ca: !CanvasArena(n, nb)
):<!wrt> void = "ext#cv_apply_catalog_brush"
fun cv_get_brush_setting{n,nb:int}(
    c: CanvasIn(n),
    id: SettingIx,
    ca: !CanvasArena(n, nb)
):<!wrt> float = "ext#cv_get_brush_setting"

// Canvas retleri VERI olarak doner (G14: canvas `LOG_IO` tutmaz; loglayan `LOG_IO` tutan kabuktur). Son cagridan beri:
//   dab_limit  : en az bir firca hareketi MAX_DABS_PER_MOTION tavaninda kesildi (canvas/dab_driver.sats).
//                Kabuk bir kez yazar: {"level":"warn","event":"dab_limit","status":"rejected",
//                "reason":"max_dabs_per_motion","fallback":"truncate_motion"}
// Okuma bayraklari temizler (her ret bir kez raporlanir). (Katman havuzu reti yoktur: katman yuvasi canvas
// indeksine sabittir, LAYER_CAP >= CANVAS_CAP derleme zamaninda; havuz dolulugu temsil edilemez.)
typedef CanvasRejects = @{
    dab_limit = bool
}

fun cv_take_rejects{n,nb:int}(ca: !CanvasArena(n, nb)):<!wrt> CanvasRejects = "ext#cv_take_rejects"
// Girdi aralik reti (ayri okuyucu): son cagridan beri en
// az bir cv_* girdisi aralik disindaydi (pencere boyutu [0, SCREEN_PX_MAX], imlec konumu [-SCREEN_PX_MAX,
// SCREEN_PX_MAX], tekerlek adimi [-1, 1], fare dugmesi [0, BUTTON_CODE_MAX]); o olay islenmedi. Okuma bayragi
// temizler. Kabuk bir kez yazar: {"level":"warn","event":"canvas_input","status":"rejected","reason":"out_of_range",
// "fallback":"skip_event"}
fun cv_take_input_reject{n,nb:int}(ca: !CanvasArena(n, nb)):<!wrt> bool = "ext#cv_take_input_reject"
