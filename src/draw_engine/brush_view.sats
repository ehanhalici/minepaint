// src/draw_engine/brush_view.sats
// Firca arenasi SAYI INDEKSLIDIR: BrushArena(n) = su ana kadar olusturulmus n firca (0 <= n <= BRUSH_CAP). Fircalar yok
// edilmez ve yuvalar sirayla verilir (yuva b = b. olusturulan firca), bu yuzden "yasiyor" olgusu tam olarak b < n'dir
// ve STATIKTIR: her firca islemi {b,n | b < n} ister; olu/aralik disi tutamac derlenmez (calisma zamani "yasiyor +
// alinmamis" denetimi, claim/stash bayraklari ve BRUSH_LIVE kaniti yoktur). Yeni firca arenayi n'den n+1'e tasir.
// Ozel erisim dogrusal oduncten gelir: her islem arenayi `!BrushArena(n)` ile alir, ayni anda ikinci bir yazar
// tipce yoktur.
// Firca tutamaci SOYUT duz tiptir (BrushId(b), C ABI'si int): temsili (int(b)) yalniz sahibi
// draw_engine/brush.dats'ta acik; tamsayidan uydurulamaz, CanvasId yerine verilmesi ve tamsayi islemi tip
// hatasidir. Tutamaci yalniz minepaint_brush_new (yeni firca; arena kapasitesi statik on kosul) ve brush_first (bos
// olmayan arenanin ilk fircasi) uretir; ham int'ten tutamaca ayristirma (ve calisma zamani denetimi) yoktur.
//
// Saf cekirdek / emirli kabuk: motor hicbir etki kaniti (GFX_IO, X_IO, ...) tutmaz ve hicbir sey cizmez. Bir girdi
// ornegi (x, y, basinc, dtime) su adimlarla islenir; her karar veri olarak doner, cizimi kabuk yapar
// (canvas/dab_driver.dats, tek `!GFX_IO` tutan surucu):
//   minepaint_brush_stroke_kind     -> StrokeRestart | StrokeMotion
//   StrokeRestart: minepaint_brush_restart (dab yok)
//   StrokeMotion : m = minepaint_brush_motion_begin(...)
//                  minepaint_brush_motion_pending(m) iken @(dab, m) = minepaint_brush_motion_step(m); kabuk dab'i cizer
//                  minepaint_brush_motion_finish(m)
// Motor durumu cizim sonucuna bagli degildir (libmypaint'te oldugu gibi): adim dizisi ve float islem sirasi eski
// "hesapla + ciz" dongusuyle bit duzeyinde aynidir.

staload "draw_engine/setting_id.sats"
staload "sys/units.sats"

#define BRUSH_CAP 8

abst@ype BrushId(b:int) = int
// n fircali arenada gecerli tutamac.
typedef BrushIx(n:int) = [b:nat | b < n] BrushId(b)

// Firca arenasi (fircalar + egri ve rng arenalari): dogrusal sahip (G25: surec omurlu global yok). Kabuk acilista
// brush_arena_new ile kurar, canvas arenasina devreder; kapanista brush_arena_free serbest birakir. Temsili yalniz
// draw_engine/brush.dats'ta acik (assume); her firca islemi arenayi `!` ile odunc alir.
absvtype BrushArena(n:int) = ptr

fun brush_arena_new():<!wrt> BrushArena(0) = "ext#brush_arena_new"
fun brush_arena_free{n:int}(ba: BrushArena(n)):<!wrt> void = "ext#brush_arena_free"

