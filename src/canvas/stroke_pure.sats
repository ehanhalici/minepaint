// src/canvas/stroke_pure.sats
// SAF (etki kaniti yok, GL yok; M008): vurus kuyrugu (Catmull-Rom spline penceresi) ve segment alt adim hesabi.
//
// Pencere DUZ bir kayittir (StrokeWindow; tutamac, dugum arenasi ve tahsis yok): en cok 3 bekleyen nokta. Her yeni
// noktada (stroke_window_push) pencere 4 noktaya ulasirsa p0, p1, p2, p3 segmenti hazirdir: p1 -> p2 arasi
// segment_point ile alt adimlara bolunur ve en eski nokta dusurulur (yine 3 nokta). Vurus sonunda (stroke_window_finish)
// birakma noktasi son nokta olarak eklenir (konumu son noktadan farkliysa) ve pencerede kalan son segment, son noktanin
// kopyasi p3 olarak (standart Catmull-Rom uc islemi) cizilir; boylece spline birakma noktasina ulasir. Baslangicta
// p0 -> p1 segmenti segment olarak cizilmez (ilk dab teleport'tur, firca motoru p0'dan ilk alt adima dogrusal gider).
// Havuz tukenmesi, olu tutamac ve bos-liste tasmasi durumlari tipte yoktur. Gerceklemesi canvas/stroke_pure.dats.
staload "canvas/view_pure.sats"

typedef StrokePoint = @{
    x = float,
    y = float,
    pressure = float,
    time = double
}

typedef StrokeWindow = @{
    n = natLte(3),
    p0 = StrokePoint,
    p1 = StrokePoint,
    p2 = StrokePoint
}

fun stroke_window_empty():<> StrokeWindow
// Vurus baslangici: tek nokta (zaman 0).
fun stroke_window_start(inp: StrokeInput):<> StrokeWindow
// Vurus suresi `elapsed` anindaki nokta.
fun stroke_point(inp: StrokeInput, elapsed: double):<> StrokePoint

// Segment basina alt adim sayisi: [1, 100] (zamana ve mesafeye gore; tavan cizim maliyeti siniridir).
typedef StepCount = [st:int | 1 <= st; st <= 100] int(st)

// Hazir segment: p1 -> p2 arasi steps alt adim (komsu p0, p3 egri teget icin), alt adim basina sure.
typedef Segment = @{
    p0 = StrokePoint,
    p1 = StrokePoint,
    p2 = StrokePoint,
    p3 = StrokePoint,
    steps = StepCount,
    sub_dtime = double
}

// Noktayi ekler: @(segment_hazir_mi, segment, yeni_pencere). Hazir degilse segment kullanilmaz.
fun stroke_window_push(w: StrokeWindow, pt: StrokePoint):<> @(bool, Segment, StrokeWindow)
// Vurus sonu: @(r, seg_r, f, seg_f). Birakma noktasi (dunya konumu inp.wx, inp.wy; basinc son noktadan; zaman `elapsed` =
// birakma olayinin vurus basindan beri suresi) konumu son noktadan farkliysa once normal bir nokta gibi eklenir (r: bu
// eklemeyle hazir olan segment, seg_r); sonra pencerede kalan segment (f, seg_f) son noktanin kopyasi p3 ile cizilir:
// 3 nokta p1 -> p2 (p0, p1, p2, p2); 2 nokta p0 -> p1 (p0, p0, p1, p1); 0-1 nokta (tiklama) segment yok. Konum
// ayniysa (cogu zaman) nokta eklenmez ve birakma zamani kullanilmaz. Bos pencere: iki bayrak da false.
fun stroke_window_finish(
    w: StrokeWindow,
    inp: StrokeInput,
    elapsed: double
):<> @(bool, Segment, bool, Segment)
// Segmentin i. alt adim noktasi (t = i / steps, i in [1, steps]).
fun segment_point{st:pos | st <= 100}{i:nat | i <= st}(
    seg: Segment,
    steps: int(st),
    i: int(i)
):<> StrokePoint

// Zaman surucusu (bekleme tiki): penceredeki SON girdi noktasi ayni dunya konumu ve basinciyla, zamani `elapsed` (vurus
// basindan beri) olarak doner: @(pencere bos degil mi, nokta). Bu nokta normal bir nokta gibi pencereye itilirse yinelenen
// nokta uzunluksuz segment uretir (konum ayni, sure pozitif: alt adim sayisi sureden gelir) ve penceredeki tutulu noktalari
// siraya cikarir. Bos pencerede (vurus yok / pan) false.
fun stroke_hold_point(w: StrokeWindow, elapsed: double):<> @(bool, StrokePoint)
// Birakmada yetisme hedefi: birakma konumu (inp.wx, inp.wy) ve penceredeki son noktanin basinci: @(pencere bos degil mi,
// nokta). Zaman alani 0.0'dir (yetisme adimlari sabit sure verir).
fun stroke_settle_target(w: StrokeWindow, inp: StrokeInput):<> @(bool, StrokePoint)
// Yumusatilmis firca konumu (sx, sy) hedefe 0.5 dunya pikseli icinde mi (uzaklik karesi <= 0.25).
fun settle_reached(sx: float, sy: float, t: StrokePoint):<> bool
