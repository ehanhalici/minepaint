// src/ui/scene.dats
// Kenar cubugu sahnesi (SAF, etki tipiyle; yuz ui/scene.sats): her islev `:<>` ya da `:<!wrt>`'dir. Sahne bir imlectir
// (kucuk indeksli SceneCur + kabugun odunc verdigi yuk SceneData): blok acilisi (open_*) blogun yerlesimini bir kez
// hesaplayip yuke yazar ve metin bloklarinda dizeyi arayuz durumunun metin tamponuna kopyalar; komut (cmd_at) imlecin konumundan O(1) hesaplanir; settle imleci bir sonraki komuta (bos
// blok ve bos glif konumu atlanarak) ya da sona tasir. Geometri yalniz layout.sats islevlerinden gelir; isabet
// testleri ayni islevleri kullanir. Sayisal ifadeler ve komut sirasi refactor oncesi GL cagri dizisiyle bit duzeyinde
// aynidir (tests/ui GL izi).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
staload "sys/buf.sats"
#include "sys/airlock.hats"
staload "sys/text_io.sats"
staload "brushes/brush_group.sats"
staload "brushes/catalog.sats"
staload "brushes/brush_art.sats"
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

// Nokta ilkeli (metin): nokta boyu x0'da tasinir (yorumlayici glBegin'den once glPointSize'a verir); boyut glif
// olcegine esittir, boylece 1 piksel olcekte tam kare noktalar bitisik durur.
fn begin_points(size: float):<> DrawCmd =
    @{
        tag = CmdBegin(),
        prim = PrimPoints(),
        x0 = size,
        y0 = 0.0f,
        x1 = 0.0f,
        y1 = 0.0f,
        r = 0.0f,
        g = 0.0f,
        b = 0.0f,
        a = 0.0f
    }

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

// ===================== Blok kuruculari =====================

fn rect0():<> Rect = @{x = 0.0f, y = 0.0f, w = 0.0f, h = 0.0f}

fn glyph_none():<> Glyph = @{ok = false, c0 = 0, c1 = 0, c2 = 0, c3 = 0, c4 = 0}

fn bk_make(
    k: BlockKind,
    rc: Rect,
    r: float,
    g: float,
    b: float,
    px: float,
    py: float,
    on: bool
):<> SceneBlock = @{kind = k, rc = rc, r = r, g = g, b = b, px = px, py = py, ix = 0, on = on}

// Karo blogu: firca indeksi ix, zemin rengi (r, g, b).
fn bk_tile(k: BlockKind, rc: Rect, ix: int, r: float, g: float, b: float, on: bool):<> SceneBlock =
    @{kind = k, rc = rc, r = r, g = g, b = b, px = 0.0f, py = 0.0f, ix = ix, on = on}

fn bk_rect(k: BlockKind, rc: Rect):<> SceneBlock =
    bk_make(k, rc, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, false)

fn tx_none():<> SceneText =
    @{
        x = 0.0f,
        y = 0.0f,
        scale = 0.0f,
        r = 0.0f,
        g = 0.0f,
        b = 0.0f,
        adv = 0.0f,
        cx = 0.0f,
        ci = 0,
        glyph = glyph_none()
    }

// Acilmis blok (p = 0): blok g ya da (firca listesi bittiginde) son; son disinda uzunluk en cok SCENE_LMAX.
typedef Opened(g:int) =
    [g2:nat | g <= g2; g2 <= SCENE_NB][l:nat | l <= SCENE_LMAX; g2 < SCENE_NB || l == 0] SceneCurAt(
        g2,
        0,
        l
    )

// Sabit blok: yerlesim yuke yazilir.
fn cur_fixed{g:nat | g < SCENE_NB}{l:nat | l <= SCENE_LMAX}(
    g: int(g),
    l: int(l),
    bk: SceneBlock,
    d: &SceneData
):<!wrt> SceneCurAt(g, 0, l) = let
    val () = d.bk := bk
in
    @{g = g, p = 0, l = l, txt = false, tcap = UI_TEXT_CAP, tlen = 0}
end

fn cur_end():<> SceneCurAt(SCENE_NB, 0, 0) =
    @{g = SCENE_NB, p = 0, l = 0, txt = false, tcap = UI_TEXT_CAP, tlen = 0}

// Metin blogu: n karakter (tampon kapasitesi cap) -> 3 + 35 n konum; yuke metin durumu yazilir (ilk karakterin glifi
// `first`, cx = x).
fn cur_text{g:nat | g < SCENE_NB}{n,c:nat | n < c; c == UI_TEXT_CAP || c == UI_VALUE_CAP}(
    g: int(g),
    cap: int(c),
    n: int(n),
    first: Glyph,
    x: float,
    y: float,
    scale: float,
    r: float,
    gg: float,
    b: float,
    d: &SceneData
):<!wrt> SceneCurAt(g, 0, 3 + SCENE_GLYPH_SPAN * n) = let
    val () = d.tx := @{
        x = x,
        y = y,
        scale = scale,
        r = r,
        g = gg,
        b = b,
        adv = text_advance(scale),
        cx = x,
        ci = 0,
        glyph = first
    }
in
    @{g = g, p = 0, l = 3 + SCENE_GLYPH_SPAN * n, txt = true, tcap = cap, tlen = n}
end

// ===================== Metin =====================

// C dizesi (`string`) dogrudan indekslenmez: once arayuz durumunun sahipli metin tamponuna (u.txt, UI_TEXT_CAP bayt;
// kare basina tahsis yok) kopyalanir, cizim sinirli text_len/text_at okumasiyla yapilir (G09: calisma zamani indeks
// kapisi yok). Tampona sigmayan dize (UI_TEXT_CAP - 1 bayttan uzun; katalogda yok) kesilmis cizilir ve
// UiRejects.text_clip ile raporlanir; bicimleme hatasi (~1) tamponu bos muhurler (bos metin).
fn note_text_clip(u: &UiState):<!wrt> void = let
    val rj = u.rejects
in
    u.rejects := @{panel_size = rj.panel_size, wheel_input = rj.wheel_input, text_clip = true}
end

fn load_string(s: string, u: &UiState):<!wrt> void = let
    val w = mp_format_path(u.txt, UI_TEXT_CAP, s, "")
in
    if w >= UI_TEXT_CAP then note_text_clip(u)
end

// "%.2f" tampona sigmazsa snprintf keser ve tampon muhurlenir: true = kesildi (cagiran UiRejects.text_clip'e yazar,
// kabuk karede bir kez loglar; load_string ile ayni ret). Bicimleme hatasi (~1) tamponu bos muhurler, kesme degildir.
fn format_slider_val{n:pos}(buf: !Text(n), sz: int(n), v: float):<!wrt> bool =
    mp_snprintf_f(buf, sz, "%.2f", g0float2float_float_double(v)) >= sz

