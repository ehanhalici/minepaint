// src/ui/scene.dats
// Kenar cubugu sahnesi (SAF, etki tipiyle; yuz ui/scene.sats): her islev `:<>` ya da `:<!wrt>`'dir. Sahne bir imlectir
// (kucuk indeksli SceneCur + kabugun odunc verdigi yuk SceneData): blok acilisi (open_*) blogun yerlesimini bir kez
// hesaplayip yuke yazar (dinamik yazida hex / deger metnini arayuz durumunun metin tamponuna bicimler); komut (cmd_at)
// imlecin konumundan O(1) hesaplanir; settle imleci bir sonraki komuta (bos blok ve yazi parcalarinin bos konumlari
// atlanarak) ya da sona tasir. Ekranda yazi yoktur: her metin ui/text_art'in vektor parcalaridir (ucgen + kenar seridi). Geometri yalniz layout.sats islevlerinden gelir; isabet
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
staload "ui/text_art.sats"
staload "gfx/draw_cmd.sats"
staload "ui/scene.sats"
staload "sys/nzfloat.sats"

// ===================== Komut kuruculari =====================

// Konum komutu (renk alanlari 0) ve renk komutu (konum alanlari 0); kullanilmayan alan hep 0.
fn cmd_at(t: CmdTag, p: Prim, x0: float, y0: float):<> DrawCmd =
    @{tag = t, prim = p, x0 = x0, y0 = y0, x1 = 0.0f, y1 = 0.0f, r = 0.0f, g = 0.0f, b = 0.0f, a = 0.0f}

fn cmd_rgba(t: CmdTag, r: float, g: float, b: float, a: float):<> DrawCmd =
    @{tag = t, prim = PrimQuads(), x0 = 0.0f, y0 = 0.0f, x1 = 0.0f, y1 = 0.0f, r = r, g = g, b = b, a = a}

implement cmd_state2d() = cmd_at(CmdState2D(), PrimQuads(), 0.0f, 0.0f)

fn quad(t: CmdTag, rc: Rect, r: float, g: float, b: float, a: float):<> DrawCmd = @{
    tag = t, prim = PrimQuads(), x0 = rc.x, y0 = rc.y,
    x1 = g0float_add_float(rc.x, rc.w), y1 = g0float_add_float(rc.y, rc.h), r = r, g = g, b = b, a = a
}

implement cmd_fill(rc, r, g, b, a) = quad(CmdFill(), rc, r, g, b, a)

implement cmd_frame(rc, r, g, b, a) = quad(CmdFrame(), rc, r, g, b, a)

implement cmd_begin(p) = cmd_at(CmdBegin(), p, 0.0f, 0.0f)

implement cmd_color3(r, g, b) = cmd_rgba(CmdColor3(), r, g, b, 0.0f)

implement cmd_color4(r, g, b, a) = cmd_rgba(CmdColor4(), r, g, b, a)

implement cmd_vertex(x, y) = cmd_at(CmdVertex(), PrimQuads(), x, y)

implement cmd_vertex_c(x, y, r, g, b, a) =
    @{tag = CmdVertexC(), prim = PrimQuads(), x0 = x, y0 = y, x1 = 0.0f, y1 = 0.0f, r = r, g = g, b = b, a = a}

implement cmd_end() = cmd_at(CmdEnd(), PrimQuads(), 0.0f, 0.0f)

implement cmd_tex_on() = cmd_at(CmdTexOn(), PrimQuads(), 0.0f, 0.0f)

implement cmd_vertex_t(x, y, s, t) =
    @{tag = CmdVertexT(), prim = PrimQuads(), x0 = x, y0 = y, x1 = 0.0f, y1 = 0.0f, r = s, g = t, b = 0.0f, a = 0.0f}

// ===================== Blok kuruculari =====================

fn rect0():<> Rect = @{x = 0.0f, y = 0.0f, w = 0.0f, h = 0.0f}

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
        r = 0.0f,
        g = 0.0f,
        b = 0.0f,
        hw = 0.0f,
        cx = 0.0f,
        cy = 0.0f,
        ci = 0,
        pc = piece_blank(),
        plen = 0,
        adv = 0.0f,
        src = RunLabel(),
        lbl = label_at(0)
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

// ===================== Yazi: vektor parcalar =====================
// Ekranda yazi motoru yoktur: her metin derleme zamaninda Noto Sans'tan uretilmis parcalarin (ui/text_art.sats)
// ucgenleri ve kenar seritleridir. Sabit etiket parca tablosundan (kalem + kerning ofsetleri), dinamik metin (kaydirici
// degeri "%.2f", hex alani) tampon baytlarindan glif glif dizilir. Tablo degerleri ART_OFF ofsetlidir (ArtCoord).

typedef Ink = @(float, float, float)

