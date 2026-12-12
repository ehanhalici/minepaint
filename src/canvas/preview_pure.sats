// src/canvas/preview_pure.sats
// SAF (etki kaniti yok, GL yok, log yok, saat yok; M008): ham cizgi ONIZLEMESI. Yumusatma (SMOOTH, slow tracking) fircayi
// kalemin gerisinden getirir ve motor yalniz hareket olayinda ilerler; kalem durunca cizgi geride kalir. Canvas kabugu
// vurus boyunca kalemin son PREVIEW_CAP ham noktasini bir HALKADA tutar; her karede firca konumundan (S, motor durumu
// StX/StY) kalemin bulundugu yere giden ham cizgi katmanin ustune ayri cizilir (katman piksellerine dokunulmaz). Bu dosya
// halkayi, "motorun henuz kapsamadigi kuyruk" tanimini ve cizim geometrisini (dikdortgen kose, daire yelpazesi kose, renk
// ve yaricap hesabi) VERI olarak verir; GL cagrilari canvas/canvas.dats'tadir (ince kabuk: hesap yok).
//
// Halka (history_pure ile ayni kalip): x[], y[], basinc[] float ve zaman[] double SoA dizileri preview_new'de BIR kez
// ayrilir (canvas_arena_new); sonra tahsis ve serbest birakma yoktur (preview_free kapanista). head = en eski noktanin
// dizi indeksi, count = tutulan nokta; mantiksal indeks i (0 = en eski) dizi yuvasi (head + i) mod PREVIEW_CAP'tadir.
// Halka dolunca en eski nokta dusurulur (motorun zaten gectigi kisim).
//
// KAPSANMAMIS KUYRUK: k = halkadaki MONOTON imlec cur. preview_advance(S) imleci ileri yurur: sonraki ham nokta S'ye (kare
// mesafe) bir oncekinden daha uzak degilse (<=, esitlikte ileri) bir ilerler, ilk artista durur (cur'dan itibaren ilk yerel
// minimum); imlec asla geri gitmez, bu yuzden kendini kesen yollar (kapanan daire, sekiz, zigzag) basa ya da ileri sicramaz.
// Halka en eski noktayi dusurunce imlec 1 azalir (0'da doyar). Onizleme cizgisi S -> ham[k+1] -> ... -> en yeni ham nokta;
// kuyruk n = count - 1 - k noktadir (k en yeniyse n = 0: motor kalemi yakalamistir). Birakmada motora ayni noktalar sirayla
// verilir (preview_catch_plan; cagiran once preview_advance cagirir).
staload "canvas/surface_target.sats"
staload "canvas/stroke_pure.sats"

#define PREVIEW_CAP 256
// Yuvarlak eklem/uc yelpazesinin dilim sayisi.
#define PREVIEW_FAN 12
// Yelpazenin kose sayisi: merkez + PREVIEW_FAN + 1 (kapanis) kose.
#define PREVIEW_FAN_VERTS 14

typedef PvIx = natLt(PREVIEW_CAP)
typedef PvCount = natLte(PREVIEW_CAP)

// Halka sayaclari: head = en eski noktanin dizi indeksi, count = tutulan nokta sayisi, cur = MONOTON imlec (S'ye yetisen en
// son ham noktanin mantiksal indeksi; 0 <= cur <= count).
typedef PvRing = [hd,ct,cu:int |
    0 <= hd;
    hd < PREVIEW_CAP;
    0 <= ct;
    ct <= PREVIEW_CAP;
    0 <= cu;
    cu <= ct
] @{
    head = int(hd),
    count = int(ct),
    cur = int(cu)
}

vtypedef PvRec = @{
    xs = arrayptr(float, PREVIEW_CAP),
    ys = arrayptr(float, PREVIEW_CAP),
    ps = arrayptr(float, PREVIEW_CAP),
    ts = arrayptr(double, PREVIEW_CAP),
    ring = PvRing
}

// DEGISMEZ: mantiksal nokta i (0 <= i < count) dizi yuvasi (head + i) mod PREVIEW_CAP'tadir (xs, ys, ps, ts ayni yuva).
datavtype Preview =
    | PREVIEW of (PvRec)

fun preview_new():<!wrt> Preview = "ext#preview_new"
fun preview_free(pv: Preview):<!wrt> void = "ext#preview_free"

