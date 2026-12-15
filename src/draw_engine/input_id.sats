// Mapping input identity. Tags 0..17 are the input slots.
datatype InputId =
    | InPressure
    | InRandom
    | InStroke
    | InDirection
    | InTiltDeclination
    | InTiltAscension
    | InSpeed1
    | InSpeed2
    | InCustom
    | InDirectionAngle
    | InAttackAngle
    | InTiltDeclinationX
    | InTiltDeclinationY
    | InGridmapX
    | InGridmapY
    | InViewzoom
    | InBrushRadius
    | InBarrelRotation

// Tag kodlari yalniz bu sinirda: ix = tipli indeks (derleme zamaninda < 18), at = tipli indeksin varyanti (toplam;
// katalog tablolari InputIx saklar). Ham int'ten ayristirici yoktur.
typedef InputIx = [k:nat | k < 18] int(k)

fun input_ix(id: InputId):<> InputIx = "ext#"
fun input_at(k: InputIx):<> InputId = "ext#"

// Girdi cercevesi: her mapping girdisinin (InputId) bu adimdaki degeri. Kayit literalinde her alan zorunludur (eksik
// alan derlenmez: tests/negative/input_frame_missing.dats): yeni girdi eklemek, onu hesaplamak ya da draw_engine/brush.dats
// input_neutral ile acikca notr birakmak demektir. Alan adlari kurucu adinin `In`'siz kucuk harfidir; alan sirasi ve
// girdi dizisinin (brush.dats eval_step_inputs) sirasi kurucu sirasidir (scripts/check_settings.py S006).
typedef InputFrame = @{
    pressure = float,
    random = float,
    stroke = float,
    direction = float,
    tiltdeclination = float,
    tiltascension = float,
    speed1 = float,
    speed2 = float,
    custom = float,
    directionangle = float,
    attackangle = float,
    tiltdeclinationx = float,
    tiltdeclinationy = float,
    gridmapx = float,
    gridmapy = float,
    viewzoom = float,
    brushradius = float,
    barrelrotation = float
}