// Kenar seridinin yari genisligi: serit 1 fiziksel piksel = 4 / q mantiksal pikseldir; yarisi 2 / q, normal birimi
// (8192) basina 1 / (4096 q). Dolgu ic kenari (kose - normal * yarim), serit ic kenardan (alfa 1) dis kenara
// (kose + normal * yarim, alfa 0) gider: gercek kontur seridin ortasindadir.
fn strip_hw(q: ScaleQ):<> float = nzf_div(1.0f, posf_of_pos(4096 * q))

// Parcanin i. kosesi, normal boyunca f kadar kaydirilmis: (ox, oy) + kose / 16 + normal * f.
fn piece_point{t,c,v:nat}(pc: TextPiece(t, c, v), i: natLt(v), ox: float, oy: float, f: float):<> @(float, float) = let
    val @(xy, nr) = piece_vtx(pc, i)
    val px = xy / 32768
    val py = xy mod 32768
    val nx = nr / 32768
    val ny = nr mod 32768
in
    @(
        ox + int2float_exact(px - 16384) * 0.0625f + int2float_exact(nx - 8192) * f,
        oy + int2float_exact(py - 16384) * 0.0625f + int2float_exact(ny - 8192) * f
    )
end

// Dolgu ucgeninin k. kosesi (ic kenar).
fn piece_fill_cmd{t,c,v:nat}(pc: TextPiece(t, c, v), k: natLt(3 * t), tx: &SceneText):<> DrawCmd = let
    val @(x, y) = piece_point(pc, piece_tri_v(pc, k), tx.cx, tx.cy, ~tx.hw)
in
    cmd_vertex(x, y)
end

// Kontur seridinin e. elemani (kose a + e / 2; cift e ic kenar alfa 1, tek e dis kenar alfa 0).
fn strip_vtx_cmd{t,c,v:nat | v <= TEXT_PIECE_SPAN}{a,e:nat | a + e / 2 < v}(
    pc: TextPiece(t, c, v),
    a: int(a),
    e: int(e),
    tx: &SceneText
):<> DrawCmd = let
    val @(f, al) = (if e mod 2 = 0 then @(~tx.hw, 1.0f) else @(tx.hw, 0.0f)): @(float, float)
    val @(x, y) = piece_point(pc, a + e / 2, tx.cx, tx.cy, f)
in
    cmd_vertex_c(x, y, tx.r, tx.g, tx.b, al)
end

// Kontur j'nin blogu (kose araligi [a, b), n = b - a): 0 serit basi, 1..2n kose cifti, 2n + 1..2n + 2 ilk kose
// (kapanis), 2n + 3 son.
fn contour_cmd{t,c,v:nat | v <= TEXT_PIECE_SPAN}{o:int}(pc: TextPiece(t, c, v), j: natLt(c), off: int(o), tx: &SceneText):<> DrawCmd = let
    val @(a, b) = piece_contour(pc, j)
    val n = b - a
in
    if off <= 0 then
        cmd_begin(PrimTriangleStrip())
    else if off <= 2 * n then
        strip_vtx_cmd(pc, a, off - 1, tx)
    else if off <= 2 * n + 2 then
        strip_vtx_cmd(pc, a, off - 1 - 2 * n, tx)
    else
        cmd_end()
end

// Kontur j'nin parca blogundaki ilk konumu: dolgudan (3 + 3 t) sonra onceki konturlarin bloklari (2 kose + 4).
fn contour_base{t,c,v:nat | 3 + 3 * t + 2 * v + 4 * c <= TEXT_PIECE_SPAN}(pc: TextPiece(t, c, v), j: natLt(c)):<> int = let
    val @(a, _) = piece_contour(pc, j)
in
    3 + 3 * piece_ntri(pc) + 2 * a + 4 * j
end

// k konumunu iceren kontur: blogu k'dan once baslayan en buyuk j (j azalarak aranir; kontur sayisi kucuk).
fun contour_of{t,c,v:nat | 3 + 3 * t + 2 * v + 4 * c <= TEXT_PIECE_SPAN}{j:nat | j < c} .<j>. (
    pc: TextPiece(t, c, v),
    k: int,
    j: int(j)
):<> natLt(c) =
    if j = 0 then 0 else if contour_base(pc, j) <= k then j else contour_of(pc, k, j - 1)

// Parca blogunun k. komutu (k < piece_len = 3 + 3 t + 2 v + 4 c): renk, ucgen basi, 3 t dolgu kosesi, son, kontur
// bloklari.
fn piece_cmd{t,c,v:nat | 3 + 3 * t + 2 * v + 4 * c <= TEXT_PIECE_SPAN; 0 < c}{k:nat | k < TEXT_PIECE_SPAN}(
    pc: TextPiece(t, c, v),
    k: int(k),
    tx: &SceneText
):<> DrawCmd = let
    val f0 = 2 + 3 * piece_ntri(pc)
