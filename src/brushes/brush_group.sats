// src/brushes/brush_group.sats
// Fırça grubunun tek kaynaklı cebirsel tanımı.
// Sıra, eski tamsayı kimlikleriyle birebir aynıdır (0..7). Her kurucu grubun FIRCA SAYISIYLA statik olarak
// indekslidir (BrushGroupN(n)): firca indeksi tipte natLt(n)'dir ve katalog islemleri (brushes/catalog.sats
// brush_name, catalog_apply_brush) toplamdir, aralik disi indeks derlenmez. Sayilar brushes/brush_sets.sats X_N ile
// ayni olmalidir: catalog.dats her kolda X_N'yi bu indekse karsi cozucuye kanitlatir (biri degisirse derlenmez).

datatype BrushGroupN(int) =
    | GroupDieterle(19)
    | GroupClassic(35)
    | GroupDeevad(36)
    | GroupFavorites(0)
    | GroupRamon(28)
    | GroupExperimental(23)
    | GroupTanda(35)
    | GroupKaerhon(20)

// Grubu bilinmeyen (saklanan) deger: firca sayisi en cok 36 (catalog.sats BRUSH_GROUP_MAX).
typedef BrushGroup = [n:nat | n <= 36] BrushGroupN(n)

// Sınır dönüşümleri: yalnızca dış dünya tamsayılarını (session dosyası) çevirir.
// Duz demet (Option kutulu kurucusu her cagrida bellek ayirir, GC yok): @(gecerli_mi, grup).
// Gecersiz girdide grup GroupDieterle (tablonun 0. girdisi; kullanilmamali).
fun brush_group_try(g: int):<> @(bool, BrushGroup)
// Tipli kod -> grup (toplam; sekme indeksi gibi zaten [0, 8) araliginda olan degerler icin).
fun brush_group_at(k: natLt(8)):<> BrushGroup
// Grup kodu tipte [0, 8) araligindadir.
fun brush_group_to_int{n:int}(g: BrushGroupN(n)):<> [k:nat | k < 8] int(k)
