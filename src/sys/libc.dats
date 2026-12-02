#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/io_box.sats"
staload "sys/fs_io.sats"
staload "sys/buf.sats"
staload "sys/clock_io.sats"
staload "sys/log_io.sats"
staload "sys/mem_io.sats"
staload "sys/nzfloat.sats"
#include "sys/airlock.hats"
#include "sys/bounded_int.hats"

// Saat ve uyku dogrudan libc'ye baglanir (C yardimcisi yoktur). Yapilar `$extype_struct` ile, ikisi de LP64'te
// iki `long` alanlidir (time_t, suseconds_t, long). Sonuc int'i ATS'te tuketilir: sifirdan farkli donus tipli ret olur.
typedef mp_timeval = $extype_struct "struct timeval" of {
    tv_sec = lint,
    tv_usec = lint
}

typedef mp_timespec = $extype_struct "struct timespec" of {
    tv_sec = lint,
    tv_nsec = lint
}

extern fun c_gettimeofday(tv: &mp_timeval, tz: ptr null): int = "mac#gettimeofday"
extern fun c_nanosleep(req: &mp_timespec, rem: ptr null): int = "mac#nanosleep"
extern fun c_getenv(name: string): Stropt0 = "mac#getenv"

// POSIX gettimeofday basarida 0, hatada -1 doner (Linux: yalniz gecersiz isaretci, burada tv bir yigin degiskenidir ve
// tz NULL; yani pratikte hic). Hata deger olarak doner: @(false, 0.0); cagiran (window/events.dats) tek satir loglar.
implement get_time_seconds(pf | ) = let
    var tv: mp_timeval
    val () = tv.tv_sec := 0L
    val () = tv.tv_usec := 0L
    val r = c_gettimeofday(tv, the_null_ptr)
in
    if r = 0 then let
        val sec = g0int2float_lint_double(tv.tv_sec)
        val usec = g0int2float_lint_double(tv.tv_usec)
    in
        @(true, g0float_add_double(sec, dlit_div(usec, FL_1000000())))
    end else
        @(false, 0.0)
end

implement getenv_or_empty(pf | name) = let
    val v = c_getenv(name)
in
    // getenv NULL ise (degisken tanimsiz) bos dize: belgelenmis sozlesme (fs_io.sats), hata degil
    if stropt_is_some(v) then stropt_unsome(v) else ""
end

implement log_error(pf | msg) = fprintln!(stderr_ref, msg)

// nanosleep: tv_nsec = (usec mod 1e6) * 1000 < 1e9 her zaman kurulur (isaretsiz bolme/kalan; tasma yok: tv_sec <= 4294,
// tv_nsec < 1e9 uint'e sigar), yani EINVAL yoktur; tek hata yolu sinyalle erken uyanmadir (EINTR, -1).
implement sleep_usec(pf | usec) = let
    var ts: mp_timespec
    val () = ts.tv_sec := g0uint2int_uint_lint(g0uint_div_uint(usec, 1000000u))
    val () =
        ts.tv_nsec := g0uint2int_uint_lint(g0uint_mul_uint(g0uint_mod_uint(usec, 1000000u), 1000u))
in
    if c_nanosleep(ts, the_null_ptr) = 0 then
        SleepFull()
    else
        SleepInterrupted()
end

// --- Bellek sinirinin tek yeri (kural R10): ham tahsis/serbest birakma yalniz bu dosyada cagrilir. ---
// G25: heap_new/heap_free ATS_MALLOC/ATS_MFREE ile AYNI ayiricidir (src/sys/memalloc.c, ATS_MEMALLOC_USER);
// sayaclar (sys/mem_io.sats) her ikisini de gorur. Ayirici NULL dondurmez: hata yapilandirilmis satir + exit(70).
// GUVENILEN C SOZLESMESI (agz): sayan ayirici NULL dondurmez; tahsis hatasinda `"event":"alloc_failed"` + exit(70)
// (src/sys/memalloc.c mp_mem_alloc_site; tests/alloc/alloc_fail.dats bunu calisma zamaninda sinar). Denetim ATS'te
// yapilmaz: olumcul yardimci libc.dats'i baska birime baglardi (tests/alloc ortak birimleri yalniz libc + effect_root).
extern fun c_mem_calloc(n: size_t, sz: size_t): [l:agz] ptr(l) = "mac#atsruntime_calloc_user"
extern fun c_mem_free(p: ptr): void = "mac#atsruntime_mfree_user"

// heap_new sifirlanmis bellek dondurur (calloc). NULL olmamasi tiptedir (`agz`), dayanagi c_mem_calloc sozlesmesi.
extern fun heap_new(sz: size_t): [l:agz] ptr(l) = "ext#heap_new"

implement heap_new(sz) = c_mem_calloc(g0int2uint_int_size(1), sz)

