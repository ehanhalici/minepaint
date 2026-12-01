// src/draw_engine/brush_view.sats
// Firca motoru icin dogrusal yetenek: BRUSH_LIVE(b) olmadan firca islemi yapilamaz.
// Kanit minepaint_brush_new ile uretilir; kullanan modul minepaint_brush_claim ile odunc alir,
// minepaint_brush_stash ile geri verir.
// Firca tutamaci SOYUT duz tiptir (BrushId(b), C ABI'si int): temsili (int(b)) yalniz sahibi
// draw_engine/brush.dats'ta acik; CanvasId/LayerId/MappingId yerine verilmesi ve tamsayi islemi tip hatasidir.
//
// Saf cekirdek / emirli kabuk: motor hicbir etki kaniti (GL_IO, X_IO, ...) tutmaz ve hicbir sey cizmez. Bir girdi
// ornegi (x, y, basinc, dtime) su adimlarla islenir; her karar veri olarak doner, cizimi kabuk yapar
// (canvas/dab_driver.dats, tek `!GL_IO` tutan surucu):
//   minepaint_brush_stroke_kind     -> StrokeRestart | StrokeMotion
//   StrokeRestart: minepaint_brush_restart (dab yok)
//   StrokeMotion : m = minepaint_brush_motion_begin(...)
//                  minepaint_brush_motion_pending(m) iken @(dab, m) = minepaint_brush_motion_step(m); kabuk dab'i cizer
//                  minepaint_brush_motion_finish(m)
// Motor durumu cizim sonucuna bagli degildir (libmypaint'te oldugu gibi): adim dizisi ve float islem sirasi eski
// "hesapla + ciz" dongusuyle bit duzeyinde aynidir.

staload "sys/capability.sats"
staload "draw_engine/setting_id.sats"

#define BRUSH_CAP 8

stadef BRUSH_LIVE(b:int) = CAP(KIND_BRUSH, b)

abst@ype BrushId(b:int) = int
// Kanitsiz saklanan tutamac (canvas kaydi, katalog yukleme girisi); ~1 = yok (brush_none).
typedef BrushRef = [b:int | b >= ~1] BrushId(b)

fun brush_none(): BrushId(~1) = "ext#brush_none"

// Firca arenasi (fircalar + egri ve rng arenalari): dogrusal sahip (G25: surec omurlu global yok). Kabuk acilista
// brush_arena_new ile kurar, canvas arenasina devreder; kapanista brush_arena_free serbest birakir. Temsili yalniz
// draw_engine/brush.dats'ta acik (assume); her firca islemi arenayi `!` ile odunc alir.
absvtype BrushArena = ptr
fun brush_arena_new(): BrushArena = "ext#brush_arena_new"
fun brush_arena_free(ba: BrushArena): void = "ext#brush_arena_free"

fun minepaint_brush_new(ba: !BrushArena): [b:nat | b < BRUSH_CAP] (BRUSH_LIVE(b) | BrushId(b)) = "ext#minepaint_brush_new"

fun minepaint_brush_reset{b:nat | b < BRUSH_CAP}(
    pf: !BRUSH_LIVE(b) | b: BrushId(b),
    ba: !BrushArena
): void = "ext#minepaint_brush_reset"
fun minepaint_brush_new_stroke{b:nat | b < BRUSH_CAP}(
    pf: !BRUSH_LIVE(b) | b: BrushId(b),
    ba: !BrushArena
): void = "ext#minepaint_brush_new_stroke"
fun minepaint_brush_set_base_value{b:nat | b < BRUSH_CAP}(
    pf: !BRUSH_LIVE(b) | b: BrushId(b),
    id: SettingId,
    v: float,
    ba: !BrushArena
): void = "ext#minepaint_brush_set_base_value"
fun minepaint_brush_get_base_value{b:nat | b < BRUSH_CAP}(
    pf: !BRUSH_LIVE(b) | b: BrushId(b),
    id: SettingId,
    ba: !BrushArena
): float = "ext#minepaint_brush_get_base_value"
fun minepaint_brush_apply_startup{b:nat | b < BRUSH_CAP}(
    pf: !BRUSH_LIVE(b) | b: BrushId(b),
    ba: !BrushArena
): void = "ext#minepaint_brush_apply_startup"

