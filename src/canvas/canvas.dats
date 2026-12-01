// src/canvas/canvas.dats
// Canvas records live in a linear arena (CanvasArena) created by the shell at startup and freed at shutdown.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gl/gl_io.sats"

#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "draw_engine/color.sats"
staload "canvas/stroke_queue.sats"
staload "canvas/layer_view.sats"
staload "sys/capability.sats"
staload "canvas/canvas.sats"
staload "canvas/canvas_view.sats"
#include "canvas/brush_borrow.hats"
staload "canvas/layer_box.sats"
staload "brushes/brush_group.sats"
staload "brushes/catalog.sats"
staload "draw_engine/setting_id.sats"
staload "canvas/surface_target.sats"

// Canvas tutamacinin temsili (canvas/canvas.sats): statik indeksi tasiyan int. Yalniz bu dosyada acik.
assume CanvasId(c:int) = int(c)

typedef canvas_state_record = @{
    brush = BrushRef,
    mode = DrawMode,
    layer = MpLayer,
    cam_x = float,
    cam_y = float,
    zoom = float,
    last_mouse_x = float,
    last_mouse_y = float,
    last_time = double,
    q = StrokeQ
}

fn tgt_of(s: canvas_state_record): MpTarget = @{layer = s.layer, mode = s.mode}

val g_blank = @{
    brush = brush_none(),
    mode = DrawPaint(),
    layer = layer_none(),
    cam_x = 0.0f,
    cam_y = 0.0f,
    zoom = 1.0f,
    last_mouse_x = 0.0f,
    last_mouse_y = 0.0f,
    last_time = 0.0,
    q = ~1
}: canvas_state_record
// Canvas arenasi (G25: surec omurlu global yok): canvas kayitlari ve alt arenalarin (katman, cizgi kuyrugu, firca)
// dogrusal sahibi. CanvasBox CanvasArena'nin (canvas.sats) temsilidir; disarida soyuttur. Ilk degerler eski dosya
// duzeyindeki tablolarla aynidir.
vtypedef CanvasRec = @{
    g_alive = arrayptr(int, CANVAS_CAP),
    g_claim = arrayptr(int, CANVAS_CAP),
    g_canvas = arrayptr(canvas_state_record, CANVAS_CAP),
    g_fresh = int,
    g_layers = LayerArena,
    g_strokes = StrokeArena,
    g_brushes = BrushArena
}

datavtype CanvasBox = CANVAS_BOX of (CanvasRec)

assume CanvasArena = CanvasBox

implement canvas_arena_new(ba) =
    CANVAS_BOX(
        @{
            g_alive = arrayptr_make_elt<int>(i2sz(CANVAS_CAP), 0),
            g_claim = arrayptr_make_elt<int>(i2sz(CANVAS_CAP), 0),
            g_canvas = arrayptr_make_elt<canvas_state_record>(i2sz(CANVAS_CAP), g_blank),
            g_fresh = 0,
            g_layers = layer_arena_new(),
            g_strokes = stroke_arena_new(),
            g_brushes = ba
        }
    )

// Kapanis: canvas'lar ve fircalar hala "yasiyor" olabilir (cikista tek tek yok edilmez); arena tuketildigi icin
// tutamaclar bir daha kullanilamaz. GL kaynaklari baglamla birlikte gitmistir (layer_arena_free GL cagirmaz).
implement canvas_arena_free(ca) = let
    val+ ~CANVAS_BOX(cs) = ca
    val () = arrayptr_free(cs.g_alive)
    val () = arrayptr_free(cs.g_claim)
    val () = arrayptr_free(cs.g_canvas)
    val () = layer_arena_free(cs.g_layers)
    val () = stroke_arena_free(cs.g_strokes)
in
    brush_arena_free(cs.g_brushes)
end

// Canvas kaydina erisim yalniz CANVAS_LIVE kanitli giris noktalarindan gelir: kanit tutamacin araliginda
// (c < CANVAS_CAP) ve yasadigini tasir, bu yuzden indeks tipli (CIx) ve "olu tutamacta bos kayit / etkisiz
// yazma" dali yoktur.
typedef CIx = Ix(CANVAS_CAP)

fn cget(c: CIx, cs: &CanvasRec): canvas_state_record = arrayptr_get_at(cs.g_canvas, c)