// Yeni firca: yuva n kurulur ve arena n+1 fircali olur. Arena kapasitesi (n < BRUSH_CAP) STATIK on kosuldur: dolu
// arenada cagri derlenmez (tests/negative/brush_new_full_arena.dats); ret yolu ve calisma zamani denetimi yoktur
// (kabuk app/ui.dats ui_init tek fircayi bos arenada olusturur: 0 < BRUSH_CAP). C ABI'si int.
fun minepaint_brush_new{n:nat | n < BRUSH_CAP}(
    ba: !BrushArena(n) >> BrushArena(n + 1)
):<!wrt> BrushId(n) = "ext#minepaint_brush_new"
// Bos olmayan arenanin ilk fircasi (yuva 0 her zaman ilk olusturulan fircadir).
fun brush_first{n:pos}(ba: !BrushArena(n)):<> BrushId(0)

fun minepaint_brush_reset{b,n:nat | b < n}(
    b: BrushId(b),
    ba: !BrushArena(n)
):<!wrt> void = "ext#minepaint_brush_reset"
fun minepaint_brush_new_stroke{b,n:nat | b < n}(
    b: BrushId(b),
    ba: !BrushArena(n)
):<> void = "ext#minepaint_brush_new_stroke"
fun minepaint_brush_set_base_value{b,n:nat | b < n}(
    b: BrushId(b),
    id: SettingId,
    v: float,
    ba: !BrushArena(n)
):<!wrt> void = "ext#minepaint_brush_set_base_value"
fun minepaint_brush_get_base_value{b,n:nat | b < n}(
    b: BrushId(b),
    id: SettingId,
    ba: !BrushArena(n)
):<!wrt> float = "ext#minepaint_brush_get_base_value"
// Yumusatilmis firca konumu @(x, y) (motor durumu StX/StY, dunya koordinati). Salt okuma: motor durumunu degistirmez
// (canvas bekleme tiki / birakma yetismesi okur).
fun minepaint_brush_smoothed{b,n:nat | b < n}(
    b: BrushId(b),
    ba: !BrushArena(n)
):<!wrt> @(float, float) = "ext#minepaint_brush_smoothed"
fun minepaint_brush_apply_startup{b,n:nat | b < n}(
    b: BrushId(b),
    ba: !BrushArena(n)
):<!wrt> void = "ext#minepaint_brush_apply_startup"

// --- Saf adim arayuzu (G22 kalibi: cekirdek istegini veri olarak dondurur, kabuk yorumlar) ---

// Dab'in yaricap sinifi. DabFinite: radius dab'in yaricapidir. DabUnbounded: anti-alias paydasi (1 - sertlik)
// binary32'de tam 0 oldu (or. yaricap 1000, sertlik 1, anti_aliasing 1e-5: (opt - min/2) / (opt + min/2) 1.0'a
// yuvarlanir); libmypaint'in ifadesi burada min_fadeout / 0 = +inf yaricap verirdi. Bolme yapilmaz: radius
// paydir (min_fadeout > 0), sertlik 1'dir ve dab tanimca sinirsizdir; canvas onu cizmeden reddeder
// (canvas/dab_pure.dats dab_plan: DabRejected, eski +inf yaricapla ayni karar). Motor durumu bundan etkilenmez.
datatype DabExtent =
    | DabFinite
    | DabUnbounded

// Motorun cizim istegi: tek dab (duz kayit; kutu/tahsis yok). Konum dunya koordinatidir; yaricap dunya pikseli
// (WorldPx, dogrusal: radius_logarithmic bir kez exp edilmis); renk DUZ [0, 1] RGB (StraightRgb: on-carpma canvas'ta
// tek yerde, canvas/dab_pure.sats premul_of); opaklik/sertlik dab basinadir; aspect >= 1 elips eksen orani; angle
// DERECE (Deg: elliptical_dab_angle ayari, libmypaint birimi; indirgenmez, canvas 360 moduna indirger); extent
// yaricap sinifi (yukarida). Birim/kodlama etiketli kayittir (sys/units.sats): ciplak float ya da baska etiketli
// deger bu alanlara verilemez (tests/negative/dab_angle_rad.dats).
typedef Dab = @{
    x = float,
    y = float,
    radius = WorldPx,
    rgb = StraightRgb,
    opaque = float,
    hardness = float,
    aspect = float,
    angle = Deg,
    extent = DabExtent
}

