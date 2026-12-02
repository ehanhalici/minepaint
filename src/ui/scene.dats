// src/ui/scene.dats
// Kenar cubugu sahnesi (SAF; yuz ui/scene.sats). Etki kaniti yoktur: her islev, soyut alici kaniti `v` uzerinden
// yalniz komut verir. Sablon govdeleri ornekleme yerinde (render_gl.dats, tests/ui) derlenir; bu yuzden buradaki
// yardimcilar ya sablondur ya da bir .sats yuzunde bildirili islevdir (yerel `fn` sablon govdesinden cagrilamaz).
// Geometri yalniz layout.sats islevlerinden gelir; isabet testleri ayni islevleri kullanir. Sayisal ifadeler ve
// komut sirasi refactor oncesi GL cagri dizisiyle bit duzeyinde aynidir (tests/ui GL izi).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/buf.sats"
#include "sys/airlock.hats"
staload "sys/text_io.sats"
staload "brushes/brush_group.sats"
staload "brushes/catalog.sats"
staload "draw_engine/color.sats"
staload "ui/slider_id.sats"
staload "ui/ui.sats"
staload "sys/screen_px.sats"
staload "ui/state.sats"
staload "ui/palette.sats"
staload "ui/sidebar_state.sats"
staload "ui/layout.sats"
staload "ui/font.sats"
staload "ui/scene.sats"
staload "sys/nzfloat.sats"

// ===================== Komut kuruculari =====================

fn blank(t: CmdTag):<> DrawCmd =
    @{
        tag = t,
        prim = PrimPoints(),
        x0 = 0.0f,
        y0 = 0.0f,
        x1 = 0.0f,
        y1 = 0.0f,
        r = 0.0f,
        g = 0.0f,
        b = 0.0f,
        a = 0.0f
    }

implement cmd_state2d() = blank(CmdState2D())

implement cmd_point_size(s) =
    @{
        tag = CmdPointSize(),
        prim = PrimPoints(),
        x0 = s,
        y0 = 0.0f,
        x1 = 0.0f,
        y1 = 0.0f,
        r = 0.0f,
        g = 0.0f,
        b = 0.0f,
        a = 0.0f
    }

fn quad(t: CmdTag, rc: Rect, r: float, g: float, b: float, a: float):<> DrawCmd =
    @{
        tag = t,
        prim = PrimPoints(),
        x0 = rc.x,
        y0 = rc.y,
        x1 = g0float_add_float(rc.x, rc.w),
        y1 = g0float_add_float(rc.y, rc.h),
        r = r,
        g = g,
        b = b,
        a = a
    }

implement cmd_fill(rc, r, g, b, a) = quad(CmdFill(), rc, r, g, b, a)

implement cmd_frame(rc, r, g, b, a) = quad(CmdFrame(), rc, r, g, b, a)

implement cmd_begin(p) =
    @{
        tag = CmdBegin(),
        prim = p,
        x0 = 0.0f,
        y0 = 0.0f,
        x1 = 0.0f,
        y1 = 0.0f,
        r = 0.0f,
        g = 0.0f,
        b = 0.0f,
        a = 0.0f
    }

implement cmd_color3(r, g, b) =
    @{
        tag = CmdColor3(),
        prim = PrimPoints(),
        x0 = 0.0f,
        y0 = 0.0f,
        x1 = 0.0f,
        y1 = 0.0f,
        r = r,
        g = g,
        b = b,
        a = 0.0f
    }

implement cmd_color4(r, g, b, a) =
    @{
        tag = CmdColor4(),
        prim = PrimPoints(),
        x0 = 0.0f,
        y0 = 0.0f,
        x1 = 0.0f,
        y1 = 0.0f,
        r = r,
        g = g,
        b = b,
        a = a
    }

implement cmd_vertex(x, y) =
    @{
        tag = CmdVertex(),
        prim = PrimPoints(),
        x0 = x,
        y0 = y,
        x1 = 0.0f,
        y1 = 0.0f,
        r = 0.0f,
        g = 0.0f,
        b = 0.0f,
        a = 0.0f
    }

implement cmd_end() = blank(CmdEnd())

// ===================== Metin =====================