// Dize blogu: dize u.txt'ye kopyalanir (blok acilisinda, komut sirasiyla), sonra blok u.txt'yi okur.
fn open_string{g:nat | g < SCENE_NB}(
    g: int(g),
    x: float,
    y: float,
    scale: float,
    s: string,
    r: float,
    gg: float,
    b: float,
    d: &SceneData,
    u: &UiState
):<!wrt> [l:nat | l <= SCENE_LMAX] SceneCurAt(g, 0, l) = let
    val () = load_string(s, u)
    val n = text_len(u.txt, UI_TEXT_CAP)
    val first = glyph_columns(char2u2int0(text_at(u.txt, 0)))
in
    cur_text(g, UI_TEXT_CAP, n, first, x, y, scale, r, gg, b, d)
end

// Kaydirici deger metni (u.vtxt: UI_VALUE_CAP bayt, eski 16 baytlik kesmeyle ayni).
fn open_value{g:nat | g < SCENE_NB}(
    g: int(g),
    x: float,
    y: float,
    value: float,
    d: &SceneData,
    u: &UiState
):<!wrt> [l:nat | l <= SCENE_LMAX] SceneCurAt(g, 0, l) = let
    val clipped = format_slider_val(u.vtxt, UI_VALUE_CAP, value)
    val () = if clipped then note_text_clip(u)
    val n = text_len(u.vtxt, UI_VALUE_CAP)
    val first = glyph_columns(char2u2int0(text_at(u.vtxt, 0)))
in
    cur_text(g, UI_VALUE_CAP, n, first, x, y, 2.0f, 0.6f, 0.6f, 0.65f, d)
end

// Karakter i'nin glifi (i < n < cap; cap tamponu secer).
fn glyph_in{n,c,i:nat | i < n; n < c; c == UI_TEXT_CAP || c == UI_VALUE_CAP}(
    cap: int(c),
    n: int(n),
    i: int(i),
    u: &UiState
):<> Glyph =
    if cap = UI_TEXT_CAP then
        glyph_columns(char2u2int0(text_at(u.txt, i)))
    else
        glyph_columns(char2u2int0(text_at(u.vtxt, i)))

// Glif sutunu col'un bit maskesi.
fn glyph_col{c:nat | c < 5}(gl: Glyph, col: int(c)):<> GlyphCol =
    if col = 0 then
        gl.c0
    else if col = 1 then
        gl.c1
    else if col = 2 then
        gl.c2
    else if col = 3 then
        gl.c3
    else
        gl.c4

// bits / 2^satir (sabit pozitif bolen; sonuc dogal).
fn row_shift{b:nat}{r:nat | r < 7}(bits: int(b), row: int(r)):<> [x:nat] int(x) =
    if row = 0 then
        bits
    else if row = 1 then
        bits / 2
    else if row = 2 then
        bits / 4
    else if row = 3 then
        bits / 8
    else if row = 4 then
        bits / 16
    else if row = 5 then
        bits / 32
    else
        bits / 64

// Glif konumu k (sutun k / 7, satir k mod 7; sutun maskesi tipte [0, 128)): bit kurulu mu.
fn glyph_bit{k:nat | k < SCENE_GLYPH_SPAN}(gl: Glyph, k: int(k)):<> bool = let
    val col = k / 7
    val row = k - 7 * col
    val bits = glyph_col(gl, col)
in
    row_shift(bits, row) mod 2 != 0
end

// k0'dan itibaren kurulu ilk glif biti; yoksa 35 (karakterin sonu). Glifi olmayan bayt nokta vermez.
fn next_bit{k0:nat | k0 < SCENE_GLYPH_SPAN}(
    gl: Glyph,
    k0: int(k0)
):<> [k:int | k0 <= k; k <= SCENE_GLYPH_SPAN] int(k) = let
    fun loop{k:int | k0 <= k; k <= SCENE_GLYPH_SPAN} .<SCENE_GLYPH_SPAN-k>. (
        k: int(k)
    ):<> [k2:int | k0 <= k2; k2 <= SCENE_GLYPH_SPAN] int(k2) =
        if k < SCENE_GLYPH_SPAN then
            if glyph_bit(gl, k) then k else loop(k + 1)
        else
            k
in
    if gl.ok then loop(k0) else SCENE_GLYPH_SPAN
end

// Glif konumu q (karakter q / 35, sutun, satir): (cx + sutun * olcek, y + satir * olcek) noktasi; cx eski dongunun
// karakter basina `cur_x + ilerleme` toplamidir.
fn glyph_cmd{q:nat | q < SCENE_LMAX}(tx: &SceneText, q: int(q)):<> DrawCmd = let
    val i = q / SCENE_GLYPH_SPAN
    val k = q - SCENE_GLYPH_SPAN * i
    val col = k / 7
    val row = k - 7 * col
in
    cmd_vertex(tx.cx + int2float_exact(col) * tx.scale, tx.y + int2float_exact(row) * tx.scale)
end

// Karakter i'ye girerken (i = ci + 1): x ilerlemesi eklenir, glif yuklenir (yukte yerinde).
fn char_enter{n,c,i:nat | i < n; n < c; c == UI_TEXT_CAP || c == UI_VALUE_CAP}(
    cap: int(c),
    n: int(n),
    i: int(i),
    tx: &SceneText,
    u: &UiState
):<!wrt> void =
    if i != tx.ci then let
        val () = tx.cx := tx.cx + tx.adv
        val () = tx.ci := i
    in
        tx.glyph := glyph_in(cap, n, i, u)
    end

// ===================== Ilkeller =====================

// Dolu daire (j. komutu, j < 25): renk, ucgen yelpazesi, merkez + 21 kose (son kose ilkini kapatir), son.
fn circle_cmd{j:nat | j < 25}(
    j: int(j),
    cx: float,
    cy: float,
    radius: float,
    r: float,
    g: float,
    b: float,
    a: float
):<> DrawCmd =
    if j = 0 then
        cmd_color4(r, g, b, a)
    else if j = 1 then
        cmd_begin(PrimTriangleFan())
    else if j = 2 then
        cmd_vertex(cx, cy)
    else if j < 24 then let
        val @(vx, vy) = circle_vertex(cx, cy, radius, j - 3)
    in
        cmd_vertex(vx, vy)
    end else
        cmd_end()

// ===================== Kenar cubugu bloklari (komutlar) =====================

// Zemin (sx, sy, sw, sh) ve sol kenar cizgisi; basligin nokta boyu.
fn dock_is_left(d: DockSide):<> bool =
    case+ d of
    | DockLeft() => true
    | DockRight() => false

fn head_cmd{p:nat}(rc: Rect, p: int(p), left: bool):<> DrawCmd =
    if p = 0 then
        cmd_state2d()
    else if p = 1 then
        cmd_fill(rc, 0.12f, 0.12f, 0.13f, 1.0f)
    else if p = 2 then
        if left then
            cmd_fill(@{x = rc.x + rc.w - 1.0f, y = rc.y, w = 1.0f, h = rc.h}, 0.22f, 0.22f, 0.25f, 1.0f)
        else
            cmd_fill(@{x = rc.x, y = rc.y, w = 1.0f, h = rc.h}, 0.22f, 0.22f, 0.25f, 1.0f)
    else
        cmd_point_size(2.0f)

