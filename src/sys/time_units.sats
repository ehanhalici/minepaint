// src/sys/time_units.sats
// Zaman birimleri (S4, S7): uc ayri zaman tabani etiketli duz kayittir (tek double; maliyetsiz, tahsis yok). Etiket
// tipin parcasidir: bir tabandaki deger digerinin yerine DERLENMEZ (tests/negative/time_clock_as_xtime.dats).
// patsopt tek alanli kaydi alaninin tipiyle temsil eder (ATSSELrecsin): uretilen C'de duz double, kopya ya da dal yok.
//   EventSec Olayin pencere sistemindeki zamani (saniye; isaretci olaylarinin 32 bit milisaniyesi / 1000, sinirda
//            BIR kez cozulur). 32 bit oldugundan ~49.7 gunde sarar. Vurus zamani YALNIZ bu tabandadir.
//   ClockSec Kabugun okudugu monoton saat (sys/clock_io.sats get_time_seconds; CLOCK_MONOTONIC: geri gitmez, saat
//            ayarindan etkilenmez). Kare zamanlamasi, arayuz animasyonu ve kalem zaman asimi bu tabandadir.
//   Dur      Iki ayni-taban ornegin farki (saniye).
// Iki taban arasinda tek kopru bekleme tikidir (window/step_pure.dats tick_time: son hareketin EventSec'i + o andan beri
// gecen ClockSec suresi).
typedef EventSec = @{esec = double}
typedef ClockSec = @{clk = double}
typedef Dur = @{dur = double}