// Glif sutunu: bit r kuruluysa (r. satir) (col_x, y + r * olcek) noktasi. `rest` = bits / 2^satir (her adimda sabit
// 2'ye bolunur): bit r = rest mod 2. Sutun maskesi tipte [0, 128) araligindadir; bolme/kalan sabit pozitif bolenle
// tasmasiz (sys/bounded_int.hats).
fn{v:view} glyph_column_pixels(
    pf: !v | col_x: float,
    y: float,
    scale: float,
    bits: GlyphCol
):<!exn,!ref,!wrt> void = let
    fun loop{row:nat | row <= 7}{b:nat | b < 128} .<7-row>. (
        pf: !v | row: int(row),
        rest: int(b)
    ):<!exn,!ref,!wrt> void =
        if row < 7 then let
            val bit_set = rest mod 2 != 0
            val () =
                if bit_set then scene$emit<v>(pf | cmd_vertex(col_x, y + g0int2float(row) * scale))
        in
            loop(pf | row + 1, rest / 2)
        end else
            ()
in
    loop(pf | 0, bits)
end

// Bir karakterin 5 sutunu (sutun c'nin x'i: cur_x + c * olcek); glifi olmayan bayt nokta vermez.
fn{v:view} glyph_pixels(
    pf: !v | cur_x: float,
    y: float,
    scale: float,
    gl: Glyph
):<!exn,!ref,!wrt> void =
    if gl.ok then let
        val () = glyph_column_pixels<v>(pf | cur_x + g0int2float(0) * scale, y, scale, gl.c0)
        val () = glyph_column_pixels<v>(pf | cur_x + g0int2float(1) * scale, y, scale, gl.c1)
        val () = glyph_column_pixels<v>(pf | cur_x + g0int2float(2) * scale, y, scale, gl.c2)
        val () = glyph_column_pixels<v>(pf | cur_x + g0int2float(3) * scale, y, scale, gl.c3)
    in
        glyph_column_pixels<v>(pf | cur_x + g0int2float(4) * scale, y, scale, gl.c4)
    end else
        ()

// Sahipli metin tamponu: renk, nokta ilkeli, her karakterin pikselleri (x her karakterde ilerleme kadar artar), son.
// Kapasite en cok UI_TEXT_CAP (sahne tamponlari UiState'te: ui.sats); karakter sayaci tasmasiz.
fn{v:view} scene_text{n:pos | n <= UI_TEXT_CAP}(
    pf: !v | x: float,
    y: float,
    scale: float,
    str: !Text(n),
    size: int(n),
    r: float,
    g: float,
    b: float
):<!exn,!ref,!wrt> void = let
    val () = scene$emit<v>(pf | cmd_color3(r, g, b))
    val () = scene$emit<v>(pf | cmd_begin(PrimPoints()))
    val [m_str:int] n = text_len(str, size)
    val char_advance = text_advance(scale)

    fun loop{i:nat | i <= m_str} .<m_str-i>. (
        pf: !v | str: !Text(n),
        i: int(i),
        cur_x: float
    ):<!exn,!ref,!wrt> void =
        if i < n then let
            val () =
                glyph_pixels<v>(pf | cur_x, y, scale, glyph_columns(char2u2int0(text_at(str, i))))
        in
            loop(pf | str, i + 1, cur_x + char_advance)
        end else
            ()

    val () = loop(pf | str, 0, x)
in
    scene$emit<v>(pf | cmd_end())
end

// C dizesi (`string`) dogrudan indekslenmez: once arayuz durumunun sahipli metin tamponuna (u.txt, UI_TEXT_CAP bayt;
// kare basina tahsis yok) kopyalanir, cizim sinirli text_len/text_at okuyan scene_text ile yapilir (G09: calisma
// zamani indeks kapisi yok). Tampona sigmayan dize (UI_TEXT_CAP - 1 bayttan uzun; katalogda yok) kesilmis cizilir ve
// UiRejects.text_clip ile raporlanir; bicimleme hatasi (~1) tamponu bos muhurler (bos metin).
fn{} note_text_clip(u: &UiState):<!wrt> void = let
    val rj = u.rejects