// Yuzen acma dugmesi; fa = solma carpani (son 0.3 sn).
fn toggle_cmd{p:nat}(rc: Rect, fa: float, p: int(p)):<> DrawCmd =
    if p = 0 then
        cmd_state2d()
    else if p = 1 then
        cmd_fill(rc, 0.12f, 0.12f, 0.15f, 0.85f * fa)
    else if p = 2 then
        cmd_frame(rc, 0.0f, 0.55f, 0.95f, 0.95f * fa)
    else
        cmd_point_size(2.0f)

fn collapse_cmd{p:nat}(btn: Rect, p: int(p)):<> DrawCmd =
    if p = 0 then
        cmd_fill(btn, 0.18f, 0.18f, 0.22f, 1.0f)
    else if p = 1 then
        cmd_frame(btn, 0.35f, 0.35f, 0.40f, 1.0f)
    else
        cmd_point_size(1.5f)

// Baslik cizgisi ve gecerli renk ornegi.
fn rule_cc_cmd{p:nat}(fr: &SceneFrame, rule: Rect, p: int(p), u: &UiState):<> DrawCmd =
    if p = 0 then
        cmd_fill(rule, 0.2f, 0.2f, 0.22f, 1.0f)
    else if p = 1 then
        cmd_fill(current_color_rect(fr.sx), u.cur_r, u.cur_g, u.cur_b, 1.0f)
    else
        cmd_frame(current_color_rect(fr.sx), 0.5f, 0.5f, 0.55f, 1.0f)

// Renk ornegi: dolgu; secili ornekte 2 piksel kalin cerceve (dort dolu serit), digerlerinde ince cerceve.
fn swatch_cmd{p:nat}(bk: &SceneBlock, p: int(p)):<> DrawCmd = let
    val rc = bk.rc
    val t = 2.0f
    val fw = rc.w + t * 2.0f
in
    if p = 0 then
        cmd_fill(rc, bk.r, bk.g, bk.b, 1.0f)
    else if bk.on then
        if p = 1 then
            cmd_fill(@{x = rc.x - t, y = rc.y - t, w = fw, h = t}, 0.15f, 0.55f, 1.0f, 1.0f)
        else if p = 2 then
            cmd_fill(@{x = rc.x - t, y = rc.y + rc.h, w = fw, h = t}, 0.15f, 0.55f, 1.0f, 1.0f)
        else if p = 3 then
            cmd_fill(@{x = rc.x - t, y = rc.y, w = t, h = rc.h}, 0.15f, 0.55f, 1.0f, 1.0f)
        else
            cmd_fill(@{x = rc.x + rc.w, y = rc.y, w = t, h = rc.h}, 0.15f, 0.55f, 1.0f, 1.0f)
    else
        cmd_frame(rc, 0.3f, 0.3f, 0.35f, 1.0f)
end

// Ton cubugu: 37 dilimli dortgen seridi (dilim i: ton i/36, x = sol + ton * genislik; dilim basina renk + iki kose),
// cerceve ve imlec.
fn hue_cmd{p:nat}(rc: Rect, p: int(p), hue: float):<> DrawCmd =
    if p = 0 then
        cmd_begin(PrimQuadStrip())
    else if p <= 111 then let
        val q = p - 1
        val i = q / 3
        val k = q - 3 * i
        val h_val = nzf_div(int2float_exact(i), posf_lit(FL_36()))
    in
        if k = 0 then let
            val @(hr, hg, hb) = hsv_to_rgb(h_val, 1.0f, 1.0f)
        in
            cmd_color3(hr, hg, hb)
        end else let
            val vx = rc.x + h_val * rc.w
        in
            if k = 1 then
                cmd_vertex(vx, rc.y)
            else
                cmd_vertex(vx, rc.y + rc.h)
        end
    end else if p = 112 then
        cmd_end()
    else if p = 113 then
        cmd_frame(rc, 0.4f, 0.4f, 0.45f, 1.0f)
    else let
        val cursor_x = rc.x + hue * rc.w
    in
        cmd_fill(
            @{x = cursor_x - 2.0f, y = rc.y - 2.0f, w = 4.0f, h = rc.h + 4.0f},
            1.0f,
            1.0f,
            1.0f,
            1.0f
        )
    end

// SV kutusu: sol ust beyaz, sag ust saf ton (bk.r/g/b), alt kenar siyah; imlec (bk.px, bk.py) konumunda iki daire;
// alt cizgi.
fn sv_cmd{p:nat}(fr: &SceneFrame, bk: &SceneBlock, p: int(p)):<> DrawCmd = let
    val rc = bk.rc
in
    if p = 0 then
        cmd_begin(PrimQuads())
    else if p = 1 then
        cmd_color3(1.0f, 1.0f, 1.0f)
    else if p = 2 then
        cmd_vertex(rc.x, rc.y)
    else if p = 3 then
        cmd_color3(bk.r, bk.g, bk.b)
    else if p = 4 then
        cmd_vertex(rc.x + rc.w, rc.y)
    else if p = 5 then
        cmd_color3(0.0f, 0.0f, 0.0f)
    else if p = 6 then
        cmd_vertex(rc.x + rc.w, rc.y + rc.h)
    else if p = 7 then
        cmd_color3(0.0f, 0.0f, 0.0f)
    else if p = 8 then
        cmd_vertex(rc.x, rc.y + rc.h)
    else if p = 9 then
        cmd_end()
    else if p = 10 then
        cmd_frame(rc, 0.4f, 0.4f, 0.45f, 1.0f)
    else if p < 36 then
        circle_cmd(p - 11, bk.px, bk.py, 4.0f, 1.0f, 1.0f, 1.0f, 1.0f)
    else if p < 61 then
        circle_cmd(p - 36, bk.px, bk.py, 3.0f, 0.0f, 0.0f, 0.0f, 1.0f)
    else
        cmd_fill(sv_rule_rect(fr.sx, fr.sw), 0.2f, 0.2f, 0.22f, 1.0f)
end

// Kaydirici izi (bk.rc), dolu kisim (oran bk.r * genislik) ve basparmak (bk.px, bk.py; iki daire).
fn track_cmd{p:nat}(bk: &SceneBlock, p: int(p)):<> DrawCmd = let
    val rc = bk.rc
    val pct = bk.r
in
    if p = 0 then
        cmd_fill(rc, 0.18f, 0.18f, 0.20f, 1.0f)
    else if p = 1 then
        cmd_fill(@{x = rc.x, y = rc.y, w = pct * rc.w, h = rc.h}, 0.0f, 0.48f, 0.80f, 1.0f)
    else if p < 27 then
        circle_cmd(p - 2, bk.px, bk.py, 5.0f, 0.9f, 0.9f, 0.95f, 1.0f)
    else if p < 51 then
        circle_cmd(p - 27, bk.px, bk.py, 3.0f, 0.0f, 0.48f, 0.80f, 1.0f)
    else
        cmd_end()
end