in
    if k = 0 then
        cmd_color4(tx.r, tx.g, tx.b, 1.0f)
    else if k = 1 then
        cmd_begin(PrimTriangles())
    else if k < f0 then
        piece_fill_cmd(pc, k - 2, tx)
    else if k = f0 then
        cmd_end()
    else let
        val j = contour_of(pc, k, piece_ncontour(pc) - 1)
        val @(a, _) = piece_contour(pc, j)
    in
        contour_cmd(pc, j, k - (f0 + 1 + 2 * a + 4 * j), tx)
    end
end

// Dinamik tamponun i. bayti (cap tamponu secer).
fn buf_byte{n,c,i:nat | i < n; n < c; c == UI_TEXT_CAP || c == UI_VALUE_CAP}(
    cap: int(c),
    n: int(n),
    i: int(i),
    u: &UiState
):<> int =
    if cap = UI_TEXT_CAP then
        char2u2int0(text_at(u.txt, i))
    else
        char2u2int0(text_at(u.vtxt, i))

// Etiketin i. parcasi: koken etiket kokenine gore tablodan. i imlecin parca indeksidir (tlen = label_n, acilista);
// karsilastirma yalniz indeksi tipte etiketin parca sayisina baglar.
fn label_load{i:nat}(i: int(i), tx: &SceneText):<!wrt> void = let
    val l = tx.lbl
in
    if i < label_n(l) then let
        val @(pc, dx, dy) = label_piece(l, i)
        val () = tx.cx := tx.x + int2float_exact(dx - ART_OFF) * 0.0625f
        val () = tx.cy := tx.y + int2float_exact(dy - ART_OFF) * 0.0625f
        val () = tx.pc := pc
    in
        tx.plen := piece_len(pc)
    end else
        tx.plen := 0
end

// Tamponun bayti: glif (kokeni onceki glifin kokeni + ilerlemesi). Glifi olmayan bayt bos parcadir (cizilmez, yer
// kaplamaz).
fn buf_load(b: int, tx: &SceneText):<!wrt> void = let
    val @(ok, pc, adv) = glyph_of_byte(b)
    val () = tx.cx := tx.cx + tx.adv
    val () = tx.pc := pc
    val () = tx.adv := int2float_exact(adv - ART_OFF) * 0.0625f
in
    if ok then tx.plen := piece_len(pc) else tx.plen := 0
end

// Parca i'ye girerken (i != ci): parca yuklenir (yukte yerinde). Dizi acilisinda ci = n (gecersiz indeks).
fn piece_enter{n,c,i:nat | i < n; n < c; c == UI_TEXT_CAP || c == UI_VALUE_CAP}(
    cap: int(c),
    n: int(n),
    i: int(i),
    tx: &SceneText,
    u: &UiState
):<!wrt> void =
    if i != tx.ci then let
        val () = tx.ci := i
    in
        case+ tx.src of
        | RunLabel() => label_load(i, tx)
        | RunBuf() => buf_load(buf_byte(cap, n, i, u), tx)
    end

// Yazi dizisi: n parca (tamponda cap kapasite; etikette UI_TEXT_CAP) -> TEXT_PIECE_SPAN * n konum; ilk parca yuklenir.
// Koken (x, y): sol kenar ve taban cizgisi.
fn cur_run{g:nat | g < SCENE_NB}{n,c:nat | n < c; c == UI_TEXT_CAP || c == UI_VALUE_CAP}(
    g: int(g),
    cap: int(c),
    n: int(n),
    src: RunSrc,
    lbl: TextLabelAny,
    x: float,
    y: float,
    ink: Ink,
    d: &SceneData,
    u: &UiState
):<!wrt> SceneCurAt(g, 0, TEXT_PIECE_SPAN * n) = let
    val () = d.tx := @{
        x = x,
        y = y,
        r = ink.0,
        g = ink.1,
        b = ink.2,
        hw = strip_hw(u.scale),
        cx = x,
        cy = y,
        ci = n,
        pc = piece_blank(),
        plen = 0,
        adv = 0.0f,
        src = src,
        lbl = lbl
    }
    val () = if n > 0 then piece_enter(cap, n, 0, d.tx, u)
in
    @{g = g, p = 0, l = TEXT_PIECE_SPAN * n, txt = true, tcap = cap, tlen = n}
end

// Sabit etiket: sol kenar x, buyuk harf kutusunun dikey ortasi ymid (taban cizgisi ymid + cap / 2).
fn open_label{g:nat | g < SCENE_NB}(
    g: int(g),
    l: TextLabelAny,
    x: float,
    ymid: float,
    ink: Ink,
    d: &SceneData,
    u: &UiState
):<!wrt> Opened(g) =
    cur_run(g, UI_TEXT_CAP, label_n(l), RunLabel(), l, x, ymid + int2float_exact(label_cap(l) - ART_OFF) * 0.03125f, ink, d, u)

// Satir etiketi: sol ust (x, ytop), 14 piksellik satir kutusunda dikey ortali.
fn label_line{g:nat | g < SCENE_NB}(g: int(g), l: TextLabelAny, x: float, ytop: float, ink: Ink, d: &SceneData, u: &UiState):<!wrt> Opened(g) =
    open_label(g, l, x, ytop + 7.0f, ink, d, u)

