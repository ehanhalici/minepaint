// src/canvas/stroke_pure.sats
// SAF (etki kaniti yok, GL yok; M008): vurus kuyrugu (Catmull-Rom spline penceresi) ve segment alt adim hesabi.
//
// Pencere DUZ bir kayittir (StrokeWindow; tutamac, dugum arenasi ve tahsis yok): en cok 3 bekleyen nokta. Her yeni
// noktada (stroke_window_push) pencere 4 noktaya ulasirsa p0, p1, p2, p3 segmenti hazirdir: p1 -> p2 arasi
// segment_point ile alt adimlara bolunur ve en eski nokta dusurulur (yine 3 nokta). Vurus sonunda kalan (en cok 3)
// nokta cizilmeden birakilir. Bu, eski dugum arenali kuyrukla (stroke_queue.dats, STROKE_CAP havuzu) ayni segment
// dizisidir; havuz tukenmesi, olu tutamac ve bos-liste tasmasi durumlari tipte yoktur. Gerceklemesi
// canvas/stroke_pure.dats.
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
// Segmentin i. alt adim noktasi (t = i / steps, i in [1, steps]).
fun segment_point{st:pos | st <= 100}{i:nat | i <= st}(
    seg: Segment,
    steps: int(st),
    i: int(i)
):<> StrokePoint
