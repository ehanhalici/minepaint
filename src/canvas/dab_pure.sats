// src/canvas/dab_pure.sats
// SAF (etki kaniti yok, GL yok; M008): bir dab'in cizim karari ve tam cizim komutu. Motorun dab'i
// (draw_engine/brush_view.sats `Dab`) ve hedef (MpTarget) buradan DUZ bir kayda (DabPlan) cevrilir: kapladigi tile
// dikdortgeni, donusum parametreleri (oteleme, derece cinsinden aci, elips olcegi), karisim kipi, iki ucgen
// yelpazesinin yaricapi ve on-carpilmis renkleri. GL kabugu (canvas/dab_surface.dats) bu kaydi yorumlar: tile basina
// GL durumunu kurar ve yelpaze koselerini fan_vertex ile alir; kendisi hesap yapmaz. Tahsis yoktur (dab basina duz
// kayit). Hareket basina dab tavaninin sonucu (DabLimit) da buradadir. Gerceklemesi canvas/dab_pure.dats.
staload "canvas/layer_box.sats"
staload "canvas/surface_target.sats"
staload "draw_engine/brush_view.sats"
staload "sys/units.sats"

// Duz rengi (StraightRgb, motorun Dab.rgb'si) a alfasiyla ON-CARPILMIS renge (PremulRgba: pr = r * a, ..., pa = a)
// cevirir. Tile dokusu on-carpilmis tutar (sys/units.sats BlendEq(ENC_PREMUL, ENC_PREMUL)); yelpazeye giden her renk
// YALNIZ buradan gelir (silginin rengi siyahin on-carpimidir). Duz renk yelpazeye verilemez: etiketler farkli
// (sr/sg/sb/sa <-> pr/pg/pb/pa; tests/negative/dab_fan_straight.dats).
fun premul_of(c: StraightRgb, a: float):<> PremulRgba

// Ucgen yelpazesi: merkez (0, 0) ic renkte, FAN_SEGMENTS + 1 dis kose (ilk ve son ayni aci) dis renkte. Renkler
// on-carpilmis (glColor4f argumanlari).
#define FAN_SEGMENTS 16
typedef DabFan = @{
    radius = float,
    inner = PremulRgba,
    outer = PremulRgba
}

// Dab donusumu: glTranslatef(x, y, 0); rotate ise glRotatef(angle_deg, 0, 0, 1); scale ise glScalef(sx, sy, 1).
// angle_deg her Dab icin sonlu ve (-360, 360) icinde (360 derece moduna kesin indirgeme; NaN / +-inf aci -> 0).
typedef DabXform = @{
    x = float,
    y = float,
    rotate = bool,
    angle_deg = float,
    scale = bool,
    sx = float,
    sy = float
}

// Dab'in gorunusu, iki yelpazenin ortak kaynagi (dab_command ikisini de bundan kurar): duz renk, opaklik ve sertlik. Merkezden
// d uzakliktaki (0 merkez, 1 kenar) renk alfasi: yumusak yelpaze opaque (1 - d), sert cekirdek d <= hardness iken opaque.
// CPU arka ucu yelpaze kose renkleri yerine bunu okur (gfx_cpu/dab_kern_pure); esitlik: tests/proofs/kern_canvas.c.
typedef DabShade = @{
    rgb = StraightRgb,
    opaque = float,
    hardness = float
}

// Tek dab'in cizim komutu: kip (karisim fonksiyonu ve tile olusturma politikasi), donusum, sert cekirdek
// yelpazesi (hard ise once cizilir) ve yumusak dis yelpaze.
typedef DabCmd = @{
    mode = DrawMode,
    xform = DabXform,
    shade = DabShade,
    hard = bool,
    hard_fan = DabFan,
    soft_fan = DabFan
}

// Dab'in kapladigi tile dikdortgeni; min <= max tipte (kabugun tile donguleri metrigi buradan alir).
typedef TileSpan = [x0,x1,y0,y1:int |
    ~TILE_COORD_MAX <= x0;
    x0 <= x1;
    x1 <= TILE_COORD_MAX;
    ~TILE_COORD_MAX <= y0;
    y0 <= y1;
    y1 <= TILE_COORD_MAX
] @{
    min_tx = int(x0),
    max_tx = int(x1),
    min_ty = int(y0),
    max_ty = int(y1)
}

// Karar: DabRejected = koordinat/yaricap NaN, tile koordinat araligi disi ya da asiri genis dab (hicbir sey
// cizilmez; tipli islemsiz ret, sicak yolda log yetkisi yok); DabNoop = katmansiz hedef ya da sifira yakin yaricap
// (ret degil); DabDraw = span'daki her tile'a cmd cizilir.
datatype DabVerdict =
    | DabRejected
    | DabNoop
    | DabDraw

typedef DabPlan = @{
    verdict = DabVerdict,
    span = TileSpan,
    cmd = DabCmd
}

// Komut kurulusu (karar yok): dab_plan bunu kullanir.
fun dab_command(mode: DrawMode, d: Dab):<> DabCmd
fun dab_plan(t: MpTarget, d: Dab):<> DabPlan
// Yelpazenin i. dis kosesi (i in [0, FAN_SEGMENTS]): (r cos(2 pi i / 16), r sin(2 pi i / 16)), eski ifadeyle ayni.
fun fan_vertex(radius: float, i: natLte(FAN_SEGMENTS)):<> @(float, float)

// Dab'in karisim denklemi: on-carpilmis yelpaze rengi (PremulRgba) on-carpilmis tile'a (TILE_ENC). Silgi hedef alfayi
// oyar (BlendEraseScale: GL_ZERO, 1 - src_a), boya ustune biner (BlendPremulOver: GL_ONE, 1 - src_a).
fun dab_blend(mode: DrawMode):<> BlendEq(ENC_PREMUL, TILE_ENC)

// Hareket basina dab tavani sonucu (canvas/dab_driver.sats MAX_DABS_PER_MOTION): WithinLimit = hareket tamamlandi;
// LimitHit = en az bir hareket tavanda kesildi. Ret verisi olarak canvas arenasina kadar tasinir.
datatype DabLimit =
    | WithinLimit
    | LimitHit

fun limit_join(a: DabLimit, b: DabLimit):<> DabLimit
fun limit_hit(a: DabLimit):<> bool