in
    u.rejects := @{panel_size = rj.panel_size, wheel_input = rj.wheel_input, text_clip = true}
end

implement{v} scene_string(pf | x, y, scale, s, r, g, b, u) = let
    val w = mp_format_path(u.txt, UI_TEXT_CAP, s, "")
    val () = if w >= UI_TEXT_CAP then note_text_clip(u)
in
    scene_text<v>(pf | x, y, scale, u.txt, UI_TEXT_CAP, r, g, b)
end

// ===================== Ilkeller =====================

// Dolu daire: merkez + 21 kose (son kose ilkini kapatir) ucgen yelpazesi.
fn{v:view} scene_circle(
    pf: !v | cx: float,
    cy: float,
    radius: float,
    r: float,
    g: float,
    b: float,
    a: float
):<!exn,!ref,!wrt> void = let
    val () = scene$emit<v>(pf | cmd_color4(r, g, b, a))
    val () = scene$emit<v>(pf | cmd_begin(PrimTriangleFan()))
    val () = scene$emit<v>(pf | cmd_vertex(cx, cy))

    fun loop{i:nat | i <= 21} .<21-i>. (pf: !v | i: int(i)):<!exn,!ref,!wrt> void =
        if i <= 20 then let
            val @(vx, vy) = circle_vertex(cx, cy, radius, i)
            val () = scene$emit<v>(pf | cmd_vertex(vx, vy))
        in
            loop(pf | i + 1)
        end else
            ()

    val () = loop(pf | 0)
in
    scene$emit<v>(pf | cmd_end())
end

// ===================== Kenar cubugu bolumleri =====================

fn{v:view} sidebar_background(
    pf: !v | sx: float,
    sy: float,
    sw: float,
    sh: float
):<!exn,!ref,!wrt> void = let
    val () =
        scene$emit<v>(pf | cmd_fill(@{x = sx, y = sy, w = sw, h = sh}, 0.12f, 0.12f, 0.13f, 1.0f))
in
    scene$emit<v>(pf | cmd_fill(@{x = sx, y = sy, w = 1.0f, h = sh}, 0.22f, 0.22f, 0.25f, 1.0f))
end

fn{v:view} header_and_collapse(
    pf: !v | sx: float,
    sw: float,
    u: &UiState
):<!exn,!ref,!wrt> void = let
    val () = scene$emit<v>(pf | cmd_point_size(2.0f))
    val () = scene_string<v>(pf | sx + 20.0f, 20.0f, 1.5f, "MINEPAINT", 0.0f, 0.6f, 1.0f, u)
    val btn = collapse_rect(sx + sw)
    val () = scene$emit<v>(pf | cmd_fill(btn, 0.18f, 0.18f, 0.22f, 1.0f))
    val () = scene$emit<v>(pf | cmd_frame(btn, 0.35f, 0.35f, 0.40f, 1.0f))
    val () = scene$emit<v>(pf | cmd_point_size(1.5f))
    val () = scene_string<v>(pf | btn.x + 5.0f, btn.y + 5.0f, 1.2f, ">>", 0.80f, 0.80f, 0.90f, u)
in
    scene$emit<v>(pf | cmd_fill(header_rule_rect(sx, sw), 0.2f, 0.2f, 0.22f, 1.0f))
end

// Secili renk orneginin 2 piksel kalin cercevesi (dort dolu serit).
fn{v:view} swatch_outline_active(pf: !v | rc: Rect):<!exn,!ref,!wrt> void = let
    val t = 2.0f
    val fw = rc.w + t * 2.0f
    val () = scene$emit<v>(
        pf | cmd_fill(@{x = rc.x - t, y = rc.y - t, w = fw, h = t}, 0.15f, 0.55f, 1.0f, 1.0f)
    )
    val () = scene$emit<v>(
        pf | cmd_fill(@{x = rc.x - t, y = rc.y + rc.h, w = fw, h = t}, 0.15f, 0.55f, 1.0f, 1.0f)
    )
    val () = scene$emit<v>(
        pf | cmd_fill(@{x = rc.x - t, y = rc.y, w = t, h = rc.h}, 0.15f, 0.55f, 1.0f, 1.0f)
    )
