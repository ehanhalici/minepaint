// src/win_x11/xi2_pure.sats
// XInput2 kalem yolunun SAF kararlari (M008: etki kaniti ve ham X yuzu yok). Kabuk (win_x11/xi2.dats) aygit listesini
// ve ham olay verisini X_IO ile okur; yuva durum makinesi, yeniden tarama sinirlamasi, basinc normalizasyonu ve olay
// turu siniflamasi buradadir.

// Yuva durumu (yuva = sunucu aygit kimligi). Ham olay yalniz DevStylus/DevEraser yuvasinda basinc gunceller; diger her
// durum olayi yok sayar. Gecisler:
//   tarama: DevUnknown -> DevMouse | DevStylus | DevEraser (listede olan aygit; master/fare/XTEST/klavye DevMouse)
//   ilk ham olay DevUnknown yuvadan: BIR tazeleme; kimlik hala yoksa DevIgnored + tek log satiri
//   DevIgnored: "gorulmus, kullanilamaz" -> olaylari tazeleme TETIKLEMEZ; isaret yalniz ScanFresh ile silinir
datatype DevSlot =
    | DevUnknown
    | DevIgnored
    | DevMouse
    | DevStylus
    | DevEraser

// Taramanin nedeni: tablonun temizlenmesinde DevIgnored isaretinin unutulup unutulmayacagi.
//   ScanFresh: kurulum ve XI_HierarchyChanged (aygit eklendi/cikarildi/etkinlesti): tum yuvalar unutulur.
//   ScanKeepIgnored: XI_DeviceChanged (sinif degisimi / slave gecisi) ve bilinmeyen kimlik: aygit kumesi
//   degismedi sayilir, DevIgnored yuvalar (taramada bulunmadikca) isaretli kalir.
datatype ScanCause =
    | ScanFresh
    | ScanKeepIgnored

// Tablo temizlenirken yuvanin yeni durumu.
fun slot_after_clear(s: DevSlot, cause: ScanCause):<> DevSlot = "ext#xi2_slot_after_clear"
// Basinc ekseni olan aygit kalemdir (adi fare olsa da); silgi silgi kalir.
fun slot_with_pressure(s: DevSlot):<> DevSlot = "ext#xi2_slot_with_pressure"

// Ham olayin yuvasina gore yol. Yeniden tarama sinirlamasi: yalniz DevUnknown yuva tarama ister (RouteRescan);
// DevIgnored (taramadan sonra hala bilinmeyen) bir daha tarama tetiklemez.
datatype SlotRoute =
    | RouteRescan
    | RouteStylus
    | RouteEraser
    | RouteDrop

fun slot_route(s: DevSlot):<> SlotRoute = "ext#xi2_slot_route"

// Tek tazelemeden sonra yuva hala bilinmiyorsa: yuva DevIgnored olur ve tek satir loglanir (RescanStillUnknown).
datatype RescanVerdict =
    | RescanFound
    | RescanStillUnknown

fun rescan_verdict(s: DevSlot):<> RescanVerdict = "ext#xi2_rescan_verdict"

// Tarama sonu raporu oncekiyle ayni mi: ayni sirada ayni retler (same), ayni sayi ve ayni tasma bayragi.
fun rej_unchanged(
    same: bool,
    n: int,
    prev_n: int,
    over: bool,
    prev_over: bool
):<> bool = "ext#xi2_rej_unchanged"

// --- Basinc ---
// Ham degerin [min, max] araligina gore [0, 1] normalizasyonu (aralik bos/ters ise 1 genislik; kirpma ret degil,
// olcek politikasidir).
fun pressure_normalize(
    raw_val: double,
    min_v: double,
    max_v: double
):<> float = "ext#xi2_pressure_normalize"

// XI2 ham olay turu (evtype) siniflamasi.
datatype Xi2EvKind =
    | Xi2EvHierarchy
    | Xi2EvDeviceChanged
    | Xi2EvRawPress
    | Xi2EvRawOther
    | Xi2EvOther

fun xi2_ev_kind_of(evtype: int):<> Xi2EvKind = "ext#xi2_ev_kind_of"

// Basma olayinda en az 0.05 basinc: dokunus ani sifir basincla kaybolmaz.
fun pressure_for_event(k: Xi2EvKind, norm: float):<> float = "ext#xi2_pressure_for_event"

// Bildirilen eksen araligi: max <= min ise min + 1 (bos aralik bolen olmasin).
fun axis_max_of(min_v: double, max_v: double):<> double = "ext#xi2_axis_max_of"

// --- Sinir aralik tipleri (dis veri, kabukta BIR kez ayristirilir) ---
// XI2 protokolunde aygit sayisi, aygitin sinif sayisi ve valuator (eksen) numarasi CARD16'dir: her gercek deger
// [0, XI2_CARD16_MAX] icindedir. Xlib bunlari C int olarak verir; kabuk (win_x11/xi2.dats) xi2_card16_try ile ayristirir.
// Negatif deger (Card16Negative) ve ust sinir asimi (Card16TooLarge) ayri retlerdir (gorunur log satiri; sessiz kirpma
// yok). Aralik tipi tarama dongulerinin ve maske aritmetiginin tasmasiz kanitini verir (sys/bounded_int.hats).
#define XI2_CARD16_MAX 65535
typedef Xi2Card16 = [n:nat | n <= XI2_CARD16_MAX] int(n)

datatype Card16Verdict =
    | Card16Ok
    | Card16Negative
    | Card16TooLarge

// Ret durumunda deger 0'dir ve kullanilmaz (cagiran karari denetler).
fun xi2_card16_try(i: int):<> @(Card16Verdict, Xi2Card16) = "ext#xi2_card16_try"

// Ham olay valuator maskesinin BAYT uzunlugu: protokolde CARD16 adet 4 baytlik kelime, yani [0, XI2_MASK_LEN_MAX].
// Maskedeki bit sayisi (8 * uzunluk) en cok XI2_MASK_BITS_MAX'tir. Aralik disi uzunluk @(false, 0): olay ornegi
// reddedilir (win_x11/xi2_axis.dats AxisMaskRejected).
#define XI2_MASK_LEN_MAX 262140
#define XI2_MASK_BITS_MAX 2097120
typedef Xi2MaskLen = [n:nat | n <= XI2_MASK_LEN_MAX] int(n)

// Dolgu degeri bayrakla tipte bagli: bayrak `bool(b)`, deger `int(n)`, b || n == 0 (sys/arena.hats NatTry kalibi).
typedef Xi2MaskLenTry = [b:bool][n:nat | n <= XI2_MASK_LEN_MAX; b || n == 0] @(bool(b), int(n))

fun xi2_mask_len_try(i: int):<> Xi2MaskLenTry = "ext#xi2_mask_len_try"