fn panel_cmd{p:nat}(panel: Rect, p: int(p)):<> DrawCmd =
    if p = 0 then
        cmd_fill(panel, 0.10f, 0.10f, 0.11f, 1.0f)
    else if p = 1 then
        cmd_frame(panel, 0.28f, 0.28f, 0.32f, 1.0f)
    else
        cmd_point_size(1.5f)

fn reset_cmd{p:nat}(rr: Rect, p: int(p)):<> DrawCmd =
    if p = 0 then
        cmd_fill(rr, 0.18f, 0.18f, 0.20f, 1.0f)
    else
        cmd_frame(rr, 0.30f, 0.30f, 0.35f, 1.0f)

fn emphasis(on: bool):<> Emphasis = if on then EmphActive() else EmphIdle()

// Sekme renkleri: dolgu, kenar, yazi.
fn tab_fill(e: Emphasis):<> @(float, float, float) =
    case+ e of
    | EmphActive() => @(0.0f, 0.48f, 0.80f)
    | EmphIdle() => @(0.18f, 0.18f, 0.20f)

fn tab_edge(e: Emphasis):<> @(float, float, float) =
    case+ e of
    | EmphActive() => @(0.3f, 0.7f, 1.0f)
    | EmphIdle() => @(0.30f, 0.30f, 0.35f)

fn tab_ink(e: Emphasis):<> @(float, float, float) =
    case+ e of
    | EmphActive() => @(1.0f, 1.0f, 1.0f)
    | EmphIdle() => @(0.70f, 0.70f, 0.75f)

fn row_ink(e: Emphasis):<> @(float, float, float) =
    case+ e of
    | EmphActive() => @(1.0f, 1.0f, 1.0f)
    | EmphIdle() => @(0.82f, 0.82f, 0.86f)

// Sekme: dolgu, cerceve; etiketin nokta boyu (etiket sonraki metin blogudur).
fn tab_head_cmd{p:nat}(bk: &SceneBlock, p: int(p)):<> DrawCmd = let
    val e = emphasis(bk.on)
in
    if p = 0 then let
        val @(fr, fg, fb) = tab_fill(e)
    in
        cmd_fill(bk.rc, fr, fg, fb, 1.0f)
    end else if p = 1 then let
        val @(er, eg, eb) = tab_edge(e)
    in
        cmd_frame(bk.rc, er, eg, eb, 1.0f)
    end else
        cmd_point_size(1.3f)
end

// Secili satirin vurgu dolgusu (bos satirda zemin cizilmez) ve adin nokta boyu.
fn row_head_cmd{p:nat}(bk: &SceneBlock, p: int(p)):<> DrawCmd =
    if bk.on then
        if p = 0 then
            cmd_fill(bk.rc, 0.0f, 0.48f, 0.80f, 1.0f)
        else
            cmd_point_size(1.2f)
    else
        cmd_point_size(1.2f)

// Karo: zemin dolgusu (onizlemenin zemin rengi) ve cerceve (secili: vurgu rengi, 2 komut).
fn tile_head_cmd{p:nat}(bk: &SceneBlock, p: int(p)):<> DrawCmd =
    if p = 0 then
        cmd_fill(bk.rc, bk.r, bk.g, bk.b, 1.0f)
    else if bk.on then
        cmd_frame(bk.rc, 0.0f, 0.60f, 1.0f, 1.0f)
    else
        cmd_frame(bk.rc, 0.30f, 0.30f, 0.34f, 1.0f)

// 0xRRGGBB bayti -> [0, 1].
fn unit_byte(b: natLte(255)):<> float = nzf_div(int2float_exact(b), posf_of_pos(255))

// Karo onizlemesi: p. dikdortgen (kod: renk * 2^20 + x * 2^15 + y * 2^10 + (w - 1) * 2^5 + (h - 1); 32 x 32 hucre,
// hucre 1.5 piksel, karonun 1 piksel icinden).
fn tile_art_cmd{p:nat}(d: &SceneData, p: int(p), u: &UiState):<> DrawCmd = let
    val v = art_rect_at(u.active_group, d.bk.ix, p)
    val ci = v / 1048576
    val x = (v / 32768) mod 32
    val y = (v / 1024) mod 32
    val w = ((v / 32) mod 32) + 1
    val h = (v mod 32) + 1
    val rgb = art_color_at(u.active_group, d.bk.ix, ci)
    val r = unit_byte(rgb / 65536)
    val g = unit_byte((rgb / 256) mod 256)
    val b = unit_byte(rgb mod 256)
    val rc = d.bk.rc
in
    cmd_fill(
        @{
            x = rc.x + 1.0f + int2float_exact(x) * 1.5f,
            y = rc.y + 1.0f + int2float_exact(y) * 1.5f,
            w = int2float_exact(w) * 1.5f,
            h = int2float_exact(h) * 1.5f
        },
        r,
        g,
        b,
        1.0f
    )
end

// Ayarlar penceresinin arkasindaki golge (alfa bk.px): durum + tam pencere dolgusu.
fn shade_cmd{p:nat}(bk: &SceneBlock, p: int(p)):<> DrawCmd =
    if p = 0 then
        cmd_state2d()
    else
        cmd_fill(bk.rc, 0.0f, 0.0f, 0.0f, bk.px)

// Ayar dugmesi: zemin, cerceve ve uc cubuk (menu simgesi).
fn gear_cmd{p:nat}(rc: Rect, p: int(p)):<> DrawCmd =
    if p = 0 then
        cmd_fill(rc, 0.18f, 0.18f, 0.22f, 1.0f)
    else if p = 1 then
        cmd_frame(rc, 0.35f, 0.35f, 0.40f, 1.0f)
    else if p = 2 then
        cmd_fill(@{x = rc.x + 7.0f, y = rc.y + 6.0f, w = 14.0f, h = 2.0f}, 0.80f, 0.80f, 0.90f, 1.0f)
    else if p = 3 then
        cmd_fill(@{x = rc.x + 7.0f, y = rc.y + 11.0f, w = 14.0f, h = 2.0f}, 0.80f, 0.80f, 0.90f, 1.0f)
    else
        cmd_fill(@{x = rc.x + 7.0f, y = rc.y + 16.0f, w = 14.0f, h = 2.0f}, 0.80f, 0.80f, 0.90f, 1.0f)

// Renk onizlemesi: secilen renkle dolgu ve cerceve.
fn preview_cmd{p:nat}(bk: &SceneBlock, p: int(p)):<> DrawCmd =
    if p = 0 then
        cmd_fill(bk.rc, bk.r, bk.g, bk.b, 1.0f)
    else
        cmd_frame(bk.rc, 0.5f, 0.5f, 0.55f, 1.0f)

