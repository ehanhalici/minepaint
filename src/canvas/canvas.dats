// src/canvas/canvas.dats
// Canvas kayitlari dogrusal bir arenadadir (CanvasArena; kabuk acilista kurar, kapanista birakir). Bu dosya arenanin
// sahibidir (assume, kanit uretimi) ve GL KABUGUDUR (M008): `!GL_IO` tutan fonksiyonlar yalniz GL'i ve vurus
// kuyrugunu sirayla cagirir. Kamera/girdi hesabi (ekran -> dunya, gorunen dikdortgen, yakinlastirma, pan, etkin
// basinc, sure, olay yonu) saftir: canvas/view_pure.dats; vurus penceresi: canvas/stroke_pure.dats.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/ret.sats"
staload "gl/gl_io.sats"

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
staload "canvas/gl_surface.sats"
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
    win = StrokeWindow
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
        win = stroke_window_empty()
    }

// Canvas arenasi (G25: surec omurlu global yok): canvas kayitlari ve alt arenalarin (katman, firca) dogrusal sahibi;
// vurus penceresi her canvas kaydinda duz bir kayittir. g_dab_limit / g_input_range raporlanmamis retlerdir
// (cv_take_rejects / cv_take_input_reject); g_hist_overflow da raporlanmamis bir rettir (cv_take_history_overflow).
// g_hist geri al / yinele defteridir (hist_new acilista her seyi bir kez ayirir), g_hgl GPU havuzunun GL adlari
// (cv_history_init kurar; o zamana dek hist_gl_none). g_count = n olusturulan canvas sayisidir ve kutunun statik indeksidir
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
    g_hist = Hist,
    g_hgl = HistGl,
    g_hist_overflow = bool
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
        g_hist = hist_new(),
        g_hgl = hist_gl_none(),
        g_hist_overflow = false
    })
end

// Kapanis: canvas'lar ve fircalar hala "yasiyor" olabilir (cikista tek tek yok edilmez); arena tuketildigi icin
// tutamaclar bir daha kullanilamaz. GL kaynaklari baglamla birlikte gitmistir (layer_arena_free GL cagirmaz).
implement canvas_arena_free(ca) = let
    val+ ~CANVAS_BOX(cs) = ca
    val () = arrayptr_free(cs.g_canvas)
    val () = layer_arena_free(cs.g_layers)
    val () = hist_free(cs.g_hist)
in
    brush_arena_free(cs.g_brushes)
end

// Canvas kaydina erisim tipli indeksle (CIx) yapilir: cv_* tutamaci c < n <= CANVAS_CAP tasir (CanvasIn(n), kutunun
// indeksi); calisma zamani "yasiyor" denetimi ve "olu tutamacta bos kayit / etkisiz yazma" dali yoktur.
fn cget{n,nb:int}(c: CIx, cs: &CanvasRec(n, nb)):<> canvas_state_record(nb) =
    arrayptr_get_at(cs.g_canvas, c)

fn cput{n,nb:int}(c: CIx, v: canvas_state_record(nb), cs: &CanvasRec(n, nb)):<!wrt> void =
    arrayptr_set_at(cs.g_canvas, c, v)

// --- Render Yardımcıları (SLAP, SRP) ---
fn setup_canvas_viewport(
    gio: !GL_IO | vx: ScreenExtent,
    w: ScreenExtent,
    h: ScreenExtent,
    bg_r: float,
    bg_g: float,
    bg_b: float
):<!exn,!ref,!wrt> void = {
    val @(ortho_w, ortho_h) = canvas_ortho_extent(w, h)
    val () = glViewport(gio | vx, 0, w, h)
    val () = glMatrixMode(gio | GL_PROJECTION)
    val () = glLoadIdentity(gio | )
    val () = glOrtho(gio | 0.0, ortho_w, ortho_h, 0.0, ~1.0, 1.0)
    val () = glMatrixMode(gio | GL_MODELVIEW)
    val () = glLoadIdentity(gio | )
    val () = glClearColor(gio | bg_r, bg_g, bg_b, 1.0f)
    val () = glClear(gio | GL_COLOR_BUFFER_BIT)
}