// Dikdortgende ortali etiket (murekkep kutusunun ortasi dikdortgenin ortasinda; dikeyde buyuk harf kutusu).
fn label_mid{g:nat | g < SCENE_NB}(g: int(g), l: TextLabelAny, rc: Rect, ink: Ink, d: &SceneData, u: &UiState):<!wrt> Opened(g) = let
    val @(x0, _, x1, _) = label_box(l)
    val x = rc.x + rc.w * 0.5f - int2float_exact(x0 + x1 - 2 * ART_OFF) * 0.03125f
in
    open_label(g, l, x, rc.y + rc.h * 0.5f, ink, d, u)
end

// Dinamik yazi (tampon): sol kenar x, buyuk harf kutusunun dikey ortasi ymid.
fn open_buf{g:nat | g < SCENE_NB}{n,c:nat | n < c; c == UI_TEXT_CAP || c == UI_VALUE_CAP}(
    g: int(g),
    cap: int(c),
    n: int(n),
    x: float,
    ymid: float,
    ink: Ink,
    d: &SceneData,
    u: &UiState
):<!wrt> Opened(g) =
    cur_run(g, cap, n, RunBuf(), label_at(0), x, ymid + int2float_exact(glyph_cap() - ART_OFF) * 0.03125f, ink, d, u)

// Bicimleme tamponu sigmadi (UI_VALUE_CAP / UI_TEXT_CAP): metin kesilmis cizilir ve UiRejects.text_clip'e yazilir;
// bicimleme hatasi (~1) tamponu bos muhurler (bos metin).
fn note_text_clip(u: &UiState):<!wrt> void = let
    val rj = u.rejects
in
    u.rejects := @{panel_size = rj.panel_size, wheel_input = rj.wheel_input, text_clip = true}
end

// "%.2f" tampona sigmazsa snprintf keser ve tampon muhurlenir: true = kesildi (cagiran UiRejects.text_clip'e yazar,
// kabuk karede bir kez loglar). Bicimleme hatasi (~1) tamponu bos muhurler, kesme degildir.
fn format_slider_val{n:pos}(buf: !Text(n), sz: int(n), v: float):<!wrt> bool =
    mp_snprintf_f(buf, sz, "%.2f", g0float2float_float_double(v)) >= sz

// Kaydirici deger metni (u.vtxt: UI_VALUE_CAP bayt), satir kutusunda (ytop .. ytop + 14) dikey ortali.
fn open_value{g:nat | g < SCENE_NB}(
    g: int(g),
    x: float,
    ytop: float,
    value: float,
    d: &SceneData,
    u: &UiState
):<!wrt> Opened(g) = let
    val clipped = format_slider_val(u.vtxt, UI_VALUE_CAP, value)
    val () = if clipped then note_text_clip(u)
    val n = text_len(u.vtxt, UI_VALUE_CAP)
in
    open_buf(g, UI_VALUE_CAP, n, x, ytop + 7.0f, @(0.6f, 0.6f, 0.65f), d, u)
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

// Zemin (sx, sy, sw, sh) ve sol kenar cizgisi.
fn dock_is_left(d: DockSide):<> bool =
    case+ d of
    | DockLeft() => true
    | DockRight() => false

fn head_cmd{p:nat}(rc: Rect, p: int(p), left: bool):<> DrawCmd =
    if p = 0 then
        cmd_state2d()
    else if p = 1 then
        cmd_fill(rc, 0.12f, 0.12f, 0.13f, 1.0f)
    else if left then
        cmd_fill(@{x = rc.x + rc.w - 1.0f, y = rc.y, w = 1.0f, h = rc.h}, 0.22f, 0.22f, 0.25f, 1.0f)
    else
        cmd_fill(@{x = rc.x, y = rc.y, w = 1.0f, h = rc.h}, 0.22f, 0.22f, 0.25f, 1.0f)

// Yuzen acma dugmesi; fa = solma carpani (son 0.3 sn).
fn toggle_cmd{p:nat}(rc: Rect, fa: float, p: int(p)):<> DrawCmd =
    if p = 0 then
        cmd_state2d()
    else if p = 1 then
        cmd_fill(rc, 0.12f, 0.12f, 0.15f, 0.85f * fa)
    else
        cmd_frame(rc, 0.0f, 0.55f, 0.95f, 0.95f * fa)

fn collapse_cmd{p:nat}(btn: Rect, p: int(p)):<> DrawCmd =
    if p = 0 then
        cmd_fill(btn, 0.18f, 0.18f, 0.22f, 1.0f)
    else
        cmd_frame(btn, 0.35f, 0.35f, 0.40f, 1.0f)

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