fn block_cmd{p:nat}(d: &SceneData, p: int(p), u: &UiState):<> DrawCmd =
    case+ d.bk.kind of
    | BkRule() => cmd_fill(d.bk.rc, d.bk.r, d.bk.g, d.bk.b, 1.0f)
    | BkHueBg() => hue_cmd(d.bk.rc, p, u.bg_h)
    | BkShade() => shade_cmd(d.bk, p)
    | BkGear() => gear_cmd(d.bk.rc, p)
    | BkPreview() => preview_cmd(d.bk, p)
    | BkHead() => head_cmd(d.bk.rc, p, dock_is_left(u.dock))
    | BkToggle() => toggle_cmd(d.bk.rc, d.bk.r, p)
    | BkCollapse() => collapse_cmd(d.bk.rc, p)
    | BkRuleCc() => rule_cc_cmd(d.fr, d.bk.rc, p, u)
    | BkSwatch() => swatch_cmd(d.bk, p)
    | BkHue() => hue_cmd(d.bk.rc, p, u.cur_h)
    | BkSv() => sv_cmd(d.fr, d.bk, p)
    | BkSliderHead() => cmd_point_size(1.2f)
    | BkSliderTrack() => track_cmd(d.bk, p)
    | BkPanel() => panel_cmd(d.bk.rc, p)
    | BkReset() => reset_cmd(d.bk.rc, p)
    | BkTabHead() => tab_head_cmd(d.bk, p)
    | BkRowHead() => row_head_cmd(d.bk, p)
    | BkTileHead() => tile_head_cmd(d.bk, p)
    | BkTileArt() => tile_art_cmd(d, p, u)

// Imlecin konumundaki komut (p < l). Metin blogu: renk, nokta ilkeli, glif noktalari, son.
fn cmd_at{g,p,l:nat | p < l; l <= SCENE_LMAX}(
    c: SceneCurAt(g, p, l),
    d: &SceneData,
    u: &UiState
):<> DrawCmd =
    if c.txt then
        if c.p = 0 then
            cmd_color3(d.tx.r, d.tx.g, d.tx.b)
        else if c.p = 1 then
            begin_points(d.tx.scale)
        else if c.p + 1 < c.l then
            glyph_cmd(d.tx, c.p - 2)
        else
            cmd_end()
    else
        block_cmd(d, c.p, u)

// ===================== Kenar cubugu bloklari (acilis) =====================

// Gizleme dugmesi dock'un en dis ucundadir: sag dock'ta sag kenar, sol dock'ta sol kenar (ayar dugmesi hemen icinde).
fn collapse_btn(fr: SceneFrame, u: &UiState):<> Rect =
    if dock_is_left(u.dock) then
        collapse_rect_l(fr.sx)
    else
        collapse_rect(fr.sx + fr.sw)

// Baslik: zemin, "MINEPAINT", daraltma dugmesi, ">>", baslik cizgisi + gecerli renk.
fn open_head{g:nat | g < 5}(
    fr: SceneFrame,
    g: int(g),
    d: &SceneData,
    u: &UiState
):<!wrt> Opened(g) =
    if g = 0 then
        cur_fixed(g, 4, bk_rect(BkHead(), @{x = fr.sx, y = fr.sy, w = fr.sw, h = fr.sh}), d)
    else if g = 1 then let
        val tx = (if dock_is_left(u.dock) then 80.0f else 20.0f): float
    in
        open_string(
            g,
            fr.sx + tx,
            17.0f,
            2.0f,
            "MINEPAINT",
            0.0f,
            0.6f,
            1.0f,
            d,
            u
        )
    end else if g = 2 then
        cur_fixed(g, 3, bk_rect(BkCollapse(), collapse_btn(fr, u)), d)
    else if g = 3 then let
        val btn = collapse_btn(fr, u)
    in
        open_string(
            g,
            btn.x + 1.0f,
            btn.y + 5.0f,
            2.0f,
            (if dock_is_left(u.dock) then "<<" else ">>"): string,
            0.80f,
            0.80f,
            0.90f,
            d,
            u
        )
    end else
        cur_fixed(g, 3, bk_rect(BkRuleCc(), header_rule_rect(fr.sx, fr.sw)), d)

fn open_swatch{g:nat | g < SCENE_NB}{i:nat | i < 12}(
    fr: SceneFrame,
    g: int(g),
    i: int(i),
    d: &SceneData,
    u: &UiState
):<!wrt> Opened(g) = let
    val rc = swatch_rect(fr.sx, i)
    val @(pr, pg, pb) = pal_get_color(i, u)
    val on = selection_is_at(u.active_swatch, i)
    val l = (if on then 5 else 2): [l:nat | l <= 5] int(l)
in
    cur_fixed(g, l, bk_make(BkSwatch(), rc, pr, pg, pb, 0.0f, 0.0f, on), d)
end

fn open_sv{g:nat | g < SCENE_NB}(
    fr: SceneFrame,
    g: int(g),
    d: &SceneData,
    u: &UiState
):<!wrt> Opened(g) = let
    val rc = sv_rect(fr.sx, fr.sw)
    val @(pure_r, pure_g, pure_b) = hsv_to_rgb(u.cur_h, 1.0f, 1.0f)
    val cx = rc.x + u.cur_s * rc.w
    val cy = rc.y + (1.0f - u.cur_v) * rc.h
in
    cur_fixed(g, 62, bk_make(BkSv(), rc, pure_r, pure_g, pure_b, cx, cy, false), d)
end

// Kaydirici s'nin dort blogu: nokta boyu, etiket, deger metni, iz + basparmak.
fn open_slider{g:nat | g < SCENE_NB}{q:nat | q < 32}(
    fr: SceneFrame,
    g: int(g),
    q: int(q),
    d: &SceneData,
    u: &UiState
):<!wrt> Opened(g) = let
    val s = q / 4
    val k = q - 4 * s
    val id = slider_id_at(s)
    val row_y = slider_row_y(s)
in
    if k = 0 then
        cur_fixed(g, 1, bk_rect(BkSliderHead(), rect0()), d)
    else if k = 1 then
        open_string(
            g,
            fr.sx + 20.0f,
            row_y,
            2.0f,
            slider_get_label(id, u),
            0.85f,
            0.85f,
            0.85f,
            d,
            u
        )
    else if k = 2 then
        open_value(g, slider_value_x(fr.sx, fr.sw), row_y, slider_get_val(id, u), d, u)
    else let
        val track = slider_track_rect(fr.sx, fr.sw, s)
        val pct = slider_get_pct(id, u)
        val thumb_x = track.x + pct * track.w
        val thumb_y = track.y + 2.0f
    in
        cur_fixed(
            g,
            52,
            bk_make(BkSliderTrack(), track, pct, 0.0f, 0.0f, thumb_x, thumb_y, false),
            d
        )
    end
end

// Firca paneli: zemin + cerceve, "FIRCALAR", RESET dugmesi ve etiketi.
fn open_panel{g:nat | 51 <= g; g < 55}(
    fr: SceneFrame,
    g: int(g),
    d: &SceneData,
    u: &UiState
):<!wrt> Opened(g) =
    if g = 51 then
        cur_fixed(g, 3, bk_rect(BkPanel(), brush_panel_rect(fr.sx, fr.sw, fr.sh)), d)
    else if g = 52 then
        open_string(g, fr.sx + 20.0f, 548.0f, 2.0f, "FIRCALAR", 0.65f, 0.65f, 0.70f, d, u)
    else if g = 53 then
        cur_fixed(g, 2, bk_rect(BkReset(), reset_rect(fr.sx, fr.sw)), d)
    else let
        val rr = reset_rect(fr.sx, fr.sw)
    in
        open_string(g, rr.x + 6.0f, rr.y + 5.0f, 2.0f, "RESET", 0.90f, 0.90f, 0.95f, d, u)
    end