// Katman ilk cizimde etkinlesir (eski tembel olusturma ani). Yuva sabittir: olusturma adimi ve havuz reddi yoktur.
fn ensure_layer{n,nb:int}(h: CIx, cs: &CanvasRec(n, nb)):<!wrt> void = let
    val s = cget(h, cs)
in
    if not(s.layer_ready) then
        cput(
            h,
            @{
                brush = s.brush,
                mode = s.mode,
                layer_ready = true,
                cam_x = s.cam_x,
                cam_y = s.cam_y,
                zoom = s.zoom,
                last_mouse_x = s.last_mouse_x,
                last_mouse_y = s.last_mouse_y,
                last_time = s.last_time,
                win = s.win
            },
            cs
        )
end

fn draw_layer_content{n,nb:int}(
    gio: !GL_IO | h: CIx,
    canvas_w: ScreenExtent,
    canvas_h: ScreenExtent,
    cs: &CanvasRec(n, nb)
):<!exn,!ref,!wrt> void = let
    val () = ensure_layer(h, cs)
    val s = cget(h, cs)
in
    layer_draw_tiles(
        gio | layer_of(h),
        view_rect(s.cam_x, s.cam_y, s.zoom, canvas_w, canvas_h),
        s.zoom,
        cs.g_layers
    )
end

// Aralik disi girdi (pencere boyutu, imlec konumu, fare dugmesi) olayi islemez; ret arenada biriktirilir ve
// cv_take_rejects ile bir kez raporlanir (canvas.sats CanvasRejects.input_range).
fn note_input_reject{n,nb:int}(cs: &CanvasRec(n, nb)):<!wrt> void = cs.g_input_range := true

// --- Çizim Render Fonksiyonu ---
fn render_canvas{n,nb:int}(
    gio: !GL_IO | h: CIx,
    vx: ScreenExtent,
    bg_r: float,
    bg_g: float,
    bg_b: float,
    canvas_w: ScreenExtent,
    canvas_h: ScreenExtent,
    cs: &CanvasRec(n, nb)
):<!exn,!ref,!wrt> void = let
    val s = cget(h, cs)
    val () = setup_canvas_viewport(gio | vx, canvas_w, canvas_h, bg_r, bg_g, bg_b)
    val () = glPushMatrix(gio | )
    val () = glTranslatef(gio | s.cam_x, s.cam_y, 0.0f)
    val () = glScalef(gio | nzf_val(s.zoom), nzf_val(s.zoom), 1.0f)
    val () = draw_layer_content(gio | h, canvas_w, canvas_h, cs)
in
    glPopMatrix(gio | )
end

