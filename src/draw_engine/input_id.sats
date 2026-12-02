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
