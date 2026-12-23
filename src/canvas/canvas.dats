// src/canvas/canvas.dats
// Canvas kayitlari dogrusal bir arenadadir (CanvasArena; kabuk acilista kurar, kapanista birakir). Bu dosya arenanin
// sahibidir (assume, kanit uretimi) ve CIZIM KABUGUDUR (M008): `!GFX_IO` tutan fonksiyonlar yalniz cizim ara
// katmanini (gfx/gfx.sats) ve vurus kuyrugunu sirayla cagirir. Kamera/girdi hesabi (ekran -> dunya, gorunen dikdortgen, yakinlastirma, pan, etkin
// basinc, sure, olay yonu) saftir: canvas/view_pure.dats; vurus penceresi: canvas/stroke_pure.dats.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/ret.sats"
staload "gfx/draw_cmd.sats"
staload "gfx/gfx.sats"
staload "sys/mem_io.sats"

#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "draw_engine/color.sats"
staload "canvas/stroke_queue.sats"
staload "canvas/layer_view.sats"
staload "canvas/tile_pure.sats"
staload "canvas/view_pure.sats"
staload "canvas/stroke_pure.sats"
staload "canvas/dab_pure.sats"
staload "canvas/history_pure.sats"
staload "canvas/past.sats"
staload "canvas/canvas_id.sats"
staload "canvas/canvas.sats"
staload "canvas/canvas_view.sats"
staload "canvas/layer_box.sats"
staload "draw_engine/brush_view.sats"
staload "brushes/brush_group.sats"
staload "brushes/catalog.sats"
staload "draw_engine/setting_id.sats"
staload "canvas/surface_target.sats"
staload "sys/screen_px.sats"
staload "sys/nzfloat.sats"
staload "sys/units.sats"

// Canvas tutamacinin temsili (canvas/canvas_id.sats): statik indeksi tasiyan int. Yalniz bu dosyada acik.
// DEGISMEZ: CanvasId(c) degeri c'dir ve yalniz canvas_create uretir (c = o anki canvas sayisi).
// INDIRGENEMEZ: gecerlilik (c < n, CanvasArena(n, nb)) statik indekstedir ve tutamac duz bir int(c) olsa da gecerli olurdu; assume'un
// korudugu sey KOKENDIR: tutamac tamsayidan ya da kayittan uydurulamaz, baska turdeki tutamac yerine verilemez,
// uzerinde tamsayi islemi yapilamaz (tests/negative/handle_*). Saydam bir tip (int, kayit sarmalayici, fantom indeks)
// her ice alana kurucuyu acardi; ATS'te kurucusu gizli tip yalniz abstype + assume ile kurulur.
assume CanvasId(c:int) = int(c)

// Canvas kaydi: firca tutamaci tipte yasayan fircadir (b < nb, nb = arenanin firca sayisi; canvas_create'in tipi).
// Katman yuvasi canvas indeksinin kendisidir (layer_of); layer_ready katmanin ilk cizimde
// etkinlestigini tasir (eski tembel katman olusturma ani: ondan once dab cizilmez).
typedef canvas_state_record(nb:int) = @{
    brush = BrushIx(nb),
    mode = DrawMode,
    layer_ready = bool,
    cam_x = float,
    cam_y = float,
    zoom = PosF,
    last_mouse_x = float,
    last_mouse_y = float,
    last_time = double,
    win = StrokeWindow,
    hold = CamHold
}

// Katman yuvalari canvas yuvalarini kapsar: yuva c canvas c'nindir (layer_of), havuz dolulugu temsil edilemez.
prfn canvas_layers_fit(): [CANVAS_CAP <= LAYER_CAP] void = ()

typedef CIx = Ix(CANVAS_CAP)

// Katman yuvasi = canvas tutamaci (canvas_layers_fit: CANVAS_CAP <= LAYER_CAP).
fn layer_of(h: CIx):<> LayerSlot = h

fn tgt_of{nb:int}(h: CIx, s: canvas_state_record(nb)):<> MpTarget =
    @{layer = layer_of(h), ready = s.layer_ready, mode = s.mode}

// Yeni (ya da henuz olusturulmamis yuvadaki) canvas kaydi.
fn fresh_record{nb:int}(brush: BrushIx(nb)):<> canvas_state_record(nb) =
    @{
        brush = brush,
        mode = DrawPaint(),
        layer_ready = false,
        cam_x = 0.0f,
        cam_y = 0.0f,
        zoom = posf_lit(FL_1()),
        last_mouse_x = 0.0f,
        last_mouse_y = 0.0f,
        last_time = 0.0,
        win = stroke_window_empty(),
        hold = hold_first(@{cam_x = 0.0f, cam_y = 0.0f, zoom = posf_lit(FL_1())})
    }

