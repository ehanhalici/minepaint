// src/sys/clock_io.sats
// Zaman etkisi: saati okumak ve uyumak CLOCK_IO kanitini odunc alir (kural R11: zaman cagrilari yalniz burada).
// Kanit window_create_and_run'da uretilir; zaman olay dongusunun kenarinda okunur, canvas'a `now` degeri olarak verilir.
staload "sys/capability.sats"

stadef CLOCK_IO = ENV_IO(1)

// Saat: monoton saat SANIYE (CLOCK_MONOTONIC: geri gitmez, saat ayarindan etkilenmez; baslangic noktasi belirsiz,
// yalniz farklari anlamlidir), double (kayan nokta belirtimi; tamsayiya hic cevrilmez). Deger tv_sec + tv_nsec / 1e9'dur
// (clock_gettime, iki long -> double donusumu: |tv_sec| < 2^53 iken kesin); her zaman sonludur (NaN/sonsuz uretilemez).
// Sure ve zaman asimi karsilastirmalari double farkiyla yapilir (window/input.dats).
// clock_gettime basarisizsa @(false, 0.0) doner (tipli ret; datatype degil, kutusuz): cagiran (window/events.dats) tek
// satir loglar ve 0.0'i kullanir. @(true, t) normal yoldur.
typedef TimeRead = @(bool, double)

fun get_time_seconds(pf: !CLOCK_IO | ):<!exn,!ref,!wrt> TimeRead = "ext#get_time_seconds"

// Uyku: mikrosaniye, indeksli isaretsiz tamsayi (C unsigned int); float yoktur. Gerceklemesi (sys/libc.dats) toplamdir:
// prelude g1 bolme/kalan, tv_nsec = (usec mod 1e6) * 1000 < 1e9 tipte kanitli (sys/bounded_uint.hats bounded_umul);
// nanosleep'e dogrudan baglidir.
// Sonuc: SleepFull (tam uyudu) ya da SleepInterrupted (sinyalle erken uyandi, EINTR); cagiran (window/events.dats)
// kesintiyi tek satir loglar.
datatype SleepFate =
    | SleepFull
    | SleepInterrupted

fun sleep_usec(pf: !CLOCK_IO | usec: [u:nat] uint(u)):<!exn,!ref,!wrt> SleepFate = "ext#sleep_usec"
