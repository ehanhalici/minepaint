// src/ui/slider_id.sats
// Fırça kaydırıcılarının kapalı kümesi. Sıra, kenar çubuğundaki sırayla (0..7) aynıdır.

datatype SliderId =
    | SliderSize
    | SliderOpaque
    | SliderSharp
    | SliderGrain
    | SliderPigment
    | SliderSmooth
    | SliderPressure
    | SliderTwist

// Sınır dönüşümleri: yalnızca düzen indeksini (0..7) çevirir.
// Duz demet (Option kutulu kurucusu her cagrida bellek ayirir, GC yok): @(gecerli_mi, kimlik).
// Gecersiz girdide kimlik SliderSize (kullanilmamali).
fun slider_id_try(i: int):<> @(bool, SliderId)
// Tipli indeks (0..7, derleme zamaninda kanitli) -> kimlik; ret yolu yoktur.
fun slider_id_at{k:nat | k < 8}(k: int(k)):<> SliderId
fun slider_id_to_int(s: SliderId):<> [k:nat | k < 8] int(k)

// Kenar cubugunda GORUNEN kaydirici satirlari: SLIDER_ROWS satir, PİGMENT gizli (motor paint_mode'u okumaz; pigment
// fazina dek: doc/yapilacaklar/pigment-spektral-karisim.md). Kimlik, durum ve oturum satiri sekiz kaydiricinin
// hepsi icin kalir; yalniz cizim ve isabet bu tabloyu yurur. Satir r: 0..3 -> kaydirici r, 4..6 -> kaydirici r + 1.
#define SLIDER_ROWS 7
fun slider_row_id{r:nat | r < SLIDER_ROWS}(r: int(r)):<> SliderId