// Canvas arenasi (G25: surec omurlu global yok): canvas kayitlari ve alt arenalarin (katman, firca) dogrusal sahibi;
// vurus penceresi her canvas kaydinda duz bir kayittir. g_dab_limit / g_input_range raporlanmamis retlerdir
// (cv_take_rejects / cv_take_input_reject); g_hist_overflow ve g_mem_short da raporlanmamis retlerdir
// (cv_take_history_overflow, cv_take_memory_short).
// g_past geri al / yinele gecmisidir (canvas/past.sats: defter ve pikselleri; parca
// parca buyur). g_count = n olusturulan canvas sayisidir ve kutunun statik indeksidir
// (0 <= n <= CANVAS_CAP): canvas'lar yok edilmez, yuvalar sirayla verilir, yani tutamac c yasiyor <=> c < n ve bu
// olgu tutamacin tipindedir (CanvasIn(n)). CanvasBox(n, nb) CanvasArena(n, nb)'nin (canvas.sats) temsilidir;
// disarida soyuttur. nb (firca sayisi) arena omru boyunca sabittir (canvas arenasi firca olusturmaz) ve kayitlardaki
// firca tutamaclari ona gore tiplidir.
vtypedef CanvasRec(n:int,nb:int) = @{
    g_canvas = arrayptr(canvas_state_record(nb), CANVAS_CAP),
    g_count = int(n),
    g_layers = LayerArena,
    g_brushes = BrushArena(nb),
    g_dab_limit = DabLimit,
    g_input_range = bool,
    g_past = Past,
    g_hist_overflow = bool,
    g_mem_short = bool
}

datavtype CanvasBox(int,int) =
    | {n,nb:nat | n <= CANVAS_CAP; nb >= 1} CANVAS_BOX(n, nb) of (CanvasRec(n, nb))

// DEGISMEZ: g_canvas[c] (c < n) canvas_create ile kurulmus kayittir; katman arenasinin yuvasi c bu canvas'indir;
// g_brushes kayitlardaki firca tutamaclarinin arenasidir (nb sabit). Alanlarin tipi bu iliskileri tasimaz.
// INDIRGENEMEZ: saydam bir datavtype kurucusunu (CANVAS_BOX) her ice alana acardi; alanlari disarida uretilebilir
// (arrayptr, int, BrushArena) oldugundan baska bir modul n'yi kurulmamis kayitlarla (ya da baska bir katman
// arenasiyla) eslestirip CanvasArena(n, nb) uydurabilirdi ve statik "c < n => kurulmus" olgusu anlamini yitirirdi.
assume CanvasArena(n:int,nb:int) = CanvasBox(n, nb)

// Henuz olusturulmamis yuvalar arenanin ilk fircasiyla doldurulur (okunmazlar: c < n disindaki tutamac derlenmez).
implement canvas_arena_new{n}(ba) = let
    val b0 = brush_first(ba)
in
    CANVAS_BOX(@{
        g_canvas = arrayptr_make_elt<canvas_state_record(n)>(i2sz(CANVAS_CAP), fresh_record{n}(b0)),
        g_count = 0,
        g_layers = layer_arena_new(),
        g_brushes = ba,
        g_dab_limit = WithinLimit(),
        g_input_range = false,
        g_past = past_new(),
        g_hist_overflow = false,
        g_mem_short = false
    })
end

// Kapanis: canvas'lar ve fircalar hala "yasiyor" olabilir (cikista tek tek yok edilmez); arena tuketildigi icin
// tutamaclar bir daha kullanilamaz. Pikselleri cizim ara katmani birakir (gfx_free).
implement canvas_arena_free(ca) = let
    val+ ~CANVAS_BOX(cs) = ca
    val () = arrayptr_free(cs.g_canvas)
    val () = layer_arena_free(cs.g_layers)
    val () = past_free(cs.g_past)
in
    brush_arena_free(cs.g_brushes)
end

