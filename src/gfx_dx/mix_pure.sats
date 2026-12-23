// src/gfx_dx/mix_pure.sats
// SAF: karisim denkleminin (sys/units.sats BlendEq) Direct3D karsiligi. Denklem basina tek satir vardir ve satirin numarasi
// TIPTEDIR: acilista satirdan kurulan durum nesnesi (gfx_dx/d3d.sats DkBlend(i)) yalniz ayni denklemle secilebilir.
staload "sys/units.sats"

#define MIX_OVER 0
#define MIX_ERASE 1
#define MIX_ONTO 2
#define MIX_STRAIGHT 3
datatype Mix(i:int, s:int, d:int) =
    | MixOver(MIX_OVER, ENC_PREMUL, ENC_PREMUL)
    | MixErase(MIX_ERASE, ENC_PREMUL, ENC_PREMUL)
    | MixOnto(MIX_ONTO, ENC_PREMUL, ENC_OPAQUE)
    | MixStraight(MIX_STRAIGHT, ENC_STRAIGHT, ENC_OPAQUE)
fun mix_of{s,d:int}(eq: BlendEq(s, d)):<> [i:int] Mix(i, s, d)

datatype Factor =
    | FactorZero
    | FactorOne
    | FactorSrcAlpha
    | FactorInvSrcAlpha
// alpha = false: hedefin alfasi yazilmaz (ENC_OPAQUE: arka tamponun alfasi temizlemedeki 1'de kalir; dock yedegi ondan
// kopyalanir ve opaktir).
typedef MixRow = @{src = Factor, dst = Factor, alpha = bool}
fun mix_row{i,s,d:int}(m: Mix(i, s, d)):<> MixRow
