// src/sys/time_units.sats
// Zaman birimleri (S4, S7): uc ayri zaman tabani etiketli duz kayittir (tek double; maliyetsiz, tahsis yok). Etiket
// tipin parcasidir: bir tabandaki deger digerinin yerine DERLENMEZ (tests/negative/time_clock_as_xtime.dats).
// patsopt tek alanli kaydi alaninin tipiyle temsil eder (ATSSELrecsin): uretilen C'de duz double, kopya ya da dal yok.
//   XSec     X sunucusunun olay zamani (saniye; ButtonPress/ButtonRelease/MotionNotify `time` alani ms / 1000, sinirda
//            BIR kez cozulur). CARD32 oldugundan ~49.7 gunde sarar. Vurus zamani YALNIZ bu tabandadir.
//   ClockSec Kabugun okudugu yerel saat (sys/clock_io.sats get_time_seconds; bugun gettimeofday: duvar saati, ileri ya
//            da geri atlayabilir). Kare zamanlamasi, arayuz animasyonu ve kalem zaman asimi bu tabandadir.
//   Dur      Iki ayni-taban ornegin farki (saniye).
// Iki taban arasinda tek kopru bekleme tikidir (window/step_pure.dats tick_time: son hareketin XSec'i + o andan beri
// gecen ClockSec suresi).
typedef XSec = @{xsec = double}
typedef ClockSec = @{clk = double}
typedef Dur = @{dur = double}