// Sekme t'nin iki blogu: dolgu/cerceve/nokta boyu ve ortalanmis etiket (genislik font ilerlemesinden: text_width).
fn open_tab{g:nat | g < SCENE_NB}{q:nat | q < 16}(
    fr: SceneFrame,
    g: int(g),
    q: int(q),
    d: &SceneData,
    u: &UiState
):<!wrt> Opened(g) = let
    val t = q / 2
    val k = q - 2 * t
    val rc = tab_rect(fr.sx, u.dock_w, t)
    val on = brush_group_to_int(u.active_group) = t
in
    if k = 0 then
        cur_fixed(g, 3, bk_make(BkTabHead(), rc, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, on), d)
    else let
        val label = tab_label(brush_group_at(t))
        // Etiket uzunlugu tipli hava kilidinden (sinirli strlen, [k:nat]); size_t -> int daraltmasi yok.
        // Sekme yeterince genisse (dock genisleyince) etiket 2 kat olcekle, degilse 1 olcekle ve ortalanir.
        val big = rc.w >= 60.0f
        val sc = (if big then 2.0f else 1.0f): float
        val txt_w = text_width(airlock_cstr_len(label), sc)
        val tx = rc.x + nzf_div(rc.w - txt_w, posf_lit(FL_2()))
        val @(ir, ig, ib) = tab_ink(emphasis(on))
        val ty = (if big then 5.0f else 8.0f): float
    in
        open_string(g, tx, rc.y + ty, sc, label, ir, ig, ib, d, u)
    end
end

// Firca karosu (q / 2 = yuva) iki blok: zemin + cerceve, onizleme dikdortgenleri. Yuva sutun/satira dock genisliginden
// (tile_cols) bolunur; firca indeksi = kaydirma + yuva (< firca sayisi, degilse sahne biter).
fn open_row{g:nat | g < SCENE_NB}{q:nat | q < SCENE_NB}(
    fr: SceneFrame,
    g: int(g),
    q: int(q),
    d: &SceneData,
    u: &UiState
):<!wrt> Opened(g) = let
    val slot = q / 2
    val k = q - 2 * slot
    val grp = u.active_group
    val nbrush = brush_count(grp)
    val vis = list_slots(u.panel_h, u.dock_w)
in
    if slot < vis then let
        val i = u.brush_scroll + slot
    in
        if i < nbrush then let
            val cols = tile_cols(u.dock_w)
            val @(ok_c, col) = ix_try(slot mod cols, 16)
            val @(ok_r, row) = ix_try(slot / cols, 3610)
            val rc = brush_tile_rect(fr.sx, col, row)
            val on = selection_is_at(u.active_brush, i)
            val bg = art_bg_at(grp, i)
        in
            if k = 0 then
                cur_fixed(
                    g,
                    2,
                    bk_tile(
                        BkTileHead(),
                        rc,
                        i,
                        unit_byte(bg / 65536),
                        unit_byte((bg / 256) mod 256),
                        unit_byte(bg mod 256),
                        on
                    ),
                    d
                )
            else let
                val n = art_count_at(grp, i)
            in
                cur_fixed(g, n, bk_tile(BkTileArt(), rc, i, 0.0f, 0.0f, 0.0f, on), d)
            end
        end else
            cur_end()
    end else
        cur_end()
end

// Hex alani metni: duzenlenmiyorsa arkaplanin "#RRGGBB"si, duzenleniyorsa yazilan basamaklar ve imlec ("_").
fn hex_print(u: &UiState, n: HexLen, editing: bool, v: HexVal):<!wrt> FmtLen =
    if not(editing) then
        mp_snprintf_i(u.txt, UI_TEXT_CAP, "#%06X", v)
    else if n = 0 then
        mp_snprintf_i(u.txt, UI_TEXT_CAP, "#_%.0d", v)
    else if n = 1 then
        mp_snprintf_i(u.txt, UI_TEXT_CAP, "#%X_", v)
    else if n = 2 then
        mp_snprintf_i(u.txt, UI_TEXT_CAP, "#%02X_", v)
    else if n = 3 then
        mp_snprintf_i(u.txt, UI_TEXT_CAP, "#%03X_", v)
    else if n = 4 then
        mp_snprintf_i(u.txt, UI_TEXT_CAP, "#%04X_", v)
    else if n = 5 then
        mp_snprintf_i(u.txt, UI_TEXT_CAP, "#%05X_", v)
    else
        mp_snprintf_i(u.txt, UI_TEXT_CAP, "#%06X", v)

fn open_hex{g:nat | g < SCENE_NB}(
    g: int(g),
    x: float,
    y: float,
    dock: bool,
    d: &SceneData,
    u: &UiState
):<!wrt> [l:nat | l <= SCENE_LMAX] SceneCurAt(g, 0, l) = let
    // Duzenlenen alan bu alansa yazilan basamaklar, degilse ilgili rengin (dock: firca rengi, ayarlar: arkaplan) hex'i.
    val editing = u.hex_edit && (u.hex_dock = dock)
    val col = (if dock then hex_of_rgb(u.cur_r, u.cur_g, u.cur_b) else hex_of_rgb(u.bg_r, u.bg_g, u.bg_b)): HexVal
    val v = (if editing then u.hex_val else col): HexVal
    val w = hex_print(u, u.hex_len, editing, v)
    val () = if w >= UI_TEXT_CAP then note_text_clip(u)
    val n = text_len(u.txt, UI_TEXT_CAP)
    val first = glyph_columns(char2u2int0(text_at(u.txt, 0)))
in
    cur_text(g, UI_TEXT_CAP, n, first, x, y, 2.0f, 1.0f, 1.0f, 1.0f, d)
end

fn tab_block{g:nat | g < SCENE_NB}(g: int(g), rc: Rect, on: bool, d: &SceneData):<!wrt> Opened(g) =
    cur_fixed(g, 3, bk_make(BkTabHead(), rc, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, on), d)

// Kenar cubugu programi: blok g (g < SCENE_ROW0 sabit bolumler, sonrasi firca listesi).
fn open_sidebar{g:nat | g < SCENE_NB}(
    fr: SceneFrame,
    g: int(g),
    d: &SceneData,
    u: &UiState
):<!wrt> Opened(g) =
    if g < 5 then
        open_head(fr, g, d, u)
    else if g < 17 then
        open_swatch(fr, g, g - 5, d, u)
    else if g = 17 then
        cur_fixed(g, 115, bk_rect(BkHue(), hue_rect(fr.sx, fr.sw)), d)
    else if g = 18 then
        open_sv(fr, g, d, u)
    else if g < 51 then
        open_slider(fr, g, g - 19, d, u)
    else if g < 55 then
        open_panel(fr, g, d, u)
    else if g < 71 then
        open_tab(fr, g, g - 55, d, u)
    else if g = 71 then
        tab_block(g, hex_rect(fr.sx), u.hex_edit && u.hex_dock, d)
    else if g < SCENE_ROW0 then let
        val rc = hex_rect(fr.sx)
    in
        open_hex(g, rc.x + 10.0f, rc.y + 5.0f, true, d, u)
    end
    else
        open_row(fr, g, g - SCENE_ROW0, d, u)