// Canvas kaydina erisim tipli indeksle (CIx) yapilir: cv_* tutamaci c < n <= CANVAS_CAP tasir (CanvasIn(n), kutunun
// indeksi); calisma zamani "yasiyor" denetimi ve "olu tutamacta bos kayit / etkisiz yazma" dali yoktur.
fn cget{n,nb:int}(c: CIx, cs: &CanvasRec(n, nb)):<> canvas_state_record(nb) =
    arrayptr_get_at(cs.g_canvas, c)

fn cput{n,nb:int}(c: CIx, v: canvas_state_record(nb), cs: &CanvasRec(n, nb)):<!wrt> void =
    arrayptr_set_at(cs.g_canvas, c, v)

// Kaydin kopyasi, tek alan grubu degisir (digerleri aynen).
fn with_win{nb:int}(s: canvas_state_record(nb), w: StrokeWindow):<> canvas_state_record(nb) = @{
    brush = s.brush, mode = s.mode, layer_ready = s.layer_ready, cam_x = s.cam_x, cam_y = s.cam_y, zoom = s.zoom,
    last_mouse_x = s.last_mouse_x, last_mouse_y = s.last_mouse_y, last_time = s.last_time, win = w, hold = s.hold
}

fn with_cam{nb:int}(s: canvas_state_record(nb), cx: float, cy: float, z: PosF):<> canvas_state_record(nb) = @{
    brush = s.brush, mode = s.mode, layer_ready = s.layer_ready, cam_x = cx, cam_y = cy, zoom = z,
    last_mouse_x = s.last_mouse_x, last_mouse_y = s.last_mouse_y, last_time = s.last_time, win = s.win, hold = s.hold
}

fn with_mouse{nb:int}(s: canvas_state_record(nb), mx: float, my: float):<> canvas_state_record(nb) = @{
    brush = s.brush, mode = s.mode, layer_ready = s.layer_ready, cam_x = s.cam_x, cam_y = s.cam_y, zoom = s.zoom,
    last_mouse_x = mx, last_mouse_y = my, last_time = s.last_time, win = s.win, hold = s.hold
}

fn with_hold{nb:int}(s: canvas_state_record(nb), p: CamHold):<> canvas_state_record(nb) = @{
    brush = s.brush, mode = s.mode, layer_ready = s.layer_ready, cam_x = s.cam_x, cam_y = s.cam_y, zoom = s.zoom,
    last_mouse_x = s.last_mouse_x, last_mouse_y = s.last_mouse_y, last_time = s.last_time, win = s.win, hold = p
}

// --- Render Yardımcıları (SLAP, SRP) ---
// Katman ilk cizimde etkinlesir (eski tembel olusturma ani). Yuva sabittir: olusturma adimi ve havuz reddi yoktur.
fn ensure_layer{n,nb:int}(h: CIx, cs: &CanvasRec(n, nb)):<!wrt> void = let
    val s = cget(h, cs)
in
    if not(s.layer_ready) then
        cput(h, @{
            brush = s.brush, mode = s.mode, layer_ready = true, cam_x = s.cam_x, cam_y = s.cam_y, zoom = s.zoom,
            last_mouse_x = s.last_mouse_x, last_mouse_y = s.last_mouse_y, last_time = s.last_time, win = s.win, hold = s.hold
        }, cs)
end

fn draw_layer_content{n,nb:int}(
    gio: !GFX_IO | h: CIx,
    v: CanvasView,
    cs: &CanvasRec(n, nb),
    gfx: !Gfx
):<!exn,!ref,!wrt> void = let
    val () = ensure_layer(h, cs)
in
    layer_draw_tiles(
        gio | BlendPremulOnto(),
        layer_of(h),
        view_rect(v.cam_x, v.cam_y, v.zoom, v.w, v.h),
        v,
        cs.g_layers,
        gfx
    )
end

// Aralik disi girdi (pencere boyutu, imlec konumu, fare dugmesi) olayi islemez; ret arenada biriktirilir ve
// cv_take_rejects ile bir kez raporlanir (canvas.sats CanvasRejects.input_range).
fn note_input_reject{n,nb:int}(cs: &CanvasRec(n, nb)):<!wrt> void = cs.g_input_range := true