// Ornegin zamani (E9): gercek (kalem olayi, birakma) ya da sentetik (bekleme tiki, birakma yetismesi: kalem
// hareketsizken yumusatmanin hedefe oturmasi icin uretilen ornek). Sentetik adimda dab sayiminin zaman terimi
// (dt * dabs_per_second) 0'dir; konum/hiz/yumusatma durumlari zamanla yine ilerler. Ayar ve durum kopyasi degismez
// (eskiden dabs_per_second ayari gecici 0 yapiliyordu; kopya bir adim geriden geldigi icin tikin ilk alt adimi hala
// zaman dab'i sayiyor, geri yuklemeden sonraki ilk gercek adim saymiyordu). Argumansiz kurucular: C'de (void *)etiket.
datatype StepTime =
    | StepReal
    | StepSynthetic

// Suren hareketin durumu (duz kayit): yumusatilmis hedef, temiz basinc, gorunum yakinlastirmasi, kalan sure,
// tamamlanmis kismi dab ve hedefe kalan dab sayisi. Yalniz motor uretir ve ilerletir; kabuk tasir.
typedef Motion = @{
    target_x = float,
    target_y = float,
    pressure = float,
    viewzoom = float,
    dtime_left = double,
    dabs_moved = float,
    dabs_todo = float,
    step = StepTime
}

// Girdi orneginin turu: yeniden baslatma (ilk temas / uzun ara > 5 sn / bekleyen reset; dab yok) ya da hareket.
datatype StrokeKind =
    | StrokeRestart
    | StrokeMotion

fun minepaint_brush_stroke_kind{b,n:nat | b < n}(
    b: BrushId(b),
    dtime: double,
    ba: !BrushArena(n)
):<!wrt> StrokeKind = "ext#minepaint_brush_stroke_kind"
// Vurusu ornege oturtur (konum/basinc/yaricap/dab oranlari); dab uretmez.
fun minepaint_brush_restart{b,n:nat | b < n}(
    b: BrushId(b),
    x: float,
    y: float,
    pressure: float,
    ba: !BrushArena(n)
):<!wrt> void = "ext#minepaint_brush_restart"
// Hareketi baslatir: hedef yumusatilir, ilk dab sayisi hesaplanir. Egim, gorunum/kalem donusu ve `linear` motor
// tarafindan kullanilmaz (eski davranis), bu yuzden arayuzde yoktur.
fun minepaint_brush_motion_begin{b,n:nat | b < n}(
    b: BrushId(b),
    x: float,
    y: float,
    pressure: float,
    dtime: double,
    viewzoom: float,
    step: StepTime,
    ba: !BrushArena(n)
):<!wrt> Motion = "ext#minepaint_brush_motion_begin"
// true = siradaki dab var (dabs_moved + dabs_todo >= 1). Saf: firca durumuna bakmaz.
fun minepaint_brush_motion_pending(m: Motion):<> bool = "ext#minepaint_brush_motion_pending"
// Bir adim: durumlar ilerler, dab hesaplanir (RNG dahil) ve kalan dab sayisi yeniden olculur. Dab'i cizmek
// cagiranin isidir; motor durumu cizim sonucuna bagli degildir. Yalniz pending iken cagrilir.
fun minepaint_brush_motion_step{b,n:nat | b < n}(
    b: BrushId(b),
    m: Motion,
    ba: !BrushArena(n)
):<!wrt> @(Dab, Motion) = "ext#minepaint_brush_motion_step"
// Hareketin kalanini isler (kalan sure ve kismi dab durumlara yazilir).
fun minepaint_brush_motion_finish{b,n:nat | b < n}(
    b: BrushId(b),
    m: Motion,
    ba: !BrushArena(n)
):<!wrt> void = "ext#minepaint_brush_motion_finish"