// Yuzen dugme: dugme blogu ve "<<".
fn open_toggle{g:nat | g < SCENE_NB}(
    fr: SceneFrame,
    g: int(g),
    d: &SceneData,
    u: &UiState
):<!wrt> Opened(g) =
    if g = 0 then
        cur_fixed(
            g,
            4,
            bk_make(BkToggle(), toggle_rect(fr.sx), fr.sw, 0.0f, 0.0f, 0.0f, 0.0f, false),
            d
        )
    else if g = 1 then let
        val rc = toggle_rect(fr.sx)
    in
        open_string(
            g,
            rc.x + 6.0f,
            rc.y + 7.0f,
            1.3f,
            (if dock_is_left(u.dock) then ">>" else "<<"): string,
            0.3f,
            0.8f,
            1.0f,
            d,
            u
        )
    end else
        cur_end()

fn open_gear{g:nat | g < SCENE_NB}(
    fr: SceneFrame,
    g: int(g),
    d: &SceneData
):<!wrt> Opened(g) =
    if g = 0 then
        cur_fixed(g, 5, bk_rect(BkGear(), gear_rect(fr.sx)), d)
    else
        cur_end()

// Metin (1.0 olcek) bir dugme/satir icinde: sol ust (rc.x + dx, rc.y + 8).
fn btn_label{g:nat | g < SCENE_NB}(
    g: int(g),
    rc: Rect,
    dx: float,
    s: string,
    on: bool,
    d: &SceneData,
    u: &UiState
):<!wrt> Opened(g) = let
    val @(ir, ig, ib) = tab_ink(emphasis(on))
in
    open_string(g, rc.x + dx, rc.y + 5.0f, 2.0f, s, ir, ig, ib, d, u)
end

// Ayarlar penceresi programi (anthracite bicimi: solda kategori listesi, sagda secili kategorinin ayrintisi):
// fr.sx, fr.sy panel kokeni, fr.sw, fr.sh pencere boyutu. Bloklar 0..9 ortak, 10.. sayfaya gore.
fn open_settings{g:nat | g < SCENE_NB}(
    fr: SceneFrame,
    g: int(g),
    d: &SceneData,
    u: &UiState
):<!wrt> Opened(g) = let
    val ox = fr.sx
    val oy = fr.sy
    val left = dock_is_left(u.dock)
    val page = u.set_page
in
    if g = 0 then
        cur_fixed(
            g,
            2,
            bk_make(BkShade(), @{x = 0.0f, y = 0.0f, w = fr.sw, h = fr.sh}, 0.0f, 0.0f, 0.0f, 0.55f, 0.0f, false),
            d
        )
    else if g = 1 then
        cur_fixed(g, 3, bk_rect(BkPanel(), set_rect(SpPanel(), ox, oy)), d)
    else if g = 2 then
        open_string(g, ox + 20.0f, oy + 17.0f, 2.0f, "AYARLAR", 0.0f, 0.6f, 1.0f, d, u)
    else if g = 3 then
        tab_block(g, set_rect(SpClose(), ox, oy), false, d)
    else if g = 4 then
        btn_label(g, set_rect(SpClose(), ox, oy), 5.0f, "KAPAT", false, d, u)
    else if g = 5 then
        tab_block(g, set_rect(SpNav0(), ox, oy), page = 0, d)
    else if g = 6 then
        btn_label(g, set_rect(SpNav0(), ox, oy), 12.0f, "DOCK", page = 0, d, u)
    else if g = 7 then
        tab_block(g, set_rect(SpNav1(), ox, oy), page = 1, d)
    else if g = 8 then
        btn_label(g, set_rect(SpNav1(), ox, oy), 12.0f, "ARKAPLAN", page = 1, d, u)
    else if g = 9 then
        cur_fixed(
            g,
            1,
            bk_make(BkRule(), set_rect(SpRule(), ox, oy), 0.28f, 0.28f, 0.32f, 0.0f, 0.0f, false),
            d
        )
    else if page = 0 then
        (* Dock sayfasi: konum secimi ve genislik notu. *)
        if g = 10 then
            open_string(g, ox + 184.0f, oy + 68.0f, 2.0f, "DOCK KONUMU", 0.80f, 0.80f, 0.86f, d, u)
        else if g = 11 then
            tab_block(g, set_rect(SpDockL(), ox, oy), left, d)
        else if g = 12 then
            btn_label(g, set_rect(SpDockL(), ox, oy), 20.0f, "SOL", left, d, u)
        else if g = 13 then
            tab_block(g, set_rect(SpDockR(), ox, oy), not(left), d)
        else if g = 14 then
            btn_label(g, set_rect(SpDockR(), ox, oy), 20.0f, "SAG", not(left), d, u)
        else if g = 15 then
            open_string(
                g,
                ox + 184.0f,
                oy + 108.0f,
                1.0f,
                "GENISLIK ICIN DOCK KENARINI SURUKLE",
                0.55f,
                0.55f,
                0.60f,
                d,
                u
            )
        else
            cur_end()
    else if g = 10 then
        open_string(g, ox + 184.0f, oy + 68.0f, 2.0f, "ARKAPLAN RENGI", 0.80f, 0.80f, 0.86f, d, u)
    else if g = 11 then
        cur_fixed(g, 115, bk_rect(BkHueBg(), set_rect(SpHue(), ox, oy)), d)
    else if g = 12 then let
        val rc = set_rect(SpSv(), ox, oy)
        val @(pure_r, pure_g, pure_b) = hsv_to_rgb(u.bg_h, 1.0f, 1.0f)
        val cx = rc.x + u.bg_s * rc.w
        val cy = rc.y + (1.0f - u.bg_v) * rc.h
    in
        cur_fixed(g, 61, bk_make(BkSv(), rc, pure_r, pure_g, pure_b, cx, cy, false), d)
    end else if g = 13 then
        cur_fixed(
            g,
            2,
            bk_make(BkPreview(), set_rect(SpPreview(), ox, oy), u.bg_r, u.bg_g, u.bg_b, 0.0f, 0.0f, false),
            d
        )
    else if g = 14 then
        tab_block(g, set_rect(SpHex(), ox, oy), u.hex_edit && not(u.hex_dock), d)
    else if g = 15 then let
        val rc = set_rect(SpHex(), ox, oy)
    in
        open_hex(g, rc.x + 6.0f, rc.y + 5.0f, false, d, u)
    end else if g = 16 then
        open_string(g, ox + 306.0f, oy + 225.0f, 2.0f, "ELLE DEGISTIR", 0.55f, 0.55f, 0.60f, d, u)
    else
        cur_end()