// SV kutusu (F2): HSV -> RGB sabit tonda s ve v'de CARPIMSALDIR: rgb(s, v) = v * (beyaz + s * (saf ton - beyaz)). Iki
// katman bunu ucgen bolunmesinden bagimsiz verir: (1) yatay beyaz -> saf ton (bk.r/g/b) dortgeni (renk yalniz x'e bagli:
// hangi kosegenden bolunurse bolunsun her ucgende dogrusal aradeger ayni), (2) ustune siyah, alfasi ustte 0 altta 1
// dortgen (alfa yalniz y'ye bagli; GL_SRC_ALPHA, 1 - SRC_ALPHA karisimi rengi (1 - a) = v ile carpar). Tek dortgenli
// dort renkli eski cizim ucgen bolunmesinde ikidogrusal degildi: gosterilen renk secilenden 32/255'e kadar sapiyordu.
// Ozellik testi: tests/ui/layout_main.c sv_colour (yazilim tarayicisi, iki kosegen). Sonra cerceve, imlec (bk.px, bk.py)
// konumunda iki daire, alt cizgi.
fn sv_cmd{p:nat}(fr: &SceneFrame, bk: &SceneBlock, p: int(p)):<> DrawCmd = let
    val rc = bk.rc
    val x1 = rc.x + rc.w
    val y1 = rc.y + rc.h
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
        cmd_vertex(x1, rc.y)
    else if p = 5 then
        cmd_vertex(x1, y1)
    else if p = 6 then
        cmd_color3(1.0f, 1.0f, 1.0f)
    else if p = 7 then
        cmd_vertex(rc.x, y1)
    else if p = 8 then
        cmd_end()
    else if p = 9 then
        cmd_begin(PrimQuads())
    else if p = 10 then
        cmd_color4(0.0f, 0.0f, 0.0f, 0.0f)
    else if p = 11 then
        cmd_vertex(rc.x, rc.y)
    else if p = 12 then
        cmd_vertex(x1, rc.y)
    else if p = 13 then
        cmd_color4(0.0f, 0.0f, 0.0f, 1.0f)
    else if p = 14 then
        cmd_vertex(x1, y1)
    else if p = 15 then
        cmd_vertex(rc.x, y1)
    else if p = 16 then
        cmd_end()
    else if p = 17 then
        cmd_frame(rc, 0.4f, 0.4f, 0.45f, 1.0f)
    else if p < 43 then
        circle_cmd(p - 18, bk.px, bk.py, 4.0f, 1.0f, 1.0f, 1.0f, 1.0f)
    else if p < 68 then
        circle_cmd(p - 43, bk.px, bk.py, 3.0f, 0.0f, 0.0f, 0.0f, 1.0f)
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
    else
        cmd_frame(panel, 0.28f, 0.28f, 0.32f, 1.0f)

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

// Sekme: dolgu ve cerceve (etiket sonraki yazi blogudur).
fn tab_head_cmd{p:nat}(bk: &SceneBlock, p: int(p)):<> DrawCmd = let
    val e = emphasis(bk.on)
in
    if p = 0 then let
        val @(fr, fg, fb) = tab_fill(e)
    in
        cmd_fill(bk.rc, fr, fg, fb, 1.0f)
    end else let
        val @(er, eg, eb) = tab_edge(e)
    in
        cmd_frame(bk.rc, er, eg, eb, 1.0f)
    end
end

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

// Dock kopyasi: sol kenar fr.sx, sag kenar fr.sw (= lx1), alt kenar fr.sh (= ly1); ust kenar 0.
fn dock_copy_cmd{p:nat}(fr: &SceneFrame, p: int(p)):<> DrawCmd =
    if p = 0 then
        cmd_color4(1.0f, 1.0f, 1.0f, 1.0f)
    else if p = 1 then
        cmd_tex_on()
    else if p = 2 then
        cmd_begin(PrimQuads())
    else if p = 3 then
        cmd_vertex_t(fr.sx, 0.0f, 0.0f, 1.0f)
    else if p = 4 then
        cmd_vertex_t(fr.sw, 0.0f, 1.0f, 1.0f)
    else if p = 5 then
        cmd_vertex_t(fr.sw, fr.sh, 1.0f, 0.0f)
    else if p = 6 then
        cmd_vertex_t(fr.sx, fr.sh, 0.0f, 0.0f)
    else if p = 7 then
        cmd_end()
    else
        cmd_state2d()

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
    | BkDockCopy() => dock_copy_cmd(d.fr, p)
    | BkPreview() => preview_cmd(d.bk, p)
    | BkHead() => head_cmd(d.bk.rc, p, dock_is_left(u.dock))
    | BkToggle() => toggle_cmd(d.bk.rc, d.bk.r, p)
    | BkCollapse() => collapse_cmd(d.bk.rc, p)
    | BkRuleCc() => rule_cc_cmd(d.fr, d.bk.rc, p, u)
    | BkSwatch() => swatch_cmd(d.bk, p)
    | BkHue() => hue_cmd(d.bk.rc, p, u.cur_h)
    | BkSv() => sv_cmd(d.fr, d.bk, p)
    | BkSliderTrack() => track_cmd(d.bk, p)
    | BkPanel() => panel_cmd(d.bk.rc, p)
    | BkReset() => reset_cmd(d.bk.rc, p)
    | BkTabHead() => tab_head_cmd(d.bk, p)
    | BkTileHead() => tile_head_cmd(d.bk, p)
    | BkTileArt() => tile_art_cmd(d, p, u)

