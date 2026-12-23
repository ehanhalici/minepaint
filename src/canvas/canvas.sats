// src/canvas/canvas.sats
// Canvas'in acik yuzu: tutamac (canvas/canvas_id.sats CanvasId) ve arena STATIK indekslidir. CanvasArena(n, nb) = n
// olusturulmus canvas (0 <= n <= CANVAS_CAP) ve nb fircali firca arenasi; her cv_* islemi {c | c < n} tutamac alir:
// gecersiz (henuz olusturulmamis / aralik disi) tutamac DERLENMEZ, calisma zamani "yasiyor" denetimi yoktur.
// Tuketiciler (window/events, ui/widgets, ui/sidebar_state, window/step_pure) tutamaci kabukta (World kutusu)
// olusturuldugu andaki indeksiyle tasir (app/ui.dats ui_init -> canvas_create). Gerceklemesi canvas/canvas.dats.
staload "gfx/gfx.sats"
staload "sys/mem_io.sats"
staload "brushes/brush_group.sats"
staload "draw_engine/brush_view.sats"
staload "draw_engine/setting_id.sats"
staload "sys/screen_px.sats"
staload "canvas/canvas_id.sats"
staload "canvas/view_pure.sats"
staload "sys/nzfloat.sats"

// Isaretci jesti: pencere (window/step_pure.dats) tus basildiginda BIR kez secer (pan: bosluk basili ya da orta tus;
// silgi: sag tus ya da kalemin silgi ucu; boya: diger gercek tus) ve o tus birakilana dek degistirmeden tasir. Canvas
// tus numarasi ya da pan bayragi gormez: basma/hareket/birakma yalniz gercek bir jestle (indeks >= 1) cagrilabilir;
// GestureNone (indeks 0) yalniz pencerenin "jest yok" durumudur ve cv_* sinirina tipte gecemez
// (tests/negative/canvas_down_no_gesture.dats). Kurucular argumansizdir (kutusuz; olay basina tahsis yok).
datatype Gesture(int) =
    | GestureNone(0)
    | GesturePan(1)
    | GesturePaint(2)
    | GestureErase(3)

typedef CanvasGesture = [g:int | g >= 1] Gesture(g)

// n canvas'li arenada gecerli tutamac (c < n).
typedef CanvasIn(n:int) = [c:nat | c < n] CanvasId(c)

// Canvas arenasi: canvas kayitlari ile katman, cizgi kuyrugu ve firca arenalarinin dogrusal sahibi (G25: surec omurlu
// global yok). Kabuk (app/ui.dats) acilista canvas_arena_new ile kurar (firca arenasini devralir), olay dongusu boyunca
// `!` ile odunc verir ve kapanista canvas_arena_free ile serbest birakir. Temsili yalniz canvas/canvas.dats'ta acik.
// Firca arenasi en az bir firca tasimalidir (canvas kayitlari tipli firca tutamaci saklar).
absvtype CanvasArena(n:int,nb:int) = ptr

fun canvas_arena_new{nb:pos}(ba: BrushArena(nb)):<!wrt> CanvasArena(0, nb) = "ext#canvas_arena_new"
fun canvas_arena_free{n,nb:int}(ca: CanvasArena(n, nb)):<!wrt> void = "ext#canvas_arena_free"

