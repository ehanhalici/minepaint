// src/ui/scene.sats
// Kenar cubugu sahnesi (SAF, etki tipiyle): cizim, duz cizim komutlarinin (DrawCmd) sirali akisi olarak tanimlanir ve
// kabuk bu akisi bir imlecle (SceneCur + yuk SceneData) CEKER: scene_*_begin imleci kurar, scene_pending bekleyen
// komut var mi der, scene_next siradaki komutu ve ilerlemis imleci verir (firca motorunun motion_begin/pending/step
// deseni). Bu yuzdeki her islev `:<>` ya da `:<!wrt>`'dir (yalniz kabugun odunc verdigi yuku, arayuz durumunun metin
// tamponlarini ve UiRejects'i yazar): sahne GL'i ve hicbir etki kanitini tanimaz ve G/C kumesindeki bir islevi
// cagiramaz (tip denetleyicisi reddeder). Ekranda yazi yoktur: her metin derleme zamaninda uretilmis vektor resimdir
// (ui/text_art.sats, uretici scripts/gen_text_art.py): sahne yalniz parcalarin ucgenlerini ve kenar seritlerini
// komut olarak verir. Tek GL yorumlayicisi ui/render_gl.dats'taki cekme dongusudur: her komutu
// sabit bir GL cagri dizisine cevirir ve aritmetik yapmaz. Testler ayni imleci GL'siz ceker (tests/ui layout_test).
// Komutlar ve imlec duz kayittir (G08: yuklu datatype yok); komut basina ve kare basina tahsis yoktur.
staload "ui/ui.sats"
staload "ui/layout.sats"
staload "ui/text_art.sats"

// Komut turu. Fill/Frame (x0, y0)-(x1, y1) koseli dolu dortgen / cerceve (renk r, g, b, a); Begin ilkel turunu
// (prim) acar, Vertex (x0, y0) koseyi, Color3/Color4 rengi verir, VertexC once rengi (r, g, b, a) sonra koseyi
// (x0, y0) verir (yazi kenar seridi: kose basina alfa), End ilkeli kapatir; State2D 2B cizim durumunu (derinlik/doku
// kapali, alfa karisimi acik) kurar. TexOn dock onbellek dokusunu (UiState.dock_tex) acar ve baglar, VertexT once doku
// koordinatini (r, g) sonra koseyi (x0, y0) verir (dock kopyasi; doku State2D ile kapanir).
datatype CmdTag =
    | CmdState2D
    | CmdFill
    | CmdFrame
    | CmdBegin
    | CmdColor3
    | CmdColor4
    | CmdVertex
    | CmdVertexC
    | CmdEnd
    | CmdTexOn
    | CmdVertexT

datatype Prim =
    | PrimQuads
    | PrimQuadStrip
    | PrimTriangleFan
    | PrimTriangles
    | PrimTriangleStrip

// Kullanilmayan alanlar 0 (prim: PrimQuads) ile doldurulur ve yorumlayicida okunmaz.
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
// Dikdortgen r'nin dolgusu / cercevesi: x1 = r.x + r.w, y1 = r.y + r.h.
fun cmd_fill(rc: Rect, r: float, g: float, b: float, a: float):<> DrawCmd = "ext#ui_cmd_fill"
fun cmd_frame(rc: Rect, r: float, g: float, b: float, a: float):<> DrawCmd = "ext#ui_cmd_frame"
fun cmd_begin(p: Prim):<> DrawCmd = "ext#ui_cmd_begin"
fun cmd_color3(r: float, g: float, b: float):<> DrawCmd = "ext#ui_cmd_color3"
fun cmd_color4(r: float, g: float, b: float, a: float):<> DrawCmd = "ext#ui_cmd_color4"
fun cmd_vertex(x: float, y: float):<> DrawCmd = "ext#ui_cmd_vertex"
fun cmd_vertex_c(x: float, y: float, r: float, g: float, b: float, a: float):<> DrawCmd = "ext#ui_cmd_vertex_c"
fun cmd_end():<> DrawCmd = "ext#ui_cmd_end"
fun cmd_tex_on():<> DrawCmd = "ext#ui_cmd_tex_on"
fun cmd_vertex_t(x: float, y: float, s: float, t: float):<> DrawCmd = "ext#ui_cmd_vertex_t"

// ===================== Imlec =====================
// Sahne bloklara bolunur: blok ya sabit uzunlukta bir komut grubudur (bolum basligi, renk ornegi, ton cubugu, daireler
// ...) ya da bir yazi dizisidir (parca dizisi: sabit etiketin parcalari ya da dinamik metin tamponunun glifleri; parca
// basina TEXT_PIECE_SPAN konum, parcanin blogundan artan konumlar atlanir). Kenar cubugunda blok g sabit bir programdir
// (g < SCENE_ROW0: baslik, ornekler, ton, SV, kaydiricilar, panel, sekmeler; g >= SCENE_ROW0: firca listesi satiri
// (g - SCENE_ROW0) / 2'nin iki blogu). Firca satirlari LIST_VISIBLE_MAX'a kadar blok numarasi tasir: gorunen her satirin
// blogu vardir (SCENE_NB tipte LIST_VISIBLE_MAX'tan turetilir; kesme yok).
#define SCENE_ROW0 65
#define SCENE_NB (SCENE_ROW0 + 2 * LIST_VISIBLE_MAX)
// En uzun blok: UI_TEXT_CAP - 1 parcalik yazi dizisi (etiketler en cok TEXT_LABEL_PIECES_MAX < UI_TEXT_CAP parca).
#define SCENE_LMAX (TEXT_PIECE_SPAN * (UI_TEXT_CAP - 1))