// Imlecin konumundaki komut (p < l). Yazi dizisi: gecerli parcanin (p / TEXT_PIECE_SPAN) blogunun komutu.
fn cmd_at{g,p,l:nat | p < l; l <= SCENE_LMAX}(
    c: SceneCurAt(g, p, l),
    d: &SceneData,
    u: &UiState
):<> DrawCmd =
    if c.txt then let
        val i = c.p / TEXT_PIECE_SPAN
    in
        piece_cmd(d.tx.pc, c.p - TEXT_PIECE_SPAN * i, d.tx)
    end else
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
        cur_fixed(g, 3, bk_rect(BkHead(), @{x = fr.sx, y = fr.sy, w = fr.sw, h = fr.sh}), d)
    else if g = 1 then let
        val tx = (if dock_is_left(u.dock) then 80.0f else 20.0f): float
    in
        label_line(g, TaMinepaint(), fr.sx + tx, 17.0f, @(0.0f, 0.6f, 1.0f), d, u)
    end else if g = 2 then
        cur_fixed(g, 2, bk_rect(BkCollapse(), collapse_btn(fr, u)), d)
    else if g = 3 then let
        val arrow = (if dock_is_left(u.dock) then TaArrowL() else TaArrowR()): TextLabelAny
    in
        label_mid(g, arrow, collapse_btn(fr, u), @(0.80f, 0.80f, 0.90f), d, u)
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
    val pc = pal_get_color(i, u)
    val on = selection_is_at(u.active_swatch, i)
    val l = (if on then 5 else 2): [l:nat | l <= 5] int(l)
in
    cur_fixed(g, l, bk_make(BkSwatch(), rc, pc.r, pc.g, pc.b, 0.0f, 0.0f, on), d)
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
    cur_fixed(g, 69, bk_make(BkSv(), rc, pure_r, pure_g, pure_b, cx, cy, false), d)
end

// Gorunen kaydirici satiri s'nin uc blogu: etiket, deger metni, iz + basparmak. Blok araligi sekiz satirlik kalir
// (g 19..42); gizli satirin (s = SLIDER_ROWS, PİGMENT; slider_id.sats) bloklari bostur ve settle onlari atlar.
fn open_slider{g:nat | g < SCENE_NB}{q:nat | q < 24}(
    fr: SceneFrame,
    g: int(g),
    q: int(q),
    d: &SceneData,
    u: &UiState
):<!wrt> Opened(g) = let
    val s = q / 3
    val k = q - 3 * s
in
    if s >= SLIDER_ROWS then
        cur_fixed(g, 0, bk_rect(BkSliderTrack(), rect0()), d)
    else if k = 0 then
        label_line(g, slider_get_label(slider_row_id(s), u), fr.sx + 20.0f, slider_row_y(s), @(0.85f, 0.85f, 0.85f), d, u)
    else if k = 1 then
        open_value(g, slider_value_x(fr.sx, fr.sw), slider_row_y(s), slider_get_val(slider_row_id(s), u), d, u)
    else let
        val track = slider_track_rect(fr.sx, fr.sw, s)
        val pct = slider_get_pct(slider_row_id(s), u)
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

// Firca paneli: zemin + cerceve, FIRCALAR basligi, sifirlama dugmesi ve etiketi.
fn open_panel{g:nat | 43 <= g; g < 47}(
    fr: SceneFrame,
    g: int(g),
    d: &SceneData,
    u: &UiState
):<!wrt> Opened(g) =
    if g = 43 then
        cur_fixed(g, 2, bk_rect(BkPanel(), brush_panel_rect(fr.sx, fr.sw, fr.sh)), d)
    else if g = 44 then
        label_line(g, TaFircalar(), fr.sx + 20.0f, 548.0f, @(0.65f, 0.65f, 0.70f), d, u)
    else if g = 45 then
        cur_fixed(g, 2, bk_rect(BkReset(), reset_rect(fr.sx, fr.sw)), d)
    else
        label_mid(g, TaSifirla(), reset_rect(fr.sx, fr.sw), @(0.90f, 0.90f, 0.95f), d, u)

fn tab_block{g:nat | g < SCENE_NB}(g: int(g), rc: Rect, on: bool, d: &SceneData):<!wrt> Opened(g) =
    cur_fixed(g, 2, bk_make(BkTabHead(), rc, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, on), d)