in
    scene$emit<v>(
        pf | cmd_fill(@{x = rc.x + rc.w, y = rc.y, w = t, h = rc.h}, 0.15f, 0.55f, 1.0f, 1.0f)
    )
end

fn{v:view} palette_swatches(pf: !v | sx: float, u: &UiState):<!exn,!ref,!wrt> void = let
    val cc = current_color_rect(sx)
    val () = scene$emit<v>(pf | cmd_fill(cc, u.cur_r, u.cur_g, u.cur_b, 1.0f))
    val () = scene$emit<v>(pf | cmd_frame(cc, 0.5f, 0.5f, 0.55f, 1.0f))

    fun loop{i:nat | i <= 12} .<12-i>. (pf: !v | i: int(i), u: &UiState):<!exn,!ref,!wrt> void =
        if i < 12 then let
            val rc = swatch_rect(sx, i)
            val @(pr, pg, pb) = pal_get_color(i, u)
            val () = scene$emit<v>(pf | cmd_fill(rc, pr, pg, pb, 1.0f))
            val () =
                if selection_is_at(u.active_swatch, i) then
                    swatch_outline_active<v>(pf | rc)
                else
                    scene$emit<v>(pf | cmd_frame(rc, 0.3f, 0.3f, 0.35f, 1.0f))
        in
            loop(pf | i + 1, u)
        end else
            ()
in
    loop(pf | 0, u)
end

// Ton cubugu: 37 dilimli dortgen seridi (dilim i: ton i/36, x = sol + ton * genislik), cerceve ve imlec.
fn{v:view} hue_bar(pf: !v | sx: float, sw: float, u: &UiState):<!exn,!ref,!wrt> void = let
    val rc = hue_rect(sx, sw)
    val () = scene$emit<v>(pf | cmd_begin(PrimQuadStrip()))

    fun loop{i:nat | i <= 37} .<37-i>. (pf: !v | i: int(i)):<!exn,!ref,!wrt> void =
        if i <= 36 then let
            val h_val = nzf_div(g0int2float(i), posf_lit(FL_36()))
            val @(hr, hg, hb) = hsv_to_rgb(h_val, 1.0f, 1.0f)
            val vx = rc.x + h_val * rc.w
            val () = scene$emit<v>(pf | cmd_color3(hr, hg, hb))
            val () = scene$emit<v>(pf | cmd_vertex(vx, rc.y))
            val () = scene$emit<v>(pf | cmd_vertex(vx, rc.y + rc.h))
        in
            loop(pf | i + 1)
        end else
            ()

    val () = loop(pf | 0)
    val () = scene$emit<v>(pf | cmd_end())
    val () = scene$emit<v>(pf | cmd_frame(rc, 0.4f, 0.4f, 0.45f, 1.0f))
    val cursor_x = rc.x + u.cur_h * rc.w
in
    scene$emit<v>(
        pf | cmd_fill(
            @{x = cursor_x - 2.0f, y = rc.y - 2.0f, w = 4.0f, h = rc.h + 4.0f},
            1.0f,
            1.0f,
            1.0f,
            1.0f
        )
    )
end

// SV kutusu: sol ust beyaz, sag ust saf ton, alt kenar siyah; imlec (s, 1 - v) konumunda iki daire.
fn{v:view} sv_box(pf: !v | sx: float, sw: float, u: &UiState):<!exn,!ref,!wrt> void = let
    val rc = sv_rect(sx, sw)
    val @(pure_r, pure_g, pure_b) = hsv_to_rgb(u.cur_h, 1.0f, 1.0f)
    val () = scene$emit<v>(pf | cmd_begin(PrimQuads()))
    val () = scene$emit<v>(pf | cmd_color3(1.0f, 1.0f, 1.0f))
    val () = scene$emit<v>(pf | cmd_vertex(rc.x, rc.y))
    val () = scene$emit<v>(pf | cmd_color3(pure_r, pure_g, pure_b))
    val () = scene$emit<v>(pf | cmd_vertex(rc.x + rc.w, rc.y))
    val () = scene$emit<v>(pf | cmd_color3(0.0f, 0.0f, 0.0f))
    val () = scene$emit<v>(pf | cmd_vertex(rc.x + rc.w, rc.y + rc.h))
    val () = scene$emit<v>(pf | cmd_color3(0.0f, 0.0f, 0.0f))
    val () = scene$emit<v>(pf | cmd_vertex(rc.x, rc.y + rc.h))
    val () = scene$emit<v>(pf | cmd_end())
    val () = scene$emit<v>(pf | cmd_frame(rc, 0.4f, 0.4f, 0.45f, 1.0f))
    val cx = rc.x + u.cur_s * rc.w
    val cy = rc.y + (1.0f - u.cur_v) * rc.h
    val () = scene_circle<v>(pf | cx, cy, 4.0f, 1.0f, 1.0f, 1.0f, 1.0f)
    val () = scene_circle<v>(pf | cx, cy, 3.0f, 0.0f, 0.0f, 0.0f, 1.0f)