extern fun heap_free(p: ptr): void = "ext#heap_free"

implement heap_free(p) = c_mem_free(p)

// --- Ayirici sayaclari (sys/mem_io.sats) ---
// Sayac C'de long'dur ve INT_MAX'a doyurularak int dondurulur (memalloc.c): sonuc [0, INT_MAX].
extern fun c_mem_live_blocks(): [n:nat | n <= INT_MAX] int(n) = "mac#mp_mem_live_blocks"
extern fun c_mem_live_bytes(): [n:nat] lint(n) = "mac#mp_mem_live_bytes"
extern fun c_mem_first(): ptr = "mac#mp_mem_first"
extern fun c_mem_next(h: ptr): ptr = "mac#mp_mem_next"
extern fun c_mem_block_size(h: ptr): lint = "mac#mp_mem_block_size"
extern fun c_mem_block_site(h: ptr): lint = "mac#mp_mem_block_site"

implement mem_live_blocks() = c_mem_live_blocks()

// Canli blok dokumu: olcu k = kalan canli blok sayisi (liste uzunlugu sayaca esittir). k bir C int'idir
// (mp_mem_live_blocks INT_MAX'a doyurur): ust sinir tipte, `k - 1` tasmasiz.
fun mem_dump_blocks{k:nat | k <= INT_MAX} .<k>. (pfl: !LOG_IO | h: ptr, k: int(k)): void =
    if k > 0 then (
        if h > the_null_ptr then let
            val () =
                fprint!(stderr_ref, "{\"level\":\"info\",\"event\":\"mem_live_block\",\"bytes\":")
            val () = fprint!(
                stderr_ref,
                c_mem_block_size(h),
                ",\"site_offset\":",
                c_mem_block_site(h),
                "}"
            )
            val () = fprint_newline(stderr_ref)
        in
            mem_dump_blocks(pfl | c_mem_next(h), k - 1)
        end else
            ()
    ) else
        ()

fn mem_summary_line(pfl: !LOG_IO | ): void = let
    val () = fprint!(
        stderr_ref,
        "{\"level\":\"info\",\"event\":\"mem_live\",\"blocks\":",
        c_mem_live_blocks()
    )
    val () = fprint!(stderr_ref, ",\"bytes\":", c_mem_live_bytes(), "}")
in
    fprint_newline(stderr_ref)
end

extern fun c_mem_alloc_calls(): lint = "mac#mp_mem_alloc_calls_total"

implement mem_alloc_mark(pfl, pff | phase) =
    if getenv_or_empty(pff | "MINEPAINT_MEMCHECK") = "3" then let
        val () =
            fprint!(stderr_ref, "{\"level\":\"info\",\"event\":\"mem_allocs\",\"phase\":\"", phase)
        val () = fprint!(stderr_ref, "\",\"calls\":", c_mem_alloc_calls(), "}")
    in
        fprint_newline(stderr_ref)
    end else
        ()

implement mem_live_report(pfl, pff |) = let
    val mode = getenv_or_empty(pff | "MINEPAINT_MEMCHECK")
in
    if (mode = "1") || (mode = "3") then
        mem_summary_line(pfl | )
    else if mode = "2" then let
        val () = mem_dump_blocks(pfl | c_mem_first(), c_mem_live_blocks())
    in
        mem_summary_line(pfl | )
    end else
        ()
end

// --- Dosya sahipligi (sanctioned assume: FileP) ---
// GUVENILEN DEGISMEZ (FileP(l)): deger, fopen(3)'un dondurdugu adres l'dir; l > null ise henuz fclose edilmemis bir
// `FILE *`'dir (File = [l:agz] FileP(l)), degilse basarisiz fopen'in NULL'udur.
//   * Adres indeksi TIPTE (`ptr l`); acik/acilmamis ayrimi file_is_open'in ptr_isnot_null sonucudur (bool(l > null)).
//   * fopen'dan geldigi ve tam bir kez fclose edildigi: tipte DEGIL, bu dosyanin yazari korur. Dogrusallik
//     (absvtype FileP) disarida kopyalamayi/unutmayi engeller; burada kurucu yalniz file_open, tuketici yalniz
//     file_close_ok (acik) ve file_unopened (NULL)'dir.
// INDIRGENEMEZ: `FILE *` C kutuphanesinin isaretcisidir; "fopen'dan geldi, kapanmadi" olgusu ATS tipiyle
// ifade edilemez (dis kutuphane durumu). Soyut tipin gerceklemesi ATS'te yalniz assume'dur.
assume FileP(l:addr) = ptr(l)

extern fun c_fopen{n:int}(path: !Text(n), mode: string): [l:addr] ptr(l) = "mac#fopen"
extern fun c_fclose(f: ptr): int = "mac#fclose"

implement file_open{n}(pf | path, mode) = c_fopen(path, mode)