fn cput(c: CIx, v: canvas_state_record, cs: &CanvasRec): void = arrayptr_set_at(cs.g_canvas, c, v)

// Canvas'lar program basinda sabit sayida (<= CANVAS_CAP) olusturulur; havuzun tukenmesi tasarim ihlalidir.
fn canvas_alloc(v: canvas_state_record, cs: &CanvasRec): Ix(CANVAS_CAP) = let
    val n = cs.g_fresh
    val @(ok, c) = ix_try(n, CANVAS_CAP)
in
    if ok then let
        val () = cs.g_fresh := n + 1
        val () = arrayptr_set_at(cs.g_alive, c, 1)
        val () = arrayptr_set_at(cs.g_canvas, c, v)
    in
        c
    end else
        anth_die_flat<Ix(CANVAS_CAP)>(DieAllocFailed())
end

// Fırça Sabitleri
#define MINEPAINT_BRUSH_SETTING_COLOR_H 34
#define MINEPAINT_BRUSH_SETTING_COLOR_S 35
#define MINEPAINT_BRUSH_SETTING_COLOR_V 36

fn i2f(i: int): float = g0int2float_int_float(i)

fn f_lt(a: float, b: float): bool = a < b

fn f_gt(a: float, b: float): bool = a > b

fn f_add(a: float, b: float): float = g0float_add_float(a, b)

fn f_sub(a: float, b: float): float = g0float_sub_float(a, b)

fn f_mul(a: float, b: float): float = g0float_mul_float(a, b)

fn f_div(a: float, b: float): float = g0float_div_float(a, b)

// --- Render Yardımcıları (SLAP, SRP) ---
fn setup_canvas_viewport(gio: !GL_IO | w: int, h: int): void = {
    val () = glViewport(gio | 0, 0, w, h)
    val () = glMatrixMode(gio | GL_PROJECTION)
    val () = glLoadIdentity(gio | )
    val () = glOrtho(gio | 0.0, g0int2float(w), g0int2float(h), 0.0, ~1.0, 1.0)
    val () = glMatrixMode(gio | GL_MODELVIEW)
    val () = glLoadIdentity(gio | )
    val () = glClearColor(gio | 0.07f, 0.07f, 0.07f, 1.0f)
    val () = glClear(gio | GL_COLOR_BUFFER_BIT)
}

fn put_layer(h: CIx, layer: MpLayer, cs: &CanvasRec): void = let
    val s = cget(h, cs)
in
    cput(
        h,
        @{
            brush = s.brush,
            mode = s.mode,
            layer = layer,
            cam_x = s.cam_x,
            cam_y = s.cam_y,
            zoom = s.zoom,
            last_mouse_x = s.last_mouse_x,
            last_mouse_y = s.last_mouse_y,
            last_time = s.last_time,
            q = s.q
        },
        cs
    )
end

// Katman kanitinin ucu: olusturulan katmanin sahipligi canvas durum kaydina birakilir.
fn new_layer_handle(cs: &CanvasRec): MpLayer = let
    val (pf | l) = layer_new(cs.g_layers)
in
    layer_stash(pf | l, cs.g_layers)
end

// Katman bir cizim boyunca odunc alinir (claim) ve geri verilir (stash).
fn draw_layer_tiles(
    gio: !GL_IO | layer: MpLayer,
    vl: float,
    vt: float,
    vr: float,
    vb: float,
    zoom: float,
    cs: &CanvasRec
): void = let
    val (pf | ok, l) = layer_claim(layer, cs.g_layers)
in
    if ok then let
        prval Some_v(live) = pf
        val () = layer_draw_tiles(live, gio | l, vl, vt, vr, vb, zoom, cs.g_layers)
        (* seen: layer_stash odunc alinan tutamacin aynisini dondurur; katman canvas kaydinda zaten kayitli *)
        val _ = layer_stash(live | l, cs.g_layers)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

// Katman ilk cizimde tembel olusturulur.
fn ensure_layer(h: CIx, cs: &CanvasRec): void =
    if not(layer_is_some((cget(h, cs)).layer)) then put_layer(h, new_layer_handle(cs), cs)

fn draw_layer_content(gio: !GL_IO | h: CIx, canvas_w: int, canvas_h: int, cs: &CanvasRec): void = let
    val () = ensure_layer(h, cs)
    val s = cget(h, cs)