in
    scene$emit<v>(pf | cmd_fill(sv_rule_rect(sx, sw), 0.2f, 0.2f, 0.22f, 1.0f))
end

// "%.2f" tampona sigmazsa snprintf keser ve tampon muhurlenir: true = kesildi (cagiran UiRejects.text_clip'e yazar,
// kabuk karede bir kez loglar; scene_string ile ayni ret). Bicimleme hatasi (~1) tamponu bos muhurler, kesme degildir.
fn{} format_slider_val{n:pos}(buf: !Text(n), sz: int(n), v: float):<!wrt> bool =
    mp_snprintf_f(buf, sz, "%.2f", g0float2float_float_double(v)) >= sz

// Kaydirici satiri: etiket, deger metni (u.vtxt: UI_VALUE_CAP bayt, eski 16 baytlik kesmeyle ayni), iz, dolu kisim
// (oran * genislik) ve basparmak.
fn{v:view} single_slider{i:nat | i < 8}(
    pf: !v | sx: float,
    sw: float,
    i: int(i),
    u: &UiState
):<!exn,!ref,!wrt> void = let
    val id = slider_id_at(i)
    val row_y = slider_row_y(i)
    val lbl = slider_get_label(id, u)
    val value = slider_get_val(id, u)
    val pct = slider_get_pct(id, u)
    val () = scene$emit<v>(pf | cmd_point_size(1.2f))
    val () = scene_string<v>(pf | sx + 20.0f, row_y, 1.0f, lbl, 0.85f, 0.85f, 0.85f, u)
    val clipped = format_slider_val(u.vtxt, UI_VALUE_CAP, value)
    val () = if clipped then note_text_clip(u)
    val () = scene_text<v>(
        pf | slider_value_x(sx, sw),
        row_y,
        1.0f,
        u.vtxt,
        UI_VALUE_CAP,
        0.6f,
        0.6f,
        0.65f
    )
    val track = slider_track_rect(sx, sw, i)
    val () = scene$emit<v>(pf | cmd_fill(track, 0.18f, 0.18f, 0.20f, 1.0f))
    val () = scene$emit<v>(
        pf | cmd_fill(
            @{x = track.x, y = track.y, w = pct * track.w, h = track.h},
            0.0f,
            0.48f,
            0.80f,
            1.0f
        )
    )
    val thumb_x = track.x + pct * track.w
    val thumb_y = track.y + 2.0f
    val () = scene_circle<v>(pf | thumb_x, thumb_y, 5.0f, 0.9f, 0.9f, 0.95f, 1.0f)
in
    scene_circle<v>(pf | thumb_x, thumb_y, 3.0f, 0.0f, 0.48f, 0.80f, 1.0f)
end

fn{v:view} sliders_section(pf: !v | sx: float, sw: float, u: &UiState):<!exn,!ref,!wrt> void = let
    fun loop{i:nat | i <= 8} .<8-i>. (pf: !v | i: int(i), u: &UiState):<!exn,!ref,!wrt> void =
        if i < 8 then (
            single_slider<v>(pf | sx, sw, i, u);
            loop(pf | i + 1, u)
        ) else
            ()
in
    loop(pf | 0, u)
end