// Sekme t'nin iki blogu: dolgu/cerceve ve ortalanmis etiket.
fn open_tab{g:nat | g < SCENE_NB}{q:nat | q < 16}(
    fr: SceneFrame,
    g: int(g),
    q: int(q),
    d: &SceneData,
    u: &UiState
):<!wrt> Opened(g) = let
    val t = q / 2
    val k = q - 2 * t
    val rc = tab_rect(fr.sx, t)
    val on = brush_group_to_int(u.active_group) = t
in
    if k = 0 then
        tab_block(g, rc, on, d)
    else
        label_mid(g, tab_label(brush_group_at(t)), rc, tab_ink(emphasis(on)), d, u)
end

// Firca karosu (q / 2 = yuva) iki blok: zemin + cerceve, onizleme dikdortgenleri. Yuva -> hucre bolmesi layout'ta (tek sarma kurali); firca indeksi = kaydirma + yuva (< firca sayisi, degilse sahne biter).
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
    val vis = list_slots(u.panel_h)
in
    if slot < vis then let
        val i = scroll_first(u.brush_scroll) + slot
    in
        if i < nbrush then let
            val rc = brush_tile_rect(fr.sx, slot)
            val on = brush_sel_shows(u.brush_sel, grp, i)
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

// Hex alani yazisi: sol kenar x, dikeyde rc'de ortali.
fn open_hex{g:nat | g < SCENE_NB}(
    g: int(g),
    x: float,
    rc: Rect,
    dock: bool,
    d: &SceneData,
    u: &UiState
):<!wrt> Opened(g) = let
    // Duzenlenen alan bu alansa yazilan basamaklar, degilse ilgili rengin (dock: firca rengi, ayarlar: arkaplan) hex'i.
    val editing = u.hex_edit && (u.hex_dock = dock)
    val col = (
        if dock then hex_of_rgb(@{r = u.cur_r, g = u.cur_g, b = u.cur_b}) else hex_of_rgb(@{r = u.bg_r, g = u.bg_g, b = u.bg_b})
    ): HexVal
    val v = (if editing then u.hex_val else col): HexVal
    val w = hex_print(u, u.hex_len, editing, v)
    val () = if w >= UI_TEXT_CAP then note_text_clip(u)
    val n = text_len(u.txt, UI_TEXT_CAP)
in
    open_buf(g, UI_TEXT_CAP, n, x, rc.y + rc.h * 0.5f, @(1.0f, 1.0f, 1.0f), d, u)
end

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
    else if g < 43 then
        open_slider(fr, g, g - 19, d, u)
    else if g < 47 then
        open_panel(fr, g, d, u)
    else if g < 63 then
        open_tab(fr, g, g - 47, d, u)
    else if g = 63 then
        tab_block(g, hex_rect(fr.sx), u.hex_edit && u.hex_dock, d)
    else if g < SCENE_ROW0 then let
        val rc = hex_rect(fr.sx)
    in
        open_hex(g, rc.x + 10.0f, rc, true, d, u)
    end
    else
        open_row(fr, g, g - SCENE_ROW0, d, u)

// Yuzen dugme: dugme blogu ve ok etiketi.
fn open_toggle{g:nat | g < SCENE_NB}(
    fr: SceneFrame,
    g: int(g),
    d: &SceneData,
    u: &UiState
):<!wrt> Opened(g) =
    if g = 0 then
        cur_fixed(
            g,
            3,
            bk_make(BkToggle(), toggle_rect(fr.sx), fr.sw, 0.0f, 0.0f, 0.0f, 0.0f, false),
            d
        )
    else if g = 1 then let
        val arrow = (if dock_is_left(u.dock) then TaArrowR() else TaArrowL()): TextLabelAny
    in
        label_mid(g, arrow, toggle_rect(fr.sx), @(0.3f, 0.8f, 1.0f), d, u)
    end else
        cur_end()

fn open_dock_copy{g:nat | g < SCENE_NB}(g: int(g), d: &SceneData):<!wrt> Opened(g) =
    if g = 0 then
        cur_fixed(g, 9, bk_rect(BkDockCopy(), rect0()), d)
    else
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

// Dugme etiketi (vurguya gore renk): ortali ya da sola yasli (liste satiri, sol bosluk 12), dikeyde ortali.
datatype Align =
    | AlignMid
    | AlignLeft