// --- Çizim Render Fonksiyonu ---
fn render_canvas{n,nb:int}(
    gio: !GFX_IO | h: CIx,
    vx: ScreenExtent,
    bg_r: float,
    bg_g: float,
    bg_b: float,
    canvas_w: ScreenExtent,
    canvas_h: ScreenExtent,
    cs: &CanvasRec(n, nb),
    gfx: !Gfx
):<!exn,!ref,!wrt> void = let
    val s = cget(h, cs)
    val v = @{
        vx = vx, w = canvas_w, h = canvas_h, cam_x = s.cam_x, cam_y = s.cam_y, zoom = s.zoom,
        bg_r = bg_r, bg_g = bg_g, bg_b = bg_b
    }: CanvasView
    // Odak bu boyuta gore hesaplanir (cv_settle_camera).
    val () = cput(h, with_hold{nb}(s, hold_view(s.hold, canvas_w, canvas_h)), cs)
    val () = gfx_canvas_begin(gio | v, gfx)
    val () = draw_layer_content(gio | h, v, cs, gfx)
in
    gfx_canvas_end(gio | gfx)
end

// Pencere boyutu cv_* sinirinda BIR kez ScreenExtent'e ayristirilir; aralik disi boyutta canvas cizilmez (tipli ret).
implement cv_render_at(gio | h, view_x, canvas_w, canvas_h, bg_r, bg_g, bg_b, ca, gfx) = let
    val+ @CANVAS_BOX(cs) = ca
    val @(ok_x, vx) = screen_extent_try(view_x)
    val @(ok_w, w) = screen_extent_try(canvas_w)
    val @(ok_h, hh) = screen_extent_try(canvas_h)
    val r =
        if ret_both(ret_both(ok_x, ok_w), ok_h) then
            render_canvas(gio | h, vx, bg_r, bg_g, bg_b, w, hh, cs, gfx)
        else
            note_input_reject(cs)
    prval () = fold@(ca)
in
    r
end

implement cv_render(gio | h, canvas_w, canvas_h, ca, gfx) =
    cv_render_at(gio | h, 0, canvas_w, canvas_h, 0.07f, 0.07f, 0.07f, ca, gfx)

// --- Fare Tekerlegi Zoom (hesap saf: view_pure.dats wheel_camera) ---
fn wheel_zoom_at{n,nb:int}(
    h: CIx,
    mx: ScreenPos,
    my: ScreenPos,
    dy: WheelStep,
    cs: &CanvasRec(n, nb)
):<!wrt> void = let
    val s = cget(h, cs)
    val cam = wheel_camera(s.cam_x, s.cam_y, s.zoom, mx, my, dy)
in
    cput(h, with_cam{nb}(s, cam.cam_x, cam.cam_y, cam.zoom), cs)
end

