// src/sys/screen_px.sats
// Ekran tamsayilarinin aralik tipleri (yalniz tip; gerceklemesi yok). Pencere olayindan gelen pencere boyutu, imlec konumu,
// kaydirma konumu ve tekerlek adimi canvas/ui girisinde (cv_*, widgets_*) BIR kez bu tiplere ayristirilir (G14:
// aralik disi deger tipli ve gorunur ret, sessiz kirpma yok); ic katmanin tamsayi aritmetigi bu araliklardan tasmasiz
// kanitlanir (sys/bounded_int.hats, T003). Ayristiricilar: sys/bounded_int.hats screen_extent_try / screen_pos_try.

// X11 pencere boyutu ve konumu 16 bitlik alanlardir (boyut CARD16, konum INT16; XI2 konumu da ekran icindedir):
// |deger| <= 65535 her gercek X degerini kapsar.
#define SCREEN_PX_MAX 65535

// Pencere / panel boyutu (piksel): [0, SCREEN_PX_MAX].
typedef ScreenExtent = [n:nat | n <= SCREEN_PX_MAX] int(n)
// Imlec konumu (pencere koordinati, piksel): [-SCREEN_PX_MAX, SCREEN_PX_MAX].
typedef ScreenPos = [x:int | ~SCREEN_PX_MAX <= x; x <= SCREEN_PX_MAX] int(x)
// Tekerlek adimi: ~1 yukari, 1 asagi (kabuk window/step_pure.dats wheel_direction bu tipte uretir).
typedef WheelStep = [d:int | ~1 <= d; d <= 1] int(d)
// Kenar cubugu yerel imlec konumu: ScreenPos - kenar cubugunun sol kenari (iki [-SCREEN_PX_MAX, SCREEN_PX_MAX] farki):
// [-2 * SCREEN_PX_MAX, 2 * SCREEN_PX_MAX]. ScreenPos bu tipin altkumesidir.
typedef LocalPx = [x:int | ~131070 <= x; x <= 131070] int(x)

// HiDPI arayuz olcegi, CEYREK birim: q / 4 = fiziksel piksel / mantiksal piksel; [4, 12] = %100 .. %300. Acilista bir
// kez `Xft.dpi` X kaynagindan (ui/ui_scale.dats ui_scale_parse) okunur; aralik disi deger ret ve q = 4'tur (kirpma yok).
// Arayuz yerlesimi mantiksal pikseldedir; olcek yalniz sinirda (cizim izdusumu, imlec donusumu, dock fiziksel
// genisligi; window/step_pure.dats) uygulanir.
typedef ScaleQ = [q:int | 4 <= q; q <= 12] int(q)