// Hangi sahne: kenar cubugu, yuzen acma dugmesi, tek etiket (testler), ayarlar penceresi, ayar dugmesi ya da dock
// kopyasi (onbellek dokusundan tek dortgen).
datatype SceneKind =
    | SkSidebar
    | SkToggle
    | SkLabel
    | SkSettings
    | SkGear
    | SkDockCopy

// Sabit blok turu (yazi dizileri ayrica `txt` ile isaretlidir).
datatype BlockKind =
    | BkHead
    | BkToggle
    | BkCollapse
    | BkRuleCc
    | BkSwatch
    | BkHue
    | BkSv
    | BkSliderTrack
    | BkPanel
    | BkReset
    | BkTabHead
    | BkHueBg
    | BkShade
    | BkGear
    | BkPreview
    | BkRule
    | BkTileHead
    | BkTileArt
    | BkDockCopy

// Sahnenin kare parametreleri. Kenar cubugu: sol/ust kenar (sx, sy), genislik sw, kayitli panel yuksekligi sh.
// Yuzen dugme: sx = pencere genisligi, sw = solma carpani.
typedef SceneFrame = @{
    kind = SceneKind,
    sx = float,
    sy = float,
    sw = float,
    sh = float
}

// Blok acilirken BIR kez hesaplanan yerlesim (komut basina O(1)): dikdortgen, renk (r, g, b), nokta (px, py) ve vurgu.
typedef SceneBlock = @{
    kind = BlockKind,
    rc = Rect,
    r = float,
    g = float,
    b = float,
    px = float,
    py = float,
    // Karo bloklarinda firca indeksi (gruptaki); baska bloklarda 0.
    ix = int,
    on = bool
}

// Yazi dizisinin kaynagi: sabit etiketin parca tablosu ya da dinamik metin tamponu (u.txt / u.vtxt; imlecin tcap'i
// secer, bayt -> glif text_art glyph_of_byte).
datatype RunSrc =
    | RunLabel
    | RunBuf

// Yazi dizisi: koken (x, taban cizgisi y), renk, kenar seridinin yari genisligi (normal birimi basina mantiksal piksel:
// 1 / (4096 q); serit 1 fiziksel piksel), gecerli parcanin (ci.) kokeni (cx, cy), parcasi, blok uzunlugu (glifi
// olmayan baytta 0: atlanir) ve ilerlemesi (tampon dizisinde sonraki parcanin kokeni cx + adv).
typedef SceneText = @{
    x = float,
    y = float,
    r = float,
    g = float,
    b = float,
    hw = float,
    cx = float,
    cy = float,
    ci = int,
    pc = TextPieceAny,
    plen = [l:nat | l <= TEXT_PIECE_SPAN] int(l),
    adv = float,
    src = RunSrc,
    lbl = TextLabelAny
}

// Imlecin yuku: kare parametreleri, acik blogun yerlesimi ve metin durumu. Kabuk bunu yiginda `var` olarak tutar ve
// imlecle birlikte odunc verir; sahne yerinde gunceller (yalniz blok acilisinda ve karakter degisiminde), yani komut
// basina buyuk kayit kopyalanmaz. Konum ve olcu kucuk indeksli imlectedir (SceneCurAt); yuk guvenligi etkilemez
// (tampon okumasi imlecin tipli uzunluguyla sinirlidir).
typedef SceneData = @{
    fr = SceneFrame,
    bk = SceneBlock,
    tx = SceneText
}

// Blok g'nin p. konumu (blok uzunlugu l). Yazi dizisinde (txt) l = TEXT_PIECE_SPAN * n (n parca: etiketin parca sayisi
// ya da tamponun metin uzunlugu; tcap tamponun kapasitesi: u.txt ya da u.vtxt, etikette UI_TEXT_CAP); parca
// p / TEXT_PIECE_SPAN, parca icindeki konum p mod TEXT_PIECE_SPAN.
typedef SceneCurAt(g:int,p:int,l:int) = [t:bool][n,c:nat |
    n < c;
    c == UI_TEXT_CAP || c == UI_VALUE_CAP;
    ~t || l == TEXT_PIECE_SPAN * n
] @{
    g = int(g),
    p = int(p),
    l = int(l),
    txt = bool(t),
    tcap = int(c),
    tlen = int(n)
}