in
    if layer_is_some(s.layer) then let
        val cur_zoom = s.zoom
        val vl = f_div(f_sub(0.0f, s.cam_x), cur_zoom)
        val vt = f_div(f_sub(0.0f, s.cam_y), cur_zoom)
        val vr = f_div(f_sub(i2f(canvas_w), s.cam_x), cur_zoom)
        val vb = f_div(f_sub(i2f(canvas_h), s.cam_y), cur_zoom)
    in
        draw_layer_tiles(gio | s.layer, vl, vt, vr, vb, cur_zoom, cs)
    end else
        ()
end

// --- Çizim Render Fonksiyonu ---
implement canvas_render(pf, gio | h, canvas_w, canvas_h, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val r = (
        let
            val s = cget(h, cs)
            val () = setup_canvas_viewport(gio | canvas_w, canvas_h)
            val () = glPushMatrix(gio | )
            val () = glTranslatef(gio | s.cam_x, s.cam_y, 0.0f)
            val () = glScalef(gio | s.zoom, s.zoom, 1.0f)
            val () = draw_layer_content(gio | h, canvas_w, canvas_h, cs)
            val () = glPopMatrix(gio | )
        in
            ()
        end
    )
    prval () = fold@(ca)
in
    r
end

// --- Fare Tekerleği Zoom ---
fn wheel_zoom(cur_zoom: float, dy: int): float = let
    val step_zoom =
        if dy < 0 then
            f_mul(cur_zoom, 1.15f)
        else
            f_mul(cur_zoom, 0.85f)
    val min_clamped =
        if f_lt(step_zoom, 0.02f) then
            0.02f
        else
            step_zoom
in
    if f_gt(min_clamped, 50.0f) then
        50.0f
    else
        min_clamped
end

// Imlecin altindaki tuval noktasi ayni kalacak sekilde kamera kaymasi (bir eksen).
fn cam_shift(start: float, cam: float, cur_zoom: float, new_zoom: float): float = let
    val before = f_div(f_sub(start, cam), cur_zoom)
    val after = f_div(f_sub(start, cam), new_zoom)
in
    f_add(cam, f_mul(f_sub(after, before), new_zoom))
end

implement canvas_on_wheel(pf | h, mx, my, dy, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val r = (
        let
            val s = cget(h, cs)
            val new_zoom = wheel_zoom(s.zoom, dy)
        in
            cput(
                h,
                @{
                    brush = s.brush,
                    mode = s.mode,
                    layer = s.layer,
                    cam_x = cam_shift(i2f(mx), s.cam_x, s.zoom, new_zoom),
                    cam_y = cam_shift(i2f(my), s.cam_y, s.zoom, new_zoom),
                    zoom = new_zoom,
                    last_mouse_x = s.last_mouse_x,
                    last_mouse_y = s.last_mouse_y,
                    last_time = s.last_time,
                    q = s.q
                },
                cs
            )
        end
    )
    prval () = fold@(ca)
in
    r
end

// --- Pan ve Çizim Ayrımı (Flag Arguments Yasağı Çözümü) ---
fn canvas_start_pan(h: CIx, mx: float, my: float, cs: &CanvasRec): void = let
    val s = cget(h, cs)
in
    cput(
        h,
        @{
            brush = s.brush,
            mode = s.mode,
            layer = s.layer,
            cam_x = s.cam_x,
            cam_y = s.cam_y,
            zoom = s.zoom,
            last_mouse_x = mx,
            last_mouse_y = my,
            last_time = s.last_time,
            q = s.q
        },
        cs
    )
end

// Sag dugme (3) silgi, digerleri boya.
fn mode_of_button(btn: int): DrawMode = if btn = 3 then DrawErase() else DrawPaint()

fn canvas_start_stroke(
    gio: !GL_IO | h: CIx,
    mx: float,
    my: float,
    btn: int,
    pressure: float,
    now: double,
    cs: &CanvasRec
): void = let
    val s = cget(h, cs)
    val cur_zoom = s.zoom
    val wx = f_div(f_sub(mx, s.cam_x), cur_zoom)
    val wy = f_div(f_sub(my, s.cam_y), cur_zoom)
    val () = stroke_queue_teleport(gio | tgt_of(s), s.brush, wx, wy, cs.g_brushes, cs.g_layers)
    val () = stroke_queue_free(s.q, cs.g_strokes)
    val eff_pressure = if pressure > 0.0f then pressure else 0.8f
in
    cput(
        h,
        @{
            brush = s.brush,
            mode = mode_of_button(btn),
            layer = s.layer,
            cam_x = s.cam_x,
            cam_y = s.cam_y,
            zoom = s.zoom,
            last_mouse_x = s.last_mouse_x,
            last_mouse_y = s.last_mouse_y,
            last_time = now,
            q = stroke_queue_start(wx, wy, eff_pressure, cs.g_strokes)
        },
        cs
    )
end

implement canvas_on_mouse_down(pf, gio | h, mx, my, btn, is_pan, pressure, now, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val r = (
        if is_pan > 0 || btn = 2 then
                canvas_start_pan(h, mx, my, cs)
            else
                canvas_start_stroke(gio | h, mx, my, btn, pressure, now, cs)
    )
    prval () = fold@(ca)
in
    r
end

fn canvas_drag_pan(h: CIx, mx: float, my: float, cs: &CanvasRec): void = let
    val s = cget(h, cs)
    val dx = f_sub(mx, s.last_mouse_x)
    val dy = f_sub(my, s.last_mouse_y)
in
    cput(
        h,
        @{
            brush = s.brush,
            mode = s.mode,
            layer = s.layer,
            cam_x = f_add(s.cam_x, dx),
            cam_y = f_add(s.cam_y, dy),
            zoom = s.zoom,
            last_mouse_x = mx,
            last_mouse_y = my,
            last_time = s.last_time,
            q = s.q
        },
        cs
    )
end

fn canvas_drag_stroke(
    gio: !GL_IO | h: CIx,
    mx: float,
    my: float,
    pressure: float,
    now: double,
    cs: &CanvasRec
): void = let
    val s = cget(h, cs)
    val cur_zoom = s.zoom
    val wx = f_div(f_sub(mx, s.cam_x), cur_zoom)
    val wy = f_div(f_sub(my, s.cam_y), cur_zoom)
    val cur_time = now
    val elapsed = cur_time - s.last_time
    val eff_pressure = if pressure > 0.0f then pressure else 0.8f
    val nq = stroke_queue_step(gio | tgt_of(s), s.brush, s.zoom, s.q, wx, wy, eff_pressure, elapsed, cs.g_strokes, cs.g_brushes, cs.g_layers)
in
    cput(
        h,
        @{
            brush = s.brush,
            mode = s.mode,
            layer = s.layer,
            cam_x = s.cam_x,
            cam_y = s.cam_y,
            zoom = s.zoom,
            last_mouse_x = s.last_mouse_x,
            last_mouse_y = s.last_mouse_y,
            last_time = s.last_time,
            q = nq
        },
        cs
    )
end

implement canvas_on_mouse_move(pf, gio | h, mx, my, btn, is_pan, pressure, now, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val r = (
        if is_pan > 0 || btn = 2 then
                canvas_drag_pan(h, mx, my, cs)
            else if btn = 1 || btn = 3 then
                canvas_drag_stroke(gio | h, mx, my, pressure, now, cs)
            else
                ()
    )
    prval () = fold@(ca)
in
    r
end

fn canvas_finish_stroke(gio: !GL_IO | h: CIx, cs: &CanvasRec): void = let
    val s = cget(h, cs)
    val () = stroke_queue_finish(gio | tgt_of(s), s.brush, s.zoom, s.q, cs.g_strokes, cs.g_brushes, cs.g_layers)
    val () = br_reset(s.brush, cs.g_brushes)
in
    cput(
        h,
        @{
            brush = s.brush,
            mode = s.mode,
            layer = s.layer,
            cam_x = s.cam_x,
            cam_y = s.cam_y,
            zoom = s.zoom,
            last_mouse_x = s.last_mouse_x,
            last_mouse_y = s.last_mouse_y,
            last_time = s.last_time,
            q = ~1
        },
        cs
    )
end

implement canvas_on_mouse_up(pf, gio | h, mx, my, btn, is_pan, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val r = (
        if is_pan > 0 || btn = 2 then
                ()
            else
                canvas_finish_stroke(gio | h, cs)
    )
    prval () = fold@(ca)
in
    r
end

// --- Renk ve Fırça Ayarları ---
implement canvas_set_brush_color(pf | ch, r, g, b, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val r = (
        let
            val @(hue, sat, vv) = rgb_to_hsv(r, g, b)
            val st = cget(ch, cs)
            // Gecersiz firca tutamacinda (brush_none) claim basarisiz olur ve yazma yapilmaz.
            val () = br_set_base_value(st.brush, SetColorH(), hue, cs.g_brushes)
            val () = br_set_base_value(st.brush, SetColorS(), sat, cs.g_brushes)
        in
            br_set_base_value(st.brush, SetColorV(), vv, cs.g_brushes)
        end
    )
    prval () = fold@(ca)
in
    r
end

implement canvas_set_brush_setting(pf | h, id, v, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val r = (
        let
            val st = cget(h, cs)
        in
            br_set_base_value(st.brush, setting_of(id), v, cs.g_brushes)
        end
    )
    prval () = fold@(ca)
in
    r
end

implement canvas_apply_startup(pf | h, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val r = (
        let
            val st = cget(h, cs)
        in
            br_apply_startup(st.brush, cs.g_brushes)
        end
    )
    prval () = fold@(ca)
in
    r
end

implement canvas_apply_catalog_brush(pf | h, g, i, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val r = (
        let
            val st = cget(h, cs)
            (* seen: false yalniz firca tutamaci olu / yok ya da su an odunc ise doner (hicbir sey yazilmaz); canvas'in
               fircasi canvas_state_create'ten beri yasar ve bu tek is parcacikli akista odunc degildir. ui yuzu
               (canvas_view.sats: void) sonucu tasimaz. *)
            val _ = catalog_apply_brush(st.brush, g, i, cs.g_brushes)
        in
            ()
        end
    )
    prval () = fold@(ca)
in
    r
end

implement canvas_get_brush_setting(pf | h, id, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val r = (
        let
            val st = cget(h, cs)
        in
            // Gecersiz firca tutamacinda claim basarisiz olur ve br_get_base_value 0.0f dondurur (eski `else 0.0f`).
            br_get_base_value(st.brush, setting_of(id), cs.g_brushes)
        end
    )
    prval () = fold@(ca)
in
    r
end

// Kanit uretimi sys/capability.sats cap_mint/cap_burn ile; CAP_AUTH_CANVAS yalniz burada acik oldugu icin
// CANVAS_LIVE baska modulde uretilemez (tip hatasi). Yalniz canvas_state_create ve canvas_claim uretir.
assume CAP_AUTH_CANVAS = unit_p

implement canvas_state_create(brush, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val r = (
        let
            val n = canvas_alloc(@{
                brush = brush,
                mode = DrawPaint(),
                layer = layer_none(),
                cam_x = 0.0f,
                cam_y = 0.0f,
                zoom = 1.0f,
                last_mouse_x = 0.0f,
                last_mouse_y = 0.0f,
                last_time = 0.0,
                q = ~1
            }, cs)
        in
            (cap_mint(OWN_CANVAS(), unit_p()) | n)
        end
    )
    prval () = fold@(ca)
in
    r
end

implement canvas_stash(pf | h, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val r = (
        let
            prval () = cap_burn(OWN_CANVAS(), unit_p(), pf)
            val () = arrayptr_set_at(cs.g_claim, h, 0)
        in
            h
        end
    )
    prval () = fold@(ca)
in
    r
end

// Gecersiz ham tutamac (aralik disi / olu / zaten odunc) kanit uretmez: (false, _) doner, cagiran islemi atlar.
fn claim_canvas(
    raw: CanvasRef,
    cs: &CanvasRec
): [ok:bool][c:nat | c < CANVAS_CAP] (option_v(CANVAS_LIVE(c), ok) | bool(ok), CanvasId(c)) = let
    val @(ok_r, r) = ix_try(raw, CANVAS_CAP)
in
    // Cift claim engeli: canvas zaten odunc alinmissa kanit bir daha uretilmez.
    if ok_r * (arrayptr_get_at(cs.g_alive, r) != 0) * (arrayptr_get_at(cs.g_claim, r) = 0) then let
        val () = arrayptr_set_at(cs.g_claim, r, 1)
    in
        (Some_v(cap_mint(OWN_CANVAS(), unit_p())) | true, r)
    end else
        (None_v() | false, r)
end

implement canvas_claim(raw, ca) = let
    val+ @CANVAS_BOX(cs) = ca
    val (pf | ok, c) = claim_canvas(raw, cs)
    prval () = fold@(ca)
in
    (pf | ok, c)
end