fn{v:view} brush_panel_bg(
    pf: !v | sx: float,
    sw: float,
    sh: float,
    u: &UiState
):<!exn,!ref,!wrt> void = let
    val panel = brush_panel_rect(sx, sw, sh)
    val () = scene$emit<v>(pf | cmd_fill(panel, 0.10f, 0.10f, 0.11f, 1.0f))
    val () = scene$emit<v>(pf | cmd_frame(panel, 0.28f, 0.28f, 0.32f, 1.0f))
    val () = scene$emit<v>(pf | cmd_point_size(1.5f))
    val () = scene_string<v>(pf | sx + 20.0f, 496.0f, 1.1f, "FIRCALAR", 0.65f, 0.65f, 0.70f, u)
    val rr = reset_rect(sx)
    val () = scene$emit<v>(pf | cmd_fill(rr, 0.18f, 0.18f, 0.20f, 1.0f))
    val () = scene$emit<v>(pf | cmd_frame(rr, 0.30f, 0.30f, 0.35f, 1.0f))
in
    scene_string<v>(pf | rr.x + 14.0f, rr.y + 5.0f, 1.0f, "RESET", 0.90f, 0.90f, 0.95f, u)
end

// Sekme renkleri: dolgu, kenar, yazi.
fn{} tab_fill(e: Emphasis):<> @(float, float, float) =
    case+ e of
    | EmphActive() => @(0.0f, 0.48f, 0.80f)
    | EmphIdle() => @(0.18f, 0.18f, 0.20f)

fn{} tab_edge(e: Emphasis):<> @(float, float, float) =
    case+ e of
    | EmphActive() => @(0.3f, 0.7f, 1.0f)
    | EmphIdle() => @(0.30f, 0.30f, 0.35f)

fn{} tab_ink(e: Emphasis):<> @(float, float, float) =
    case+ e of
    | EmphActive() => @(1.0f, 1.0f, 1.0f)
    | EmphIdle() => @(0.70f, 0.70f, 0.75f)

// Sekme: dolgu, cerceve ve ortalanmis etiket (genislik font ilerlemesinden: text_width).
fn{v:view} brush_tab{t:nat | t < 8}(
    pf: !v | sx: float,
    t: int(t),
    u: &UiState
):<!exn,!ref,!wrt> void = let
    val g = brush_group_at(t)
    val rc = tab_rect(sx, t)
    val e =
        if brush_group_to_int(u.active_group) = t then
            EmphActive()
        else
            EmphIdle()
    val label = tab_label(g)
    // Etiket uzunlugu tipli hava kilidinden (sinirli strlen, [k:nat]); size_t -> int daraltmasi yok.
    val txt_w = text_width(airlock_cstr_len(label), 1.0f)
    val tx = rc.x + nzf_div(rc.w - txt_w, posf_lit(FL_2()))
    val @(fr, fg, fb) = tab_fill(e)
    val @(er, eg, eb) = tab_edge(e)
    val @(ir, ig, ib) = tab_ink(e)
    val () = scene$emit<v>(pf | cmd_fill(rc, fr, fg, fb, 1.0f))
    val () = scene$emit<v>(pf | cmd_frame(rc, er, eg, eb, 1.0f))
    val () = scene$emit<v>(pf | cmd_point_size(1.3f))
in
    scene_string<v>(pf | tx, rc.y + 6.0f, 1.0f, label, ir, ig, ib, u)
end

fn{v:view} brush_tabs(pf: !v | sx: float, u: &UiState):<!exn,!ref,!wrt> void = let
    fun loop{t:nat | t <= 8} .<8-t>. (pf: !v | t: int(t), u: &UiState):<!exn,!ref,!wrt> void =
        if t < 8 then let
            val () = brush_tab<v>(pf | sx, t, u)
        in
            loop(pf | t + 1, u)
        end else
            ()
in
    loop(pf | 0, u)
end

fn{} row_ink(e: Emphasis):<> @(float, float, float) =
    case+ e of
    | EmphActive() => @(1.0f, 1.0f, 1.0f)
    | EmphIdle() => @(0.82f, 0.82f, 0.86f)

// Secili satirin vurgu dolgusu; bos satirda zemin cizilmez.
fn{v:view} row_highlight(pf: !v | e: Emphasis, rc: Rect):<!exn,!ref,!wrt> void =
    case+ e of
    | EmphActive() => scene$emit<v>(pf | cmd_fill(rc, 0.0f, 0.48f, 0.80f, 1.0f))
    | EmphIdle() => ()