// Pencere boyutu cv_* sinirinda BIR kez ScreenExtent'e ayristirilir; aralik disi boyutta canvas cizilmez (tipli ret).
implement cv_render_at(gio | h, view_x, canvas_w, canvas_h, bg_r, bg_g, bg_b, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val @(ok_x, vx) = screen_extent_try(view_x)
    val @(ok_w, w) = screen_extent_try(canvas_w)
    val @(ok_h, hh) = screen_extent_try(canvas_h)
    val r =
        if ret_both(ret_both(ok_x, ok_w), ok_h) then
            render_canvas(gio | h, vx, bg_r, bg_g, bg_b, w, hh, cs)
        else
            note_input_reject(cs)
    prval () = fold@(ca)
in
    r
end

implement cv_render(gio | h, canvas_w, canvas_h, ca) =
    cv_render_at(gio | h, 0, canvas_w, canvas_h, 0.07f, 0.07f, 0.07f, ca)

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
    cput(
        h,
        @{
            brush = s.brush,
            mode = s.mode,
            layer_ready = s.layer_ready,
            cam_x = cam.cam_x,
            cam_y = cam.cam_y,
            zoom = cam.zoom,
            last_mouse_x = s.last_mouse_x,
            last_mouse_y = s.last_mouse_y,
            last_time = s.last_time,
            win = s.win
        },
        cs
    )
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

// --- Pan ve Çizim Ayrımı (Flag Arguments Yasağı Çözümü) ---
fn canvas_start_pan{n,nb:int}(h: CIx, mx: float, my: float, cs: &CanvasRec(n, nb)):<!wrt> void = let
    val s = cget(h, cs)
in
    cput(
        h,
        @{
            brush = s.brush,
            mode = s.mode,
            layer_ready = s.layer_ready,
            cam_x = s.cam_x,
            cam_y = s.cam_y,
            zoom = s.zoom,
            last_mouse_x = mx,
            last_mouse_y = my,
            last_time = s.last_time,
            win = s.win
        },
        cs
    )
end

// Vurus tavani retlerini arenada biriktirir (cv_take_rejects bir kez raporlar).
fn note_limit{n,nb:int}(lim: DabLimit, cs: &CanvasRec(n, nb)):<!wrt> void =
    cs.g_dab_limit := limit_join(cs.g_dab_limit, lim)

// Gecmis tasmasi (tek vurus havuza sigmadi) arenada biriktirilir (cv_take_history_overflow bir kez raporlar).
fn note_history_overflow{n,nb:int}(cs: &CanvasRec(n, nb)):<!wrt> void = cs.g_hist_overflow := true

// Vurus kaydi gecmise islenir (hist_commit); tasma ret verisidir (G14: canvas log yazmaz).
fn commit_history{n,nb:int}(cs: &CanvasRec(n, nb)):<!wrt> void =
    case+ hist_commit(cs.g_hist) of
    | CommitNone() => ()
    | CommitEntry() => ()
    | CommitOverflow() => note_history_overflow(cs)

fn canvas_start_stroke{n,nb:int}(
    gio: !GL_IO | h: CIx,
    mx: float,
    my: float,
    btn: ButtonCode,
    pressure: float,
    now: double,
    cs: &CanvasRec(n, nb)
):<!exn,!ref,!wrt> void = let
    val s = cget(h, cs)
    val inp = stroke_input(mx, my, pressure, s.cam_x, s.cam_y, s.zoom)
    // Birakilmadan yeniden basilirsa acik vurus once kayda gecer (cizilmis pikseller geri alinabilir kalir; yama
    // almamissa CommitNone). Sonra gecmis vurusu ilk dab'dan (teleport dahil) ONCE acilir.
    val () = commit_history(cs)
    val () = hist_begin(cs.g_hist)
    val () = note_limit(
        stroke_queue_teleport{nb}(
            gio | tgt_of{nb}(h, s),
            s.brush,
            inp.wx,
            inp.wy,
            cs.g_brushes,
            cs.g_layers,
            cs.g_hist,
            cs.g_hgl
        ),
        cs
    )
in
    cput(
        h,
        @{
            brush = s.brush,
            mode = mode_of_button(btn),
            layer_ready = s.layer_ready,
            cam_x = s.cam_x,
            cam_y = s.cam_y,
            zoom = s.zoom,
            last_mouse_x = s.last_mouse_x,
            last_mouse_y = s.last_mouse_y,
            last_time = now,
            win = stroke_window_start(inp)
        },
        cs
    )
end

// Fare dugmesi cv_* sinirinda BIR kez ButtonCode'a ayristirilir (aralik disi: olay islenmez, tipli ret); pan bayragi
// `ret_pos(is_pan)` ile bool olur.
fn mouse_down_at{n,nb:int}(
    gio: !GL_IO | h: CIx,
    mx: float,
    my: float,
    btn: ButtonCode,
    pan: bool,
    pressure: float,
    now: double,
    cs: &CanvasRec(n, nb)
):<!exn,!ref,!wrt> void =
    case+ route_down(btn, pan) of
    | RoutePan() => canvas_start_pan(h, mx, my, cs)
    | RouteStroke() => canvas_start_stroke(gio | h, mx, my, btn, pressure, now, cs)
    | RouteIgnore() => ()

implement cv_on_mouse_down(gio | h, mx, my, btn, is_pan, pressure, now, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val @(ok, b) = button_code_try(btn)
    val r =
        if ok then
            mouse_down_at(gio | h, mx, my, b, ret_pos(is_pan), pressure, now, cs)
        else
            note_input_reject(cs)
    prval () = fold@(ca)
in
    r
end

fn canvas_drag_pan{n,nb:int}(h: CIx, mx: float, my: float, cs: &CanvasRec(n, nb)):<!wrt> void = let
    val s = cget(h, cs)
in
    cput(
        h,
        @{
            brush = s.brush,
            mode = s.mode,
            layer_ready = s.layer_ready,
            cam_x = pan_cam(s.cam_x, mx, s.last_mouse_x),
            cam_y = pan_cam(s.cam_y, my, s.last_mouse_y),
            zoom = s.zoom,
            last_mouse_x = mx,
            last_mouse_y = my,
            last_time = s.last_time,
            win = s.win
        },
        cs
    )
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
    cput(
        h,
        @{
            brush = s.brush,
            mode = s.mode,
            layer_ready = s.layer_ready,
            cam_x = s.cam_x,
            cam_y = s.cam_y,
            zoom = s.zoom,
            last_mouse_x = s.last_mouse_x,
            last_mouse_y = s.last_mouse_y,
            last_time = s.last_time,
            win = w2
        },
        cs
    )
end

// Nokta vurus yoluna itilir: pencere ilerler, hazir segment fircaya verilir.
fn canvas_push_point{n,nb:int}(
    gio: !GL_IO | h: CIx,
    pt: StrokePoint,
    cs: &CanvasRec(n, nb)
):<!exn,!ref,!wrt> void = let
    val s = cget(h, cs)
    val @(w2, lim) = stroke_queue_step{nb}(
        gio | tgt_of{nb}(h, s),
        s.brush,
        nzf_val(s.zoom),
        s.win,
        pt,
        cs.g_brushes,
        cs.g_layers,
        cs.g_hist,
        cs.g_hgl
    )
in
    canvas_commit_step(h, w2, lim, cs)
end

// Bekleme tiki noktasi: ayni, ama dab/saniye gecici 0 (stroke_queue_tick).
fn canvas_push_tick{n,nb:int}(
    gio: !GL_IO | h: CIx,
    pt: StrokePoint,
    cs: &CanvasRec(n, nb)
):<!exn,!ref,!wrt> void = let
    val s = cget(h, cs)
    val @(w2, lim) = stroke_queue_tick{nb}(
        gio | tgt_of{nb}(h, s),
        s.brush,
        nzf_val(s.zoom),
        s.win,
        pt,
        cs.g_brushes,
        cs.g_layers,
        cs.g_hist,
        cs.g_hgl
    )
in
    canvas_commit_step(h, w2, lim, cs)
end

fn canvas_drag_stroke{n,nb:int}(
    gio: !GL_IO | h: CIx,
    mx: float,
    my: float,
    pressure: float,
    now: double,
    cs: &CanvasRec(n, nb)
):<!exn,!ref,!wrt> void = let
    val s = cget(h, cs)
    val pt = stroke_point(
        stroke_input(mx, my, pressure, s.cam_x, s.cam_y, s.zoom),
        stroke_elapsed(now, s.last_time)
    )
in
    canvas_push_point(gio | h, pt, cs)
end

// Bekleme tiki: penceredeki son nokta yeni zamanla yeniden itilir; pencere bossa (vurus yok, pan) islemsiz.
fn canvas_tick_stroke{n,nb:int}(
    gio: !GL_IO | h: CIx,
    now: double,
    cs: &CanvasRec(n, nb)
):<!exn,!ref,!wrt> void = let
    val s = cget(h, cs)
    val @(live, pt) = stroke_hold_point(s.win, stroke_elapsed(now, s.last_time))
in
    if live then
        canvas_push_tick(gio | h, pt, cs)
    else
        ()
end

implement cv_stroke_tick(gio | h, now, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val r = canvas_tick_stroke(gio | h, now, cs)
    prval () = fold@(ca)
in
    r
end

fn mouse_move_at{n,nb:int}(
    gio: !GL_IO | h: CIx,
    mx: float,
    my: float,
    btn: ButtonCode,
    pan: bool,
    pressure: float,
    now: double,
    cs: &CanvasRec(n, nb)
):<!exn,!ref,!wrt> void =
    case+ route_move(btn, pan) of
    | RoutePan() => canvas_drag_pan(h, mx, my, cs)
    | RouteStroke() => canvas_drag_stroke(gio | h, mx, my, pressure, now, cs)
    | RouteIgnore() => ()

implement cv_on_mouse_move(gio | h, mx, my, btn, is_pan, pressure, now, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val @(ok, b) = button_code_try(btn)
    val r =
        if ok then
            mouse_move_at(gio | h, mx, my, b, ret_pos(is_pan), pressure, now, cs)
        else
            note_input_reject(cs)
    prval () = fold@(ca)
in
    r
end

// Vurus sonu: birakma noktasi ve pencerede kalan segment (stroke_pure.sats stroke_window_finish) fircaya verilir
// (spline birakma noktasina ulasir), yumusatilmis firca birakma noktasina yetistirilir (stroke_queue_settle); dab'lar hala
// acik gecmis kaydina yazilir, sonra firca sifirlanir ve kayit islenir.
fn canvas_finish_stroke{n,nb:int}(
    gio: !GL_IO | h: CIx,
    mx: float,
    my: float,
    now: double,
    cs: &CanvasRec(n, nb)
):<!exn,!ref,!wrt> void = let
    val s = cget(h, cs)
    val up_inp = stroke_input(mx, my, 0.0f, s.cam_x, s.cam_y, s.zoom)
    val () = note_limit(
        stroke_queue_finish{nb}(
            gio | tgt_of{nb}(h, s),
            s.brush,
            nzf_val(s.zoom),
            s.win,
            up_inp,
            stroke_elapsed(now, s.last_time),
            cs.g_brushes,
            cs.g_layers,
            cs.g_hist,
            cs.g_hgl
        ),
        cs
    )
    // Yumusatilmis firca birakma noktasinin gerisinde kaldiysa ona yetisir (en cok SETTLE_MAX_STEPS sabit adim).
    val () = note_limit(
        stroke_queue_settle{nb}(
            gio | tgt_of{nb}(h, s),
            s.brush,
            nzf_val(s.zoom),
            s.win,
            up_inp,
            cs.g_brushes,
            cs.g_layers,
            cs.g_hist,
            cs.g_hgl
        ),
        cs
    )
    val () = minepaint_brush_reset(s.brush, cs.g_brushes)
    val () = commit_history(cs)
in
    cput(
        h,
        @{
            brush = s.brush,
            mode = s.mode,
            layer_ready = s.layer_ready,
            cam_x = s.cam_x,
            cam_y = s.cam_y,
            zoom = s.zoom,
            last_mouse_x = s.last_mouse_x,
            last_mouse_y = s.last_mouse_y,
            last_time = s.last_time,
            win = stroke_window_empty()
        },
        cs
    )
end

fn mouse_up_at{n,nb:int}(
    gio: !GL_IO | h: CIx,
    mx: float,
    my: float,
    btn: ButtonCode,
    pan: bool,
    now: double,
    cs: &CanvasRec(n, nb)
):<!exn,!ref,!wrt> void =
    case+ route_up(btn, pan) of
    | RoutePan() => ()
    | RouteStroke() => canvas_finish_stroke(gio | h, mx, my, now, cs)
    | RouteIgnore() => ()

implement cv_on_mouse_up(gio | h, mx, my, btn, is_pan, now, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val @(ok, b) = button_code_try(btn)
    val r =
        if ok then
            mouse_up_at(gio | h, mx, my, b, ret_pos(is_pan), now, cs)
        else
            note_input_reject(cs)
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

// --- Geri al / yinele GPU havuzu (acilista BIR kez) ---
// Bos dokuyu (size x size RGBA8, veri yok) ve ona bagli FBO'yu kurar. Havuz dokulari okunmadan once yazilir (atlas yuvasi
// ClaimSlot kopyasiyla, karalama dokusu takasin ilk adimiyla), bu yuzden temizlenmez. Tile dokusundan farki: baslangicta
// glClear yok. Donusten once doku ve FBO baglamalari 0'dir.
fn make_pool_texture(gio: !GL_IO | size: int):<!exn,!ref,!wrt> @(uint, uint) = let
    val tex_id = gl_gen_texture(gio | )
    val () = glBindTexture(gio | GL_TEXTURE_2D, tex_id)
    val () = glTexImage2D(
        gio | GL_TEXTURE_2D,
        0,
        GL_RGBA,
        size,
        size,
        0,
        GL_RGBA,
        GL_UNSIGNED_BYTE,
        the_null_ptr
    )
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR)
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR)
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE)
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE)
    val fbo_id = gl_gen_framebuffer(gio | )
    val () = glBindFramebuffer(gio | GL_FRAMEBUFFER, fbo_id)
    val () =
        glFramebufferTexture2D(gio | GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, tex_id, 0)
    val () = glBindFramebuffer(gio | GL_FRAMEBUFFER, 0u)
    val () = glBindTexture(gio | GL_TEXTURE_2D, 0u)
in
    @(tex_id, fbo_id)
end

// 4 atlas (4096x4096: 4096 yama) sirayla, sonra karalama (64x64).
fn make_history_gl(gio: !GL_IO | ):<!exn,!ref,!wrt> HistGl = let
    val @(t0, f0) = make_pool_texture(gio | 4096)
    val @(t1, f1) = make_pool_texture(gio | 4096)
    val @(t2, f2) = make_pool_texture(gio | 4096)
    val @(t3, f3) = make_pool_texture(gio | 4096)
    val @(st, sf) = make_pool_texture(gio | 64)
in
    @{
        tex0 = t0,
        tex1 = t1,
        tex2 = t2,
        tex3 = t3,
        fbo0 = f0,
        fbo1 = f1,
        fbo2 = f2,
        fbo3 = f3,
        scratch_tex = st,
        scratch_fbo = sf
    }
end

implement cv_history_init(gio | ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val () = cs.g_hgl := make_history_gl(gio | )
    prval () = fold@(ca)
in
    ()
end

// --- Geri al / yinele: yama takasi ---
// Bir yama: tile blogu -> karalama, atlas yuvasi -> tile blogu, karalama -> atlas yuvasi. Koordinatlar ve atlas adlari
// saf hist_patch_at / hist_gl_* sonuclaridir (aritmetik ve karar yoktur). Tile blogu FBO uzayindadir (once-goruntusu
// kopyasiyla ayni konum: canvas/history_pure.sats).
fn swap_patch(gio: !GL_IO | p: PatchInfo, hg: HistGl, la: !LayerArena):<!exn,!ref,!wrt> void = let
    val @(tile_tex, tile_fbo) = layer_tile_gl(p.tile, la)
    val () = gl_copy_block(gio | tile_fbo, hg.scratch_tex, 0, 0, p.px, p.py)
    val () = gl_copy_block(gio | hist_gl_fbo(hg, p.atlas), tile_tex, p.px, p.py, p.ax, p.ay)
in
    gl_copy_block(gio | hg.scratch_fbo, hist_gl_tex(hg, p.atlas), p.ax, p.ay, 0, 0)
end

// Kayit yamalari k = i .. pcount - 1 (olcu pcount - i); yama sirasi onemsiz (bir kaydin yamalari cakismaz: damga).
fun swap_range{c:nat | c <= PATCH_CAP}{k:nat | k <= c} .<c-k>. (
    gio: !GL_IO | ps: PatchIx,
    pcount: int(c),
    k: int(k),
    hs: !Hist,
    hg: HistGl,
    la: !LayerArena
):<!exn,!ref,!wrt> void =
    if k < pcount then let
        val () = swap_patch(gio | hist_patch_at(hs, ps, k), hg, la)
    in
        swap_range(gio | ps, pcount, k + 1, hs, hg, la)
    end else
        ()

fn swap_entry(
    gio: !GL_IO | r: EntryRange,
    hs: !Hist,
    hg: HistGl,
    la: !LayerArena
):<!exn,!ref,!wrt> void =
    if r.found then
        swap_range(gio | r.pstart, r.pcount, 0, hs, hg, la)
    else
        ()

implement cv_undo(gio | c, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val () = swap_entry(gio | hist_undo(cs.g_hist), cs.g_hist, cs.g_hgl, cs.g_layers)
    prval () = fold@(ca)
in
    ()
end

implement cv_redo(gio | c, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val () = swap_entry(gio | hist_redo(cs.g_hist), cs.g_hist, cs.g_hgl, cs.g_layers)
    prval () = fold@(ca)
in
    ()
end
