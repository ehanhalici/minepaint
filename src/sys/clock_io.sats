// src/sys/clock_io.sats
// Zaman etkisi: saati okumak ve uyumak CLOCK_IO kanitini odunc alir (kural R11: zaman cagrilari yalniz isletim sistemi
// arka ucunda). Kanit window_create_and_run'da uretilir; zaman olay dongusunun kenarinda okunur, canvas'a `now` degeri
// olarak verilir. Yuz isletim sisteminden bagimsizdir; gerceklemesi secili arka uctadir (src/os_<ad>/os_clock.dats).
staload "sys/capability.sats"

stadef CLOCK_IO = ENV_IO(1)

// Saat: tekduze saat SANIYE (geri gitmez, saat ayarindan etkilenmez; baslangic noktasi belirsiz, yalniz farklari
// anlamlidir), double (kayan nokta belirtimi; tamsayiya hic cevrilmez). Her zaman sonludur (NaN/sonsuz uretilemez).
// Sure ve zaman asimi karsilastirmalari double farkiyla yapilir (window/input.dats).
// Saat okunamazsa @(false, 0.0) doner (tipli ret; datatype degil, kutusuz): cagiran (window/events.dats) tek satir
// loglar ve 0.0'i kullanir. @(true, t) normal yoldur.
typedef TimeRead = @(bool, double)

fun get_time_seconds(pf: !CLOCK_IO | ):<!exn,!ref,!wrt> TimeRead = "ext#get_time_seconds"
// Okunamayan saatin gunluk satiri: nedeni (hangi isletim sistemi cagrisi) yalniz arka uc bilir.
fun clock_refused_line():<> string = "ext#clock_refused_line"

// Uyku: mikrosaniye, indeksli isaretsiz tamsayi (C unsigned int); float yoktur, gerceklemesi toplamdir.
// Sonuc: SleepFull (tam uyudu) ya da SleepInterrupted (erken uyandi); cagiran (window/events.dats) kesintiyi tek satir
// loglar.
datatype SleepFate =
    | SleepFull
    | SleepInterrupted

fun sleep_usec(pf: !CLOCK_IO | usec: [u:nat] uint(u)):<!exn,!ref,!wrt> SleepFate = "ext#sleep_usec"