implement file_is_open(f) = ptr_isnot_null(f)

// Acilmamis tutamac NULL'dur: kapatilacak akis yoktur.
implement file_unopened(f) = ()

implement file_close_ok(pf | f) = c_fclose(f) = 0

extern fun c_ferror(f: ptr): int = "mac#ferror"

implement file_read_stop(pf | f) =
    if c_ferror(f) = 0 then
        ReadStopEof()
    else
        ReadStopError()

extern fun c_unlink{n:int}(path: !Text(n)): int = "mac#unlink"

implement file_remove{n}(pf | path) = c_unlink(path) = 0

// --- Tampon sahipligi (sanctioned assume: Buf, Text, TextRaw) ---
// Temsil `[l:agz] ptr l`: NULL olmamasi TIPTEDIR (heap_new'un donus tipinden; dayanagi c_mem_calloc sozlesmesi).
// Bayt gorunumu (bytes_v) TASINMAZ: tamponun tum okur/yazarlari C baglamalaridir (fgets, snprintf, sscanf,
// XNextEvent ...; C ptr gorur) ve NUL degismezi bytes_v ile ifade edilemez (icerik indekslenmez); gorunum yalniz
// ayirici baglamasina yeni bir guvenilen imza eklerdi. Kalan GUVENILEN DEGISMEZLER (bu dosyanin yazari korur):
//   Buf(k, n)  : (B1) deger, heap_new(n) ile sayan ayiricidan alinmis, EN AZ n baytlik, henuz serbest
//                birakilmamis blogun basidir; (B2) tam bir kez heap_free edilir (buf_free; dogrusallik disarida).
//                k yalniz tur etiketidir (temsilde iz yok); XEv/Swa/Hints icin sizeof <= 256 cprelude.h'de
//                negatif dizi boyutlu typedef ile derleme zamaninda dogrulanir (cprelude.h).
//   Text(n)    : B1 + B2 (text_new / text_free) + (T1) indeks n-1'deki bayt 0'dir. T1'i kuranlar yalniz:
//                text_new (calloc sifirli bellek, n >= 1) ve text_seal (c_text_store_last: s[n-1] = 0). Bu dosyada
//                Text ve TextRaw ayni temsildir; disarida (text_io.dats dahil) soyutturlar ve T1'i bozan her C
//                yazicisi `!Text(n) >> TextRaw(n)` tiplidir (R19).
//   TextRaw(n) : B1 + B2; T1 garantisi YOK (C yazicisi n bayta kadar yazdi, sonlandirmamis olabilir).
// C yazicilarinin n bayti asmamasi (kapasite tipte n'e esit verilir) C kutuphanesine guvendir (G18 imzalari).
// INDIRGENEMEZ: tamponlar C islevlerine (Xlib, snprintf, fgets) isaretci olarak verilir; ATS'in bayt gorunumleri
// (bytes_v) bu C yazicilarinin sozlesmesini (NUL, en cok n bayt) tasiyamaz ve gorunum ayirici baglamasina yeni bir
// guvenilen imza eklerdi. Uc tip de ayni temsili paylasir; her biri ayri soyut ad oldugu icin ayri assume gerekir.
assume Buf(k,n) = [l:agz] ptr(l)
assume Text(n) = [l:agz] ptr(l)
assume TextRaw(n) = [l:agz] ptr(l)

implement buf_new{k}{n}(n) = heap_new(g0int2uint_int_size(n))

implement buf_free{k}{n}(b) = heap_free(b)

implement text_new{n}(n) = heap_new(g0int2uint_int_size(n))

implement text_free{n}(b) = heap_free(b)

// Muhur: son bayta (indeks n-1) 0 yazar (tek depolama). n >= 1 tipte; n-1 C'de hesaplanir (n >= 1 iken tasmaz ve
// tamponun icindedir: Text/TextRaw(n) en az n baytlik bloktur).
extern fun c_text_store_last{n:pos}(b: !TextRaw(n), n: int(n)): void = "mac#mp_text_store_last"

implement text_seal{n}(b, n) = c_text_store_last{n}(b, n)

// text_len: sinirli ozyineleme (olcu n - 1 - i); son bayt sifir oldugundan (Text degismezi) tarama n-1'de durur.
fun text_scan{n:pos | n <= INT_MAX}{i:nat | i < n} .<n-i>. (
    b: !Text(n),
    n: int(n),
    i: int(i)
): [m:nat | m < n] int(m) =
    if i + 1 < n then (
        if text_at{n,i}(b, i) = 0 then
            i
        else
            text_scan(b, n, i + 1)
    ) else
        i

// n <= INT_MAX tipte (buf.sats on kosulu): tarama dogrudan baslar, dal yoktur.
implement text_len{n}(b, n) = text_scan(b, n, 0)