// --- Saf adim arayuzu (G22 kalibi: cekirdek istegini veri olarak dondurur, kabuk yorumlar) ---

// Motorun cizim istegi: tek dab (duz kayit; kutu/tahsis yok). Konum dunya koordinatidir; renk [0, 1] RGB,
// opaklik/sertlik dab basinadir; aspect >= 1 elips eksen orani, angle radyan.
typedef Dab = @{
    x = float,
    y = float,
    radius = float,
    r = float,
    g = float,
    b = float,
    opaque = float,
    hardness = float,
    aspect = float,
    angle = float
}

// Suren hareketin durumu (duz kayit): yumusatilmis hedef, temiz basinc, gorunum yakinlastirmasi, kalan sure,
// tamamlanmis kismi dab ve hedefe kalan dab sayisi. Yalniz motor uretir ve ilerletir; kabuk tasir.
typedef Motion = @{
    target_x = float,
    target_y = float,
    pressure = float,
    viewzoom = float,
    dtime_left = double,
    dabs_moved = float,
    dabs_todo = float
}

// Girdi orneginin turu: yeniden baslatma (ilk temas / uzun ara > 5 sn / bekleyen reset; dab yok) ya da hareket.
datatype StrokeKind =
    | StrokeRestart
    | StrokeMotion

fun minepaint_brush_stroke_kind{b:nat | b < BRUSH_CAP}(
    pf: !BRUSH_LIVE(b) | b: BrushId(b),
    dtime: double,
    ba: !BrushArena
): StrokeKind = "ext#minepaint_brush_stroke_kind"
// Vurusu ornege oturtur (konum/basinc/yaricap/dab oranlari); dab uretmez.
fun minepaint_brush_restart{b:nat | b < BRUSH_CAP}(
    pf: !BRUSH_LIVE(b) | b: BrushId(b),
    x: float,
    y: float,
    pressure: float,
    ba: !BrushArena
): void = "ext#minepaint_brush_restart"
// Hareketi baslatir: hedef yumusatilir, ilk dab sayisi hesaplanir. Egim, gorunum/kalem donusu ve `linear` motor
// tarafindan kullanilmaz (eski davranis), bu yuzden arayuzde yoktur.
fun minepaint_brush_motion_begin{b:nat | b < BRUSH_CAP}(
    pf: !BRUSH_LIVE(b) | b: BrushId(b),
    x: float,
    y: float,
    pressure: float,
    dtime: double,
    viewzoom: float,
    ba: !BrushArena
): Motion = "ext#minepaint_brush_motion_begin"
// true = siradaki dab var (dabs_moved + dabs_todo >= 1). Saf: firca durumuna bakmaz.
fun minepaint_brush_motion_pending(m: Motion): bool = "ext#minepaint_brush_motion_pending"
// Bir adim: durumlar ilerler, dab hesaplanir (RNG dahil) ve kalan dab sayisi yeniden olculur. Dab'i cizmek
// cagiranin isidir; motor durumu cizim sonucuna bagli degildir. Yalniz pending iken cagrilir.
fun minepaint_brush_motion_step{b:nat | b < BRUSH_CAP}(
    pf: !BRUSH_LIVE(b) | b: BrushId(b),
    m: Motion,
    ba: !BrushArena
): @(Dab, Motion) = "ext#minepaint_brush_motion_step"
// Hareketin kalanini isler (kalan sure ve kismi dab durumlara yazilir).
fun minepaint_brush_motion_finish{b:nat | b < BRUSH_CAP}(
    pf: !BRUSH_LIVE(b) | b: BrushId(b),
    m: Motion,
    ba: !BrushArena
): void = "ext#minepaint_brush_motion_finish"

fun minepaint_brush_stash{b:nat | b < BRUSH_CAP}(
    pf: BRUSH_LIVE(b) | b: BrushId(b),
    ba: !BrushArena
): BrushId(b) = "ext#minepaint_brush_stash"
fun minepaint_brush_claim(
    raw: BrushRef,
    ba: !BrushArena
): [ok:bool][b:nat | b < BRUSH_CAP] (option_v(BRUSH_LIVE(b), ok) | bool(ok), BrushId(b)) = "ext#minepaint_brush_claim"