fn btn_label{g:nat | g < SCENE_NB}(
    g: int(g),
    l: TextLabelAny,
    rc: Rect,
    e: Emphasis,
    al: Align,
    d: &SceneData,
    u: &UiState
):<!wrt> Opened(g) =
    case+ al of
    | AlignMid() => label_mid(g, l, rc, tab_ink(e), d, u)
    | AlignLeft() => open_label(g, l, rc.x + 12.0f, rc.y + rc.h * 0.5f, tab_ink(e), d, u)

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
        label_line(g, TaAyarlar(), ox + 20.0f, oy + 17.0f, @(0.0f, 0.6f, 1.0f), d, u)
    else if g = 3 then
        tab_block(g, set_rect(SpClose(), ox, oy), false, d)
    else if g = 4 then
        btn_label(g, TaKapat(), set_rect(SpClose(), ox, oy), EmphIdle(), AlignMid(), d, u)
    else if g = 5 then
        tab_block(g, set_rect(SpNav0(), ox, oy), page = 0, d)
    else if g = 6 then
        btn_label(g, TaPanel(), set_rect(SpNav0(), ox, oy), emphasis(page = 0), AlignLeft(), d, u)
    else if g = 7 then
        tab_block(g, set_rect(SpNav1(), ox, oy), page = 1, d)
    else if g = 8 then
        btn_label(g, TaArkaPlan(), set_rect(SpNav1(), ox, oy), emphasis(page = 1), AlignLeft(), d, u)
    else if g = 9 then
        cur_fixed(
            g,
            1,
            bk_make(BkRule(), set_rect(SpRule(), ox, oy), 0.28f, 0.28f, 0.32f, 0.0f, 0.0f, false),
            d
        )
    else if page = 0 then
        (* Dock sayfasi: konum secimi. *)
        if g = 10 then
            label_line(g, TaPanelKonumu(), ox + 184.0f, oy + 68.0f, @(0.80f, 0.80f, 0.86f), d, u)
        else if g = 11 then
            tab_block(g, set_rect(SpDockL(), ox, oy), left, d)
        else if g = 12 then
            btn_label(g, TaSol(), set_rect(SpDockL(), ox, oy), emphasis(left), AlignMid(), d, u)
        else if g = 13 then
            tab_block(g, set_rect(SpDockR(), ox, oy), not(left), d)
        else if g = 14 then
            btn_label(g, TaSag(), set_rect(SpDockR(), ox, oy), emphasis(not(left)), AlignMid(), d, u)
        else
            cur_end()
    else if g = 10 then
        label_line(g, TaArkaPlanRengi(), ox + 184.0f, oy + 68.0f, @(0.80f, 0.80f, 0.86f), d, u)
    else if g = 11 then
        cur_fixed(g, 115, bk_rect(BkHueBg(), set_rect(SpHue(), ox, oy)), d)
    else if g = 12 then let
        val rc = set_rect(SpSv(), ox, oy)
        val @(pure_r, pure_g, pure_b) = hsv_to_rgb(u.bg_h, 1.0f, 1.0f)
        val cx = rc.x + u.bg_s * rc.w
        val cy = rc.y + (1.0f - u.bg_v) * rc.h
    in
        cur_fixed(g, 68, bk_make(BkSv(), rc, pure_r, pure_g, pure_b, cx, cy, false), d)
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
        open_hex(g, rc.x + 6.0f, rc, false, d, u)
    end else if g = 16 then
        label_line(g, TaElleDegistir(), ox + 306.0f, oy + 225.0f, @(0.55f, 0.55f, 0.60f), d, u)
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
        | SkDockCopy() => open_dock_copy(g, d)
    else
        cur_end()
end

// Blok g'den sonraki blok: kenar cubugu sirayla, yuzen dugme iki blok, tek etiket tek blok.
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
    | SkDockCopy() => SCENE_NB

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

// Imleci bir sonraki komuta ya da sona tasir (olcu azalmaz). Yazi dizisinde parcanin blogundan artan konumlar (ve glifi
// olmayan baytin tum konumlari) atlanir: imlec sonraki parcanin basina gecer; bos blok sonraki bloga gecer.
fun settle
    {g,p,l:nat | g <= SCENE_NB; p <= l; l <= SCENE_LMAX; g < SCENE_NB || l == 0}
    .<(SCENE_NB-g)*(SCENE_LMAX+1)+l-p>.
(
    c: SceneCurAt(g, p, l),
    d: &SceneData,
    u: &UiState
):<!wrt> Settled((SCENE_NB - g) * (SCENE_LMAX + 1) + l - p) =
    if c.p < c.l then
        if c.txt then let
            val i = c.p / TEXT_PIECE_SPAN
            val k = c.p - TEXT_PIECE_SPAN * i
            val () = piece_enter(c.tcap, c.tlen, i, d.tx, u)
        in
            if k < d.tx.plen then c else settle(with_p(c, c.p + (TEXT_PIECE_SPAN - k)), d, u)
        end else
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

implement scene_dock_copy_begin(g, d, u) = let
    val () = data_init(@{kind = SkDockCopy(), sx = g.sx, sy = 0.0f, sw = g.lx1, sh = g.ly1}, d)
in
    pack(settle(open_at(0, d, u), d, u))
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

implement scene_label_begin(x, ymid, l, r, g, b, d, u) = let
    val () = data_init(@{kind = SkLabel(), sx = x, sy = ymid, sw = 0.0f, sh = 0.0f}, d)
in
    pack(settle(open_label(0, l, x, ymid, @(r, g, b), d, u), d, u))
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