end

fn open_at{g:nat | g <= SCENE_NB}(g: int(g), d: &SceneData, u: &UiState):<!wrt> Opened(g) = let
    val fr = d.fr
in
    if g < SCENE_NB then
        case+ fr.kind of
        | SkSidebar() => open_sidebar(fr, g, d, u)
        | SkToggle() => open_toggle(fr, g, d, u)
        | SkLabel() => cur_end()
        | SkSettings() => open_settings(fr, g, d, u)
        | SkGear() => open_gear(fr, g, d)
    else
        cur_end()
end

// Blok g'den sonraki blok: kenar cubugu sirayla, yuzen dugme iki blok, tek metin tek blok.
fn next_g{g:nat | g < SCENE_NB}(
    fr: &SceneFrame,
    g: int(g)
):<> [g2:int | g < g2; g2 <= SCENE_NB] int(g2) =
    case+ fr.kind of
    | SkSidebar() => g + 1
    | SkToggle() => if g = 0 then 1 else SCENE_NB
    | SkLabel() => SCENE_NB
    | SkSettings() => g + 1
    | SkGear() => SCENE_NB

// ===================== Imlec ilerlemesi =====================

fn with_p{g,p,l,p2:nat | p2 <= l}(c: SceneCurAt(g, p, l), p2: int(p2)):<> SceneCurAt(g, p2, l) =
    @{g = c.g, p = p2, l = c.l, txt = c.txt, tcap = c.tcap, tlen = c.tlen}

typedef Settled(m:int) =
    [g2,p2,l2:nat |
        g2 <= SCENE_NB;
        p2 <= l2;
        l2 <= SCENE_LMAX;
        g2 < SCENE_NB || l2 == 0;
        p2 < l2 || g2 == SCENE_NB;
        (SCENE_NB - g2) * (SCENE_LMAX + 1) + l2 - p2 <= m
    ] SceneCurAt(g2, p2, l2)

// Imleci bir sonraki komuta ya da sona tasir (olcu azalmaz). Metin blogunda kurulu olmayan glif bitleri atlanir:
// karakterin kalan konumlarinda kurulu bit yoksa imlec sonraki karakterin basina (ya da son komuta) gecer; bos blok
// sonraki bloga gecer.
fun settle
    {g,p,l:nat | g <= SCENE_NB; p <= l; l <= SCENE_LMAX; g < SCENE_NB || l == 0}
    .<(SCENE_NB-g)*(SCENE_LMAX+1)+l-p>.
(
    c: SceneCurAt(g, p, l),
    d: &SceneData,
    u: &UiState
):<!wrt> Settled((SCENE_NB - g) * (SCENE_LMAX + 1) + l - p) =
    if c.p < c.l then
        if c.txt then
            if c.p < 2 then
                c
            else if c.p + 1 < c.l then let
                val q = c.p - 2
                val i = q / SCENE_GLYPH_SPAN
                val k = q - SCENE_GLYPH_SPAN * i
                val () = char_enter(c.tcap, c.tlen, i, d.tx, u)
                val k2 = next_bit(d.tx.glyph, k)
            in
                if k2 < SCENE_GLYPH_SPAN then
                    with_p(c, c.p + (k2 - k))
                else
                    settle(with_p(c, c.p + (SCENE_GLYPH_SPAN - k)), d, u)
            end else
                c
        else
            c
    else if c.g < SCENE_NB then
        settle(open_at(next_g(d.fr, c.g), d, u), d, u)
    else
        c

fn pack
    {g,p,l:nat |
        g <= SCENE_NB;
        p <= l;
        l <= SCENE_LMAX;
        g < SCENE_NB || l == 0;
        p < l || g == SCENE_NB
    }
(c: SceneCurAt(g, p, l)):<> SceneCur((SCENE_NB - g) * (SCENE_LMAX + 1) + l - p) = (SceneLeft() | c)

fn data_init(fr: SceneFrame, d: &SceneData):<!wrt> void =
    d := @{fr = fr, bk = bk_rect(BkHead(), rect0()), tx = tx_none()}

// ===================== Yuz =====================

implement scene_data_none() =
    @{
        fr = @{kind = SkLabel(), sx = 0.0f, sy = 0.0f, sw = 0.0f, sh = 0.0f},
        bk = bk_rect(BkHead(), rect0()),
        tx = tx_none()
    }

// Panel yuksekligi kayitli durumdan (panel_layout_try); on kosulu yoktur: her yukseklik cizilebilir (list_visible en
// az 1 satir verir; kisa panelde dikdortgen yukseklikleri negatif olur).
implement scene_sidebar_begin(sx, sy, sw, d, u) = let
    val () =
        data_init(@{kind = SkSidebar(), sx = sx, sy = sy, sw = sw, sh = int2float_exact(u.panel_h)}, d)
in
    pack(settle(open_at(0, d, u), d, u))
end

implement scene_toggle_begin(win_w, cur_time, d, u) = let
    val dt = g0float_sub_double(cur_time, u.edge_hover_time)
    val () =
        data_init(
            @{
                kind = SkToggle(),
                sx = (if dock_is_left(u.dock) then 44.0f else win_w): float,
                sy = 0.0f,
                sw = toggle_alpha(dt),
                sh = 0.0f
            },
            d
        )
in
    if widgets_sidebar_shown(u) then
        pack(cur_end())
    else if toggle_window_open(dt) then
        pack(settle(open_at(0, d, u), d, u))
    else
        pack(cur_end())
end

implement scene_gear_begin(gx, d, u) = let
    val () = data_init(@{kind = SkGear(), sx = gx, sy = 0.0f, sw = 0.0f, sh = 0.0f}, d)
in
    pack(settle(open_at(0, d, u), d, u))
end

implement scene_settings_begin(win_w, win_h, d, u) = let
    val @(ok_w, w) = screen_extent_try(win_w)
    val @(ok_h, h) = screen_extent_try(win_h)
in
    if ok_w * ok_h then let
        val () =
            data_init(
                @{
                    kind = SkSettings(),
                    sx = int2float_exact(settings_origin(w, 560)),
                    sy = int2float_exact(settings_origin(h, 300)),
                    sw = int2float_exact(w),
                    sh = int2float_exact(h)
                },
                d
            )
    in
        pack(settle(open_at(0, d, u), d, u))
    end else
        pack(cur_end())
end

implement scene_string_begin(x, y, scale, s, r, g, b, d, u) = let
    val () = data_init(@{kind = SkLabel(), sx = x, sy = y, sw = scale, sh = 0.0f}, d)
in
    pack(settle(open_string(0, x, y, scale, s, r, g, b, d, u), d, u))
end

implement scene_pending(c) = let
    val (_ | r) = c
in
    r.p < r.l
end

implement scene_next(c, d, u) = let
    val (_ | r) = c
    val cmd = cmd_at(r, d, u)
in
    @(cmd, pack(settle(with_p(r, r.p + 1), d, u)))
end