fn{v:view} brush_row{r:nat}{m:int}(
    pf: !v | sx: float,
    row: int(r),
    g: BrushGroupN(m),
    i: natLt(m),
    u: &UiState
):<!exn,!ref,!wrt> void = let
    val rc = brush_row_rect(sx, row)
    val e =
        if selection_is_at(u.active_brush, i) then
            EmphActive()
        else
            EmphIdle()
    val () = row_highlight<v>(pf | e, rc)
    val () = scene$emit<v>(pf | cmd_point_size(1.2f))
    // Ad toplam okuyucudan: i tipte bu grubun icindedir (brush_list yalniz i < brush_count(g) satirlarini verir).
    val name = brush_name(g, i)
    val @(ir, ig, ib) = row_ink(e)
in
    scene_string<v>(pf | rc.x + 4.0f, rc.y + 3.0f, 1.0f, name, ir, ig, ib, u)
end

// Liste satiri = kaydirma (ScrollPos <= BRUSH_LIST_MAX) + satir (< LIST_VISIBLE_MAX): toplam tasmasiz.
fn{v:view} brush_list(pf: !v | sx: float, sh: ScreenExtent, u: &UiState):<!exn,!ref,!wrt> void = let
    val g = u.active_group
    val nbrush = brush_count(g)
    val [n:int] vis = list_visible(sh)

    fun loop{row:nat | row <= n} .<n-row>. (
        pf: !v | row: int(row),
        u: &UiState
    ):<!exn,!ref,!wrt> void =
        if row < vis then let
            val i = u.brush_scroll + row
        in
            if i < nbrush then (
                brush_row<v>(pf | sx, row, g, i, u);
                loop(pf | row + 1, u)
            ) else
                ()
        end else
            ()
in
    loop(pf | 0, u)
end

// Panel yuksekligi kayitli durumdan (sync_panel_layout); on kosulu yoktur: her yukseklik cizilebilir (list_visible en
// az 1 satir verir; kisa panelde dikdortgen yukseklikleri negatif olur).
implement{v} scene_sidebar(pf | sx, sy, sw, u) = let
    val sh = u.panel_h
    val shf = g0int2float(sh)
    val () = scene$emit<v>(pf | cmd_state2d())
    val () = sidebar_background<v>(pf | sx, sy, sw, shf)
    val () = header_and_collapse<v>(pf | sx, sw, u)
    val () = palette_swatches<v>(pf | sx, u)
    val () = hue_bar<v>(pf | sx, sw, u)
    val () = sv_box<v>(pf | sx, sw, u)
    val () = sliders_section<v>(pf | sx, sw, u)
    val () = brush_panel_bg<v>(pf | sx, sw, shf, u)
    val () = brush_tabs<v>(pf | sx, u)
in
    brush_list<v>(pf | sx, sh, u)
end

// Yuzen acma dugmesi; fa = solma carpani (son 0.3 sn).
fn{v:view} toggle_button(pf: !v | win_w: float, fa: float, u: &UiState):<!exn,!ref,!wrt> void = let
    val () = scene$emit<v>(pf | cmd_state2d())
    val rc = toggle_rect(win_w)
    val () = scene$emit<v>(pf | cmd_fill(rc, 0.12f, 0.12f, 0.15f, 0.85f * fa))
    val () = scene$emit<v>(pf | cmd_frame(rc, 0.0f, 0.55f, 0.95f, 0.95f * fa))
    val () = scene$emit<v>(pf | cmd_point_size(2.0f))
in
    scene_string<v>(pf | rc.x + 9.0f, rc.y + 8.0f, 1.3f, "<<", 0.3f, 0.8f, 1.0f, u)
end

implement{v} scene_toggle(pf | win_w, cur_time, u) = let
    val dt = g0float_sub_double(cur_time, u.edge_hover_time)
in
    if widgets_sidebar_shown(u) then
        ()
    else if toggle_window_open(dt) then
        toggle_button<v>(pf | win_w, toggle_alpha(dt), u)
    else
        ()
end
