// src/sys/clock_io.sats
// Zaman etkisi: saati okumak ve uyumak CLOCK_IO kanitini odunc alir (kural R11: zaman cagrilari yalniz burada).
// Kanit window_create_and_run'da uretilir; zaman olay dongusunun kenarinda okunur, canvas'a `now` degeri olarak verilir.
staload "sys/capability.sats"

stadef CLOCK_IO = ENV_IO(1)

// Saat: Unix zamani SANIYE, double (kayan nokta belirtimi; tamsayiya hic cevrilmez). Deger
// tv_sec + tv_usec / 1e6'dir (gettimeofday, iki long -> double donusumu: |tv_sec| < 2^53 iken kesin); her zaman
// sonludur (NaN/sonsuz uretilemez). Sure ve zaman asimi karsilastirmalari double farkiyla yapilir (window/input.dats).
fun get_time_seconds(pf: !CLOCK_IO | ): double = "ext#get_time_seconds"

// Uyku: mikrosaniye, isaretsiz tamsayi (C unsigned int); float yoktur. C tarafi (cprelude.h mp_sleep_usec) toplamdir:
// isaretsiz bolme/kalan, tv_nsec = (usec mod 1e6) * 1000 < 1e9 (unsigned int'e sigar), tasma ve tanimsiz davranis yok.
// Sonuc: SleepFull (tam uyudu) ya da SleepInterrupted (sinyalle erken uyandi, EINTR); cagiran (window/events.dats)
// kesintiyi tek satir loglar.
datatype SleepFate =
    | SleepFull
    | SleepInterrupted

fun sleep_usec(pf: !CLOCK_IO | usec: uint): SleepFate = "ext#sleep_usec"
