// src/ui/scene.sats
// Kenar cubugu sahnesi (SAF, etki tipiyle): cizim, duz cizim komutlarinin (DrawCmd) sirali akisi olarak tanimlanir ve
// kabuk bu akisi bir imlecle (SceneCur + yuk SceneData) CEKER: scene_*_begin imleci kurar, scene_pending bekleyen
// komut var mi der, scene_next siradaki komutu ve ilerlemis imleci verir (firca motorunun motion_begin/pending/step
// deseni). Bu yuzdeki her islev `:<>` ya da `:<!wrt>`'dir (yalniz kabugun odunc verdigi yuku, arayuz durumunun metin
// tamponlarini ve UiRejects'i yazar): sahne GL'i ve hicbir etki kanitini tanimaz ve G/C kumesindeki bir islevi
// cagiramaz (tip denetleyicisi reddeder). Tek GL yorumlayicisi ui/render_gl.dats'taki cekme dongusudur: her komutu
// sabit bir GL cagri dizisine cevirir ve aritmetik yapmaz. Testler ayni imleci GL'siz ceker (tests/ui layout_test).
// Komutlar ve imlec duz kayittir (G08: yuklu datatype yok); komut basina ve kare basina tahsis yoktur.
staload "ui/ui.sats"
staload "ui/layout.sats"
staload "ui/font.sats"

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

// ===================== Imlec =====================
// Sahne bloklara bolunur: blok ya sabit uzunlukta bir komut grubudur (bolum basligi, renk ornegi, ton cubugu, daireler
// ...) ya da tek satir metindir (renk, nokta ilkeli, glif noktalari, son). Kenar cubugunda blok g sabit bir programdir
// (g < SCENE_ROW0: baslik, ornekler, ton, SV, kaydiricilar, panel, sekmeler; g >= SCENE_ROW0: firca listesi satiri
// (g - SCENE_ROW0) / 2'nin iki blogu). Firca satirlari LIST_VISIBLE_MAX'a kadar blok numarasi tasir: gorunen her satirin
// blogu vardir (SCENE_NB tipte LIST_VISIBLE_MAX'tan turetilir; kesme yok).
#define SCENE_ROW0 73
#define SCENE_NB (SCENE_ROW0 + 2 * LIST_VISIBLE_MAX)
// En uzun blok: UI_TEXT_CAP - 1 karakterlik metin (renk + ilkel + karakter basina 5 x 7 glif konumu + son).
#define SCENE_GLYPH_SPAN 35
#define SCENE_LMAX (3 + SCENE_GLYPH_SPAN * (UI_TEXT_CAP - 1))

// Hangi sahne: kenar cubugu, yuzen acma dugmesi ya da tek satir metin (testler).
datatype SceneKind =
    | SkSidebar
    | SkToggle
    | SkLabel
    | SkSettings
    | SkGear

// Sabit blok turu (metin bloklari ayrica `txt` ile isaretlidir).
datatype BlockKind =
    | BkHead
    | BkToggle
    | BkCollapse
    | BkRuleCc
    | BkSwatch
    | BkHue
    | BkSv
    | BkSliderHead
    | BkSliderTrack
    | BkPanel
    | BkReset
    | BkTabHead
    | BkRowHead
    | BkHueBg
    | BkShade
    | BkGear
    | BkPreview
    | BkRule
    | BkTileHead
    | BkTileArt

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

// Metin blogu: sol ust (x, y), olcek, renk, karakter ilerlemesi, gecerli karakterin x'i (cx: x'e her karakterde
// ilerleme eklenerek, eski dongunun toplama sirasiyla) ve glifi (ci. karakterin).
typedef SceneText = @{
    x = float,
    y = float,
    scale = float,
    r = float,
    g = float,
    b = float,
    adv = float,
    cx = float,
    ci = int,
    glyph = Glyph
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

// Blok g'nin p. konumu (blok uzunlugu l). Metin blogunda (txt) l = 3 + 35 n (n = tamponun metin uzunlugu, tcap =
// tamponun kapasitesi: u.txt ya da u.vtxt); glif konumlari 2 <= p < l - 1, karakter (p - 2) / 35.
typedef SceneCurAt(g:int,p:int,l:int) = [t:bool][n,c:nat |
    n < c;
    c == UI_TEXT_CAP || c == UI_VALUE_CAP;
    ~t || l == 3 + SCENE_GLYPH_SPAN * n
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
// zaman bir komutta (p < l) ya da sonda (g = SCENE_NB, l = 0) durur: bos blok ve bos glif konumu atlanir, yani m > 0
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
// Ayarlar penceresi (modal): pencere boyutu int olarak gelir, burada BIR kez ScreenExtent'e ayristirilir (aralik
// disinda sahne bos). Bloklar: golge, panel, baslik, kapat, dock konumu (sol/sag), arkaplan tonu/SV/onizleme.
fun scene_settings_begin(
    win_w: int,
    win_h: int,
    d: &SceneData,
    u: &UiState
):<!wrt> [m:nat] SceneCur(m) = "ext#ui_scene_settings_begin"
// Tek satir metin (x, y sol ust; olcek; renk). Dize arayuz durumunun sahipli metin tamponuna (u.txt) kopyalanir
// (sinirli okuma, G09; kare basina tahsis yok); sigmayan dize kesilir ve UiRejects.text_clip'e yazilir. Kenar
// cubugundaki her metin ayni yoldan gecer (blok acilisinda).
fun scene_string_begin(
    x: float,
    y: float,
    scale: float,
    s: string,
    r: float,
    g: float,
    b: float,
    d: &SceneData,
    u: &UiState
):<!wrt> [m:nat] SceneCur(m) = "ext#ui_scene_string_begin"

fun scene_pending{m:int}(c: SceneCur(m)):<> bool(m > 0) = "ext#ui_scene_pending"
// Siradaki komut ve ilerlemis imlec (olcu kesin azalir); d begin'in kurdugu yuktur. Metin blogu acilirken dize u.txt'ye /
// deger u.vtxt'ye yazilir.
fun scene_next{m:pos}(
    c: SceneCur(m),
    d: &SceneData,
    u: &UiState
):<!wrt> [m2:nat | m2 < m] @(DrawCmd, SceneCur(m2)) = "ext#ui_scene_next"