// Imlec konumu ve tekerlek adimi cv_* sinirinda BIR kez ScreenPos / WheelStep'e ayristirilir; aralik disinda
// yakinlastirma yapilmaz (tipli ret).
implement cv_on_wheel(h, mx, my, dy, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val @(ok_x, x) = screen_pos_try(mx)
    val @(ok_y, y) = screen_pos_try(my)
    val @(ok_d, d) = wheel_step_try(dy)
    val r =
        if ok_x && ok_y && ok_d then
            wheel_zoom_at(h, x, y, d, cs)
        else
            note_input_reject(cs)
    prval () = fold@(ca)
in
    r
end

// --- Kameranin kabulu ---
fn camera_of{nb:int}(s: canvas_state_record(nb)):<> Camera = @{cam_x = s.cam_x, cam_y = s.cam_y, zoom = s.zoom}

// Ret: kamera son duraga doner; ilk rette bir kez bildirilir.
fn refuse_camera{n,nb:int}(h: CIx, cs: &CanvasRec(n, nb)):<!wrt> void = let
    val s = cget(h, cs)
    val c = s.hold.cam
    val () = if s.hold.told then () else cs.g_mem_short := true
in
    cput(h, with_hold{nb}(with_cam{nb}(s, c.cam_x, c.cam_y, c.zoom), hold_refuse(s.hold)), cs)
end

fn settle_camera{n,nb:int}(
    mio: !MEM_IO, gio: !GFX_IO | h: CIx,
    cs: &CanvasRec(n, nb),
    gfx: !Gfx
):<!exn,!ref,!wrt> void = let
    val s = cget(h, cs)
    val f = view_focus(canvas_index(h), camera_of{nb}(s), s.hold.vw, s.hold.vh)
in
    case+ layer_focus(mio, gio | f, cs.g_layers, gfx) of
    | FocusKept() => cput(h, with_hold{nb}(s, hold_slide(s.hold, camera_of{nb}(s))), cs)
    | FocusMoved() => cput(h, with_hold{nb}(s, hold_accept(s.hold, camera_of{nb}(s))), cs)
    | FocusRefused() => refuse_camera(h, cs)
end

implement cv_settle_camera(mio, gio | h, ca, gfx) = let
    val+ @CANVAS_BOX(cs) = ca
    val () = settle_camera(mio, gio | h, cs, gfx)
    prval () = fold@(ca)
in
    ()
end

// --- Pan ve Çizim Ayrımı (Flag Arguments Yasağı Çözümü) ---
fn canvas_start_pan{n,nb:int}(h: CIx, mx: float, my: float, cs: &CanvasRec(n, nb)):<!wrt> void = let
    val s = cget(h, cs)
in
    cput(h, with_mouse{nb}(s, mx, my), cs)
end

// Vurus tavani retlerini arenada biriktirir (cv_take_rejects bir kez raporlar).
fn note_limit{n,nb:int}(lim: DabLimit, cs: &CanvasRec(n, nb)):<!wrt> void =
    cs.g_dab_limit := limit_join(cs.g_dab_limit, lim)

// Gecmis tasmasi (tek vurus havuza sigmadi) arenada biriktirilir (cv_take_history_overflow bir kez raporlar).
fn note_history_overflow{n,nb:int}(cs: &CanvasRec(n, nb)):<!wrt> void = cs.g_hist_overflow := true

// Vurus kaydi gecmise islenir (hist_commit); tasma ret verisidir (G14: canvas log yazmaz).
fn commit_history{n,nb:int}(cs: &CanvasRec(n, nb)):<!wrt> void = let
    val+ @PAST(h, _) = cs.g_past
    val r = hist_commit(h)
    prval () = fold@(cs.g_past)
in
    case+ r of
    | CommitNone() => ()
    | CommitEntry() => ()
    | CommitOverflow() => note_history_overflow(cs)
end

fn begin_history{n,nb:int}(cs: &CanvasRec(n, nb)):<!wrt> void = let
    val+ @PAST(h, _) = cs.g_past
    val () = hist_begin(h)
    prval () = fold@(cs.g_past)
in
    ()
end

fn canvas_start_stroke{n,nb:int}(
    mio: !MEM_IO, gio: !GFX_IO | h: CIx,
    mx: float,
    my: float,
    mode: DrawMode,
    pressure: UnitF,
    now: double,
    cs: &CanvasRec(n, nb),
    gfx: !Gfx
):<!exn,!ref,!wrt> void = let
    val s = cget(h, cs)
    val inp = stroke_input(mx, my, pressure, s.cam_x, s.cam_y, s.zoom)
    // Birakilmadan yeniden basilirsa acik vurus once kayda gecer (cizilmis pikseller geri alinabilir kalir; yama
    // almamissa CommitNone). Sonra gecmis vurusu ilk dab'dan (teleport dahil) ONCE acilir.
    val () = commit_history(cs)
    val () = begin_history(cs)
    val () = note_limit(
        stroke_queue_teleport{nb}(
            mio, gio | tgt_of{nb}(h, s),
            s.brush,
            inp.wx,
            inp.wy,
            cs.g_brushes,
            cs.g_layers,
            cs.g_past,
            gfx
        ),
        cs
    )
in
    cput(h, @{
        brush = s.brush, mode = mode, layer_ready = s.layer_ready, cam_x = s.cam_x, cam_y = s.cam_y,
        zoom = s.zoom, last_mouse_x = s.last_mouse_x, last_mouse_y = s.last_mouse_y, last_time = now,
        win = stroke_window_start(inp), hold = s.hold
    }, cs)
end

// Jest siniflamasi (canvas.sats Gesture): pan mi (true kolunda indeks 1), degilse vurus kipi (boya / silgi).
fn gesture_is_pan{g:int | g >= 1}(g: Gesture(g)):<> bool(g == 1) =
    case+ g of
    | GesturePan() => true
    | GesturePaint() => false
    | GestureErase() => false

fn stroke_mode{g:int | g >= 2}(g: Gesture(g)):<> DrawMode =
    case+ g of
    | GesturePaint() => DrawPaint()
    | GestureErase() => DrawErase()

// Jest pencerede basmada secilmistir (canvas/canvas.sats CanvasGesture): pan ya da vurus baslangici (kip jestten).
fn mouse_down_at{n,nb:int}(
    mio: !MEM_IO, gio: !GFX_IO | h: CIx,
    mx: float,
    my: float,
    g: CanvasGesture,
    pressure: UnitF,
    now: double,
    cs: &CanvasRec(n, nb),
    gfx: !Gfx
):<!exn,!ref,!wrt> void =
    if gesture_is_pan(g) then
        canvas_start_pan(h, mx, my, cs)
    else
        canvas_start_stroke(mio, gio | h, mx, my, stroke_mode(g), pressure, now, cs, gfx)

implement cv_on_mouse_down(mio, gio | h, mx, my, g, pressure, now, ca, gfx) = let
    val+ @CANVAS_BOX(cs) = ca
    val r = mouse_down_at(mio, gio | h, mx, my, g, pressure, now, cs, gfx)
    prval () = fold@(ca)
in
    r
end

fn canvas_drag_pan{n,nb:int}(h: CIx, mx: float, my: float, cs: &CanvasRec(n, nb)):<!wrt> void = let
    val s = cget(h, cs)
    val cam = with_cam{nb}(s, pan_cam(s.cam_x, mx, s.last_mouse_x), pan_cam(s.cam_y, my, s.last_mouse_y), s.zoom)
in
    cput(h, with_mouse{nb}(cam, mx, my), cs)
end

// Pencere ve dab tavani sonucu canvas durumuna yazilir (hareket ve bekleme tiki ortak).
fn canvas_commit_step{n,nb:int}(
    h: CIx,
    w2: StrokeWindow,
    lim: DabLimit,
    cs: &CanvasRec(n, nb)
):<!wrt> void = let
    val s = cget(h, cs)
    val () = note_limit(lim, cs)
in
    cput(h, with_win{nb}(s, w2), cs)
end

// Nokta vurus yoluna itilir: pencere ilerler, hazir segment fircaya verilir. `step`: hareket StepReal, bekleme tiki
// StepSynthetic (zaman dab'i yok; stroke_queue_push).
fn canvas_push_point{n,nb:int}(
    mio: !MEM_IO, gio: !GFX_IO | h: CIx,
    pt: StrokePoint,
    step: StepTime,
    cs: &CanvasRec(n, nb),
    gfx: !Gfx
):<!exn,!ref,!wrt> void = let
    val s = cget(h, cs)
    val @(w2, lim) = stroke_queue_push{nb}(
        mio, gio | tgt_of{nb}(h, s),
        s.brush,
        nzf_val(s.zoom),
        s.win,
        pt,
        step,
        cs.g_brushes,
        cs.g_layers,
        cs.g_past,
        gfx
    )
in
    canvas_commit_step(h, w2, lim, cs)
end

fn canvas_drag_stroke{n,nb:int}(
    mio: !MEM_IO, gio: !GFX_IO | h: CIx,
    mx: float,
    my: float,
    pressure: UnitF,
    now: double,
    cs: &CanvasRec(n, nb),
    gfx: !Gfx
):<!exn,!ref,!wrt> void = let
    val s = cget(h, cs)
    val pt = stroke_point(
        stroke_input(mx, my, pressure, s.cam_x, s.cam_y, s.zoom),
        stroke_elapsed(now, s.last_time)
    )
in
    canvas_push_point(mio, gio | h, pt, StepReal(), cs, gfx)
end

// Bekleme tiki: penceredeki son nokta yeni zamanla yeniden itilir; pencere bossa (vurus yok, pan) islemsiz.
fn canvas_tick_stroke{n,nb:int}(
    mio: !MEM_IO, gio: !GFX_IO | h: CIx,
    now: double,
    cs: &CanvasRec(n, nb),
    gfx: !Gfx
):<!exn,!ref,!wrt> void = let
    val s = cget(h, cs)
    val @(live, pt) = stroke_hold_point(s.win, stroke_elapsed(now, s.last_time))
in
    if live then
        canvas_push_point(mio, gio | h, pt, StepSynthetic(), cs, gfx)
    else
        ()
end

implement cv_stroke_tick(mio, gio | h, now, ca, gfx) = let
    val+ @CANVAS_BOX(cs) = ca
    val r = canvas_tick_stroke(mio, gio | h, now, cs, gfx)
    prval () = fold@(ca)
in
    r
end

fn mouse_move_at{n,nb:int}(
    mio: !MEM_IO, gio: !GFX_IO | h: CIx,
    mx: float,
    my: float,
    g: CanvasGesture,
    pressure: UnitF,
    now: double,
    cs: &CanvasRec(n, nb),
    gfx: !Gfx
):<!exn,!ref,!wrt> void =
    if gesture_is_pan(g) then
        canvas_drag_pan(h, mx, my, cs)
    else
        canvas_drag_stroke(mio, gio | h, mx, my, pressure, now, cs, gfx)

implement cv_on_mouse_move(mio, gio | h, mx, my, g, pressure, now, ca, gfx) = let
    val+ @CANVAS_BOX(cs) = ca
    val r = mouse_move_at(mio, gio | h, mx, my, g, pressure, now, cs, gfx)
    prval () = fold@(ca)
in
    r
end

// Vurus sonu: birakma noktasi ve pencerede kalan segment (stroke_pure.sats stroke_window_finish) fircaya verilir
// (spline birakma noktasina ulasir), yumusatilmis firca birakma noktasina yetistirilir (stroke_queue_settle); dab'lar hala
// acik gecmis kaydina yazilir, sonra firca sifirlanir ve kayit islenir.
fn canvas_finish_stroke{n,nb:int}(
    mio: !MEM_IO, gio: !GFX_IO | h: CIx,
    mx: float,
    my: float,
    now: double,
    cs: &CanvasRec(n, nb),
    gfx: !Gfx
):<!exn,!ref,!wrt> void = let
    val s = cget(h, cs)
    val up_inp = stroke_release_input(mx, my, s.cam_x, s.cam_y, s.zoom)
    val () = note_limit(
        stroke_queue_finish{nb}(
            mio, gio | tgt_of{nb}(h, s),
            s.brush,
            nzf_val(s.zoom),
            s.win,
            up_inp,
            stroke_elapsed(now, s.last_time),
            cs.g_brushes,
            cs.g_layers,
            cs.g_past,
            gfx
        ),
        cs
    )
    // Yumusatilmis firca birakma noktasinin gerisinde kaldiysa ona yetisir (en cok SETTLE_MAX_STEPS sabit adim).
    val () = note_limit(
        stroke_queue_settle{nb}(
            mio, gio | tgt_of{nb}(h, s),
            s.brush,
            nzf_val(s.zoom),
            s.win,
            up_inp,
            cs.g_brushes,
            cs.g_layers,
            cs.g_past,
            gfx
        ),
        cs
    )
    val () = minepaint_brush_reset(s.brush, cs.g_brushes)
    val () = commit_history(cs)
in
    cput(h, with_win{nb}(s, stroke_window_empty()), cs)
end

fn mouse_up_at{n,nb:int}(
    mio: !MEM_IO, gio: !GFX_IO | h: CIx,
    mx: float,
    my: float,
    g: CanvasGesture,
    now: double,
    cs: &CanvasRec(n, nb),
    gfx: !Gfx
):<!exn,!ref,!wrt> void =
    if gesture_is_pan(g) then
        ()
    else
        canvas_finish_stroke(mio, gio | h, mx, my, now, cs, gfx)

implement cv_on_mouse_up(mio, gio | h, mx, my, g, now, ca, gfx) = let
    val+ @CANVAS_BOX(cs) = ca
    val r = mouse_up_at(mio, gio | h, mx, my, g, now, cs, gfx)
    prval () = fold@(ca)
in
    r
end

// --- Renk ve Fırça Ayarları ---
implement cv_set_brush_color(h, rr, g, b, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val r =
        (let
            val @(hue, sat, vv) = rgb_to_hsv(rr, g, b)
            val st = cget(h, cs)
            val () = minepaint_brush_set_base_value(st.brush, SetColorH(), hue, cs.g_brushes)
            val () = minepaint_brush_set_base_value(st.brush, SetColorS(), sat, cs.g_brushes)
        in
            minepaint_brush_set_base_value(st.brush, SetColorV(), vv, cs.g_brushes)
        end)
    prval () = fold@(ca)
in
    r
end

implement cv_set_brush_setting(h, id, v, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val r =
        (let
            val st = cget(h, cs)
        in
            minepaint_brush_set_base_value(st.brush, setting_at(id), v, cs.g_brushes)
        end)
    prval () = fold@(ca)
in
    r
end

implement cv_apply_startup(h, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val r =
        (let
            val st = cget(h, cs)
        in
            minepaint_brush_apply_startup(st.brush, cs.g_brushes)
        end)
    prval () = fold@(ca)
in
    r
end

implement cv_apply_catalog_brush(h, g, i, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val r =
        (let
            val st = cget(h, cs)
        in
            catalog_apply_brush(st.brush, g, i, cs.g_brushes)
        end)
    prval () = fold@(ca)
in
    r
end

implement cv_get_brush_setting(h, id, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val r =
        (let
            val st = cget(h, cs)
        in
            minepaint_brush_get_base_value(st.brush, setting_at(id), cs.g_brushes)
        end)
    prval () = fold@(ca)
in
    r
end

// Yeni canvas: yuva n (n < CANVAS_CAP tipte) kurulur ve arena n+1 canvas'li olur. Havuz dolulugu ve firca
// tutamacinin gecerliligi (b < nb) STATIK on kosuldur: ret yolu ve calisma zamani denetimi yoktur (kabuk app/ui.dats
// ui_init tek canvas'i bos arenada olusturur: 0 < CANVAS_CAP).
implement canvas_create{n,nb}{b}(brush, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val c = cs.g_count
    val () = arrayptr_set_at(cs.g_canvas, c, fresh_record{nb}(brush))
    val () = cs.g_count := c + 1
    prval () = fold@(ca)
in
    c
end

implement canvas_index(c) = c

// Raporlanmamis retler (canvas.sats CanvasRejects): okunur ve temizlenir.
implement cv_take_rejects(ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val r = @{dab_limit = limit_hit(cs.g_dab_limit)}
    val () = cs.g_dab_limit := WithinLimit()
    prval () = fold@(ca)
in
    r
end

// Raporlanmamis girdi aralik reti (canvas.sats cv_take_input_reject): okunur ve temizlenir.
implement cv_take_input_reject(ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val r = cs.g_input_range
    val () = cs.g_input_range := false
    prval () = fold@(ca)
in
    r
end

// Raporlanmamis gecmis tasmasi (canvas.sats cv_take_history_overflow): okunur ve temizlenir.
implement cv_take_history_overflow(ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val r = cs.g_hist_overflow
    val () = cs.g_hist_overflow := false
    prval () = fold@(ca)
in
    r
end

// Raporlanmamis bellek reti (canvas.sats cv_take_memory_short): okunur ve temizlenir.
implement cv_take_memory_short(ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val r = cs.g_mem_short
    val () = cs.g_mem_short := false
    prval () = fold@(ca)
in
    r
end

// --- Geri al / yinele: yama takasi ---
// Bir yama: tile blogu ile havuz yuvasi yer degistirir (gfx_patch_swap; koordinatlar saf hist_patch_at sonucudur). Tile
// blogu FBO uzayindadir (once-goruntusu kopyasiyla ayni konum: canvas/history_pure.sats).
// Kayit yamalari i .. pcount - 1 (olcu pcount - i); yama sirasi onemsiz (bir kaydin yamalari cakismaz: damga).
fun swap_range{k,j:int | 1 <= k; k <= j; j <= UNDO_CHUNKS}{c:nat | c <= PATCH_CAP}{i:nat | i <= c} .<c-i>. (
    gio: !GFX_IO | ps: PatchIx,
    pcount: int(c),
    i: int(i),
    h: !Hist(k),
    px: !GfxUndo(j),
    gfx: !Gfx
):<!exn,!ref,!wrt> void =
    if i < pcount then let
        val () = gfx_patch_swap(gio | hist_patch_at(h, ps, i), px, gfx)
    in
        swap_range(gio | ps, pcount, i + 1, h, px, gfx)
    end else
        ()

fn swap_entry{k,j:int | 1 <= k; k <= j; j <= UNDO_CHUNKS}(
    gio: !GFX_IO | r: EntryRange,
    h: !Hist(k),
    px: !GfxUndo(j),
    gfx: !Gfx
):<!exn,!ref,!wrt> void =
    if r.found then
        swap_range(gio | r.pstart, r.pcount, 0, h, px, gfx)
    else
        ()

implement cv_undo(gio | c, ca, gfx) = let
    val+ @CANVAS_BOX(cs) = ca
    val+ @PAST(h, px) = cs.g_past
    val () = swap_entry(gio | hist_undo(h), h, px, gfx)
    prval () = fold@(cs.g_past)
    prval () = fold@(ca)
in
    ()
end

implement cv_redo(gio | c, ca, gfx) = let
    val+ @CANVAS_BOX(cs) = ca
    val+ @PAST(h, px) = cs.g_past
    val () = swap_entry(gio | hist_redo(h), h, px, gfx)
    prval () = fold@(cs.g_past)
    prval () = fold@(ca)
in
    ()
end
