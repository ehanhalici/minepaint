// src/ui/scene.sats
// Kenar cubugu sahnesi (SAF): cizim, duz cizim komutlarinin (DrawCmd) sirali akisi olarak tanimlanir. Sahne islevleri
// komutlari alici sablonuna (`scene$emit<v>`) sirayla verir; alicinin tek etki kaniti `v` soyut bir gorunumdur, yani
// sahne kodu GL'i ve hicbir etki kanitini tanimaz (sahne, komut listesinin Church kodlamasidir: yalniz komut
// uretebilir). Tek GL yorumlayicisi ui/render_gl.dats'tadir (`scene$emit<GL_IO>`): her komutu sabit bir GL cagri
// dizisine cevirir ve aritmetik yapmaz. Testler ayni sahneyi GL'siz bir aliciyla orneklenir (tests/ui).
// Komutlar duz kayittir (G08: yuklu datatype yok); komut basina tahsis yoktur.
staload "ui/ui.sats"
staload "ui/layout.sats"

// Komut turu. Fill/Frame (x0, y0)-(x1, y1) koseli dolu dortgen / cerceve (renk r, g, b, a); Begin ilkel turunu
// (prim) acar, Vertex (x0, y0) koseyi, Color3/Color4 rengi verir, End ilkeli kapatir; PointSize x0 nokta boyunu,
// State2D 2B cizim durumunu (derinlik/doku kapali, alfa karisimi acik) kurar.
datatype CmdTag =
    | CmdState2D
    | CmdPointSize
    | CmdFill
    | CmdFrame
    | CmdBegin
    | CmdColor3
    | CmdColor4
    | CmdVertex
    | CmdEnd

datatype Prim =
    | PrimQuads
    | PrimQuadStrip
    | PrimTriangleFan
    | PrimPoints

// Kullanilmayan alanlar 0 (prim: PrimPoints) ile doldurulur ve yorumlayicida okunmaz.
typedef DrawCmd = @{
    tag = CmdTag,
    prim = Prim,
    x0 = float,
    y0 = float,
    x1 = float,
    y1 = float,
    r = float,
    g = float,
    b = float,
    a = float
}

// Sekme ve liste satirinin vurgu durumu: etkin (secili) ya da bos; renkler bu duruma gore secilir.
datatype Emphasis =
    | EmphActive
    | EmphIdle

fun cmd_state2d():<> DrawCmd = "ext#ui_cmd_state2d"
fun cmd_point_size(s: float):<> DrawCmd = "ext#ui_cmd_point_size"
// Dikdortgen r'nin dolgusu / cercevesi: x1 = r.x + r.w, y1 = r.y + r.h.
fun cmd_fill(rc: Rect, r: float, g: float, b: float, a: float):<> DrawCmd = "ext#ui_cmd_fill"
fun cmd_frame(rc: Rect, r: float, g: float, b: float, a: float):<> DrawCmd = "ext#ui_cmd_frame"
fun cmd_begin(p: Prim):<> DrawCmd = "ext#ui_cmd_begin"
fun cmd_color3(r: float, g: float, b: float):<> DrawCmd = "ext#ui_cmd_color3"
fun cmd_color4(r: float, g: float, b: float, a: float):<> DrawCmd = "ext#ui_cmd_color4"
fun cmd_vertex(x: float, y: float):<> DrawCmd = "ext#ui_cmd_vertex"
fun cmd_end():<> DrawCmd = "ext#ui_cmd_end"

// Alici: sahne her komutu sirayla buna verir (yorumlayici ya da test).
fun{v:view} scene$emit(pf: !v | c: DrawCmd):<!exn,!ref,!wrt> void

// Kenar cubugunun tam sahnesi (panel sol kenari sx, ust kenari sy, genislik sw). Panel yuksekligi durumdan okunur
// (u.panel_h): cizimden once sync_panel_layout(sh, u) onu kaydeder ve kaydirmayi oturtur; isabet testleri ayni
// kayitli yukseklikle calisir. Sahne durumu yalniz okur.
fun{v:view} scene_sidebar(
    pf: !v | sx: float,
    sy: float,
    sw: float,
    u: &UiState
):<!exn,!ref,!wrt> void
// Gizli kenar cubugunun yuzen acma dugmesi (gezinme penceresi kapaliysa ya da kenar cubugu aciksa komut yok).
fun{v:view} scene_toggle(pf: !v | win_w: float, cur_time: double, u: &UiState):<!exn,!ref,!wrt> void
// Tek satir metin (x, y sol ust; olcek; renk). Dize arayuz durumunun sahipli metin tamponuna (u.txt) kopyalanir
// (sinirli okuma, G09; kare basina tahsis yok); sigmayan dize kesilir ve UiRejects.text_clip'e yazilir.
fun{v:view} scene_string(
    pf: !v | x: float,
    y: float,
    scale: float,
    s: string,
    r: float,
    g: float,
    b: float,
    u: &UiState
):<!exn,!ref,!wrt> void