// Vurus basi: halka bosalir (diziler yazilmaz).
fun preview_reset(pv: !Preview):<!wrt> void
// Yeni ham nokta (dunya konumu, etkin basinc, vurus basindan beri sure). Dolu halkada en eski nokta dusurulur.
fun preview_push(pv: !Preview, x: float, y: float, p: float, t: double):<!wrt> void
fun preview_count(pv: !Preview):<> PvCount

// Boya vurusunda onizleme acilir; silgide kapali (ust katmanda silme gosterilemez).
fun preview_wanted(mode: DrawMode):<> bool

// Onizleme yolu: S = (sx, sy), ardindan ham noktalar start .. start + n - 1 (mantiksal indeks). Nokta j (0 <= j <= n):
// j = 0 S'dir, j >= 1 ham nokta start + j - 1. Segment j (0 <= j < n) nokta j -> j + 1'dir.
typedef PvPath = [s,n:int | 0 <= s; s <= PREVIEW_CAP; 0 <= n; n <= PREVIEW_CAP] @{
    sx = float,
    sy = float,
    start = int(s),
    n = int(n)
}

// Imleci S'ye gore ileri yurutur (kare basina bir kez, preview_path'ten once; ayni imleci yetisme de kullanir).
fun preview_advance(pv: !Preview, sx: float, sy: float):<!wrt> void
// Imlecten sonraki kuyruk (bos halkada n = 0). Imleci degistirmez.
fun preview_path(pv: !Preview, sx: float, sy: float):<> PvPath
fun preview_point(pv: !Preview, path: PvPath, j: PvCount):<> @(float, float)
// Kuyruk noktasi sayisi (path.n) ve kuyruk var mi (n > 0; motor kalemi yakalamissa onizleme cizilmez).
fun preview_tail_len(path: PvPath):<> PvCount
fun preview_has_tail(path: PvPath):<> bool

// Segment j'nin dikdortgeni: yaricap r, kose sirasi a+n, b+n, b-n, a-n (n = birim normal * r). Sifir uzunluklu segment
// dejenere (dort kose ayni) doner: GL bir sey cizmez.
typedef PvQuad = @{
    x0 = float,
    y0 = float,
    x1 = float,
    y1 = float,
    x2 = float,
    y2 = float,
    x3 = float,
    y3 = float
}

fun preview_quad(pv: !Preview, path: PvPath, j: PvIx, r: float):<> PvQuad
// Yuvarlak eklem/uc yelpazesi: v = 0 merkez, v = 1 .. PREVIEW_FAN + 1 cevre (son kose ilkini kapatir).
fun preview_fan_vertex(
    cx: float,
    cy: float,
    r: float,
    v: natLte(PREVIEW_FAN + 1)
):<> @(float, float)

// Firca taban degerlerinden cizim degerleri: yaricap = clamp(exp(SetRadiusLogarithmic), 0.2, 1000) (motorun clamp_radius'u),
// opaklik = [0, 1] kirpmasi (SetOpaque).
fun preview_radius(base_radius_log: float):<> float
fun preview_alpha(base_opaque: float):<> float

// --- Birakmada yetisme (canvas/stroke_queue.sats stroke_queue_catchup) ---
// Plan: S birakma noktasina (rx, ry) zaten varmissa (kare mesafe <= 0.01: SMOOTH = 0 ve sonrasi) yetisilecek bir sey yoktur
// (n = 0, release = false). Degilse kuyruk path'tir ve birakma noktasi, son ham noktadan farkliysa ya da kuyruk bossa son
// ornek olarak eklenir (release = true).
typedef PvCatch = @{
    path = PvPath,
    release = bool
}

fun preview_catch_plan(pv: !Preview, sx: float, sy: float, rx: float, ry: float):<> PvCatch
// Yetisme ornegi j (0 <= j < path.n): ham nokta start + j (kendi basinci) ve motora verilecek sure (onceki ham noktayla
// zaman farki, en az 0.0001 s).
fun preview_catch_point(pv: !Preview, path: PvPath, j: PvIx):<> @(StrokePoint, double)
// Birakma ornegi: (rx, ry), son ham noktanin basinci, sure = `t_release` - son ham nokta zamani (en az 0.0001 s).
fun preview_release_point(
    pv: !Preview,
    rx: float,
    ry: float,
    t_release: double
):<> @(StrokePoint, double)