// Olcu m (kalan is): (SCENE_NB - g) * (SCENE_LMAX + 1) + (l - p). Her komut m'yi kesin azaltir (blok icinde p artar;
// blok bitince g artar ve yeni blok en cok SCENE_LMAX uzunlugundadir); cekme dongusu `.<m>.` ile sonlanir. Imlec her
// zaman bir komutta (p < l) ya da sonda (g = SCENE_NB, l = 0) durur: bos blok ve parcanin bos konumlari atlanir, yani m > 0
// tam olarak "bekleyen komut var" demektir. SCENE_LEFT(m) yalniz olcu etiketidir (kanit degil; text_cap gibi): m'yi
// imlec acildiktan sonra da tipte tutar (kayit kismindaki esitlik denetlenir).
dataprop SCENE_LEFT(int) =
    | {m:nat} SceneLeft(m) of ()

typedef SceneCur(m:int) =
    (
        SCENE_LEFT(m) | [g,p,l:nat |
            g <= SCENE_NB;
            p <= l;
            l <= SCENE_LMAX;
            g < SCENE_NB || l == 0;
            p < l || g == SCENE_NB;
            m == (SCENE_NB - g) * (SCENE_LMAX + 1) + l - p
        ] SceneCurAt(g, p, l)
    )

// Bos yuk: kabuk `var d: SceneData = scene_data_none()` ile kurar; scene_*_begin onu bastan yazar.
fun scene_data_none():<> SceneData = "ext#ui_scene_data_none"

// Kenar cubugunun tam sahnesi (panel sol kenari sx, ust kenari sy, genislik sw). Panel yuksekligi durumdan okunur
// (u.panel_h): cizimden once panel_layout_try(sh, u) onu kaydeder ve kaydirmayi oturtur; isabet testleri ayni
// kayitli yukseklikle calisir.
fun scene_sidebar_begin(
    sx: float,
    sy: float,
    sw: float,
    d: &SceneData,
    u: &UiState
):<!wrt> [m:nat] SceneCur(m) = "ext#ui_scene_sidebar_begin"
// Gizli kenar cubugunun yuzen acma dugmesi (gezinme penceresi kapaliysa ya da kenar cubugu aciksa komut yok).
fun scene_toggle_begin(
    win_w: float,
    cur_time: double,
    d: &SceneData,
    u: &UiState
):<!wrt> [m:nat] SceneCur(m) = "ext#ui_scene_toggle_begin"
// Ayar dugmesi (disli; gx sol kenar): dock aciksa cizilir (cagiran kontrol eder). Tek blok.
fun scene_gear_begin(
    gx: float,
    d: &SceneData,
    u: &UiState
):<!wrt> [m:nat] SceneCur(m) = "ext#ui_scene_gear_begin"
// Dock kopyasi (ui.sats DockReuse): onbellek dokusu mantiksal [g.sx, g.lx1) x [0, g.ly1) dikdortgenine (yalniz mantiksal cerceve: DockLog; fiziksel
// [px0, px1) x [0, ph)) tek dokulu dortgen olarak: beyaz renk, TexOn, dortgen (ust kenar t = 1: doku satiri 0 pencerenin
// alt satiridir), State2D (doku kapanir).
fun scene_dock_copy_begin(
    g: DockLog,
    d: &SceneData,
    u: &UiState
):<!wrt> [m:nat] SceneCur(m) = "ext#ui_scene_dock_copy_begin"
// Ayarlar penceresi (modal): pencere boyutu int olarak gelir, burada BIR kez ScreenExtent'e ayristirilir (aralik
// disinda sahne bos). Bloklar: golge, panel, baslik, kapat, dock konumu (sol/sag), arkaplan tonu/SV/onizleme.
fun scene_settings_begin(
    win_w: int,
    win_h: int,
    d: &SceneData,
    u: &UiState
):<!wrt> [m:nat] SceneCur(m) = "ext#ui_scene_settings_begin"
// Tek etiket (testler): sol kenar x, buyuk harf kutusunun dikey ortasi ymid (taban cizgisi ymid + cap / 2), renk.
// Kenar cubugundaki her sabit etiket ayni yerlestirmeden gecer (blok acilisinda).
fun scene_label_begin(
    x: float,
    ymid: float,
    l: TextLabelAny,
    r: float,
    g: float,
    b: float,
    d: &SceneData,
    u: &UiState
):<!wrt> [m:nat] SceneCur(m) = "ext#ui_scene_label_begin"

fun scene_pending{m:int}(c: SceneCur(m)):<> bool(m > 0) = "ext#ui_scene_pending"
// Siradaki komut ve ilerlemis imlec (olcu kesin azalir); d begin'in kurdugu yuktur. Dinamik yazi blogu acilirken hex
// metni u.txt'ye / kaydirici degeri u.vtxt'ye yazilir.
fun scene_next{m:pos}(
    c: SceneCur(m),
    d: &SceneData,
    u: &UiState
):<!wrt> [m2:nat | m2 < m] @(DrawCmd, SceneCur(m2)) = "ext#ui_scene_next"