// Girdi tamsayilari (pencere boyutu, imlec konumu) burada X olayindaki haliyle alinir ve canvas'ta BIR
// kez aralik tipine ayristirilir (sys/screen_px.sats ScreenExtent / ScreenPos);
// tekerlek adimi [-1, 1] (sys/screen_px.sats WheelStep). Aralik disi deger olayi islemez ve cv_take_input_reject ile
// raporlanir.
fun cv_render{n,nb:int}(
    gio: !GFX_IO | c: CanvasIn(n),
    canvas_w: int,
    canvas_h: int,
    ca: !CanvasArena(n, nb),
    gfx: !Gfx
):<!exn,!ref,!wrt> void = "ext#cv_render"
// Ayarlanabilir konum ve arkaplan: tuval pencere icinde x = view_x'ten baslayan canvas_w x canvas_h bolgesine cizilir
// (sol dock'ta dock genisligi kadar kayar) ve arkaplan (bg_r, bg_g, bg_b) ile temizlenir. cv_render ayni cizimdir
// (view_x = 0, arkaplan 0.07 gri).
fun cv_render_at{n,nb:int}(
    gio: !GFX_IO | c: CanvasIn(n),
    view_x: int,
    canvas_w: int,
    canvas_h: int,
    bg_r: float,
    bg_g: float,
    bg_b: float,
    ca: !CanvasArena(n, nb),
    gfx: !Gfx
):<!exn,!ref,!wrt> void = "ext#cv_render_at"
fun cv_on_wheel{n,nb:int}(
    c: CanvasIn(n),
    mx: int,
    my: int,
    dy: int,
    ca: !CanvasArena(n, nb)
):<!wrt> void = "ext#cv_on_wheel"
// Kameranin kabulu: pan ve tekerlek kamerayi yalniz ONERIR; kabuk her olaydan sonra (ve kare basinda: pencere boyutu
// degisebilir) bunu cagirir. Kamera yeni bir karenin ustune geldiyse o karenin ve sekiz komsusunun henuz kurulmamis
// tile'lari icin bellek ayrilir. Ayrilamazsa kamera son kabul edilen yerine doner: kaydirma durur, cizim surer. Olaylar
// arasinda kamera hep kabul edilmis bir kameradir, vurus baska bir kamerayla hesaplanmaz.
fun cv_settle_camera{n,nb:int}(
    mio: !MEM_IO, gio: !GFX_IO | c: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    gfx: !Gfx
):<!exn,!ref,!wrt> void = "ext#cv_settle_camera"
// Isaretci olaylari: jest (CanvasGesture: pan, boya ya da silgi) pencerenin basmada sectigi ve
// birakmaya dek tuttugu degerdir; tus numarasi ya da pan bayragi yoktur. Basinc UnitF (pencerenin girdi durumundan).
fun cv_on_mouse_down{n,nb:int}(
    mio: !MEM_IO, gio: !GFX_IO | c: CanvasIn(n),
    mx: float,
    my: float,
    g: CanvasGesture,
    pressure: UnitF,
    now: double,
    ca: !CanvasArena(n, nb),
    gfx: !Gfx
):<!exn,!ref,!wrt> void = "ext#cv_on_mouse_down"
fun cv_on_mouse_move{n,nb:int}(
    mio: !MEM_IO, gio: !GFX_IO | c: CanvasIn(n),
    mx: float,
    my: float,
    g: CanvasGesture,
    pressure: UnitF,
    now: double,
    ca: !CanvasArena(n, nb),
    gfx: !Gfx
):<!exn,!ref,!wrt> void = "ext#cv_on_mouse_move"
// Bekleme tiki (zaman surucusu): vurus tutulurken (boya ya da silgi; pan degil) ve bu karede hareket yokken kabuk karede bir
// kez cagirir. Penceredeki son girdi noktasi (ayni dunya konumu, son basinc) `now` zamaniyla yeniden normal vurus yoluna
// itilir; yumusatilmis firca (SMOOTH) gercek zamanda imlece yaklasir ve spline penceresindeki tutulu noktalar bosalir.
// `now` vurus zaman tabanindadir (cv_on_mouse_down'a verilen X olay zamani ile ayni taban). Vurus yoksa (pencere bos: pan,
// birakilmis, hic basilmamis) islemsizdir.
fun cv_stroke_tick{n,nb:int}(
    mio: !MEM_IO, gio: !GFX_IO | c: CanvasIn(n),
    now: double,
    ca: !CanvasArena(n, nb),
    gfx: !Gfx
):<!exn,!ref,!wrt> void = "ext#cv_stroke_tick"
fun cv_on_mouse_up{n,nb:int}(
    mio: !MEM_IO, gio: !GFX_IO | c: CanvasIn(n),
    mx: float,
    my: float,
    g: CanvasGesture,
    now: double,
    ca: !CanvasArena(n, nb),
    gfx: !Gfx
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

// Geri al / yinele gecmisi (canvas/history_pure.sats defteri + gfx havuzu). Gecmis TEK ve duzdur (vurus = kayit, en cok
// HIST_CAP kayit, havuz PATCH_CAP yama); tutamac yalniz arenaya erisim sozlesmesidir. Havuzun pikselleri cizim ara
// katmanindadir (gfx/gfx.sats gfx_undo_grow); parca parca buyur, bellek gelmezse halka eldeki parcalarda basa sarar.
// Son vurusu geri al / yinele: her yamada tile bloku ile atlas yuvasi takas edilir (takas kendi tersidir). Geri alinacak
// ya da yinelenecek kayit yoksa (ya da vurus aciksa: yama alinmis) islemsizdir.
fun cv_undo{n,nb:int}(
    gio: !GFX_IO | c: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    gfx: !Gfx
):<!exn,!ref,!wrt> void = "ext#cv_undo"
fun cv_redo{n,nb:int}(
    gio: !GFX_IO | c: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    gfx: !Gfx
):<!exn,!ref,!wrt> void = "ext#cv_redo"
// Gecmis tasma reti (ayri okuyucu): son cagridan beri en az bir vurus havuza sigmadi (tek vurusun degistirdigi 64x64
// blok sayisi eldeki yuvalari, en cok PATCH_CAP'i asti); vurus geri alinamaz ve gecmisin tamami silindi. Okuma bayragi temizler. Kabuk bir kez
// yazar: {"level":"warn","event":"history_overflow","status":"rejected","reason":"stroke_exceeds_patch_pool",
// "fallback":"clear_history"}
fun cv_take_history_overflow{n,nb:int}(
    ca: !CanvasArena(n, nb)
):<!wrt> bool = "ext#cv_take_history_overflow"
// Bellek reti (ayri okuyucu): son cagridan beri kamera, gittigi yere bellek ayrilamadigi icin geri alindi. Bir tikaniklik
// (kamera yeni bir kareye gecene dek) bir kez bildirilir. Okuma bayragi temizler. Kabuk bir kez yazar:
// {"level":"warn","event":"canvas_memory","status":"failed","reason":"tile_reserve","fallback":"hold_camera"}
fun cv_take_memory_short{n,nb:int}(ca: !CanvasArena(n, nb)):<!wrt> bool = "ext#cv_take_memory_short"
