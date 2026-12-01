#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/io_box.sats"
staload "sys/fs_io.sats"
staload "sys/buf.sats"
staload "sys/clock_io.sats"
staload "sys/log_io.sats"
staload "sys/mem_io.sats"
#include "sys/airlock.hats"

typedef mp_timeval = $extype_struct "mp_timeval" of {
    tv_sec = lint,
    tv_usec = lint
}

extern fun memset(p: ptr, v: int, sz: size_t): ptr = "mac#"

extern fun c_sleep_usec(usec: uint): int = "mac#mp_sleep_usec"
extern fun gettimeofday(tv: &mp_timeval, tz: ptr): int = "mac#"

implement get_time_seconds(pf | ) = let
    var tv: mp_timeval
    val () = tv.tv_sec := 0L
    val () = tv.tv_usec := 0L
    (* seen: POSIX/glibc gettimeofday yalniz gecersiz tv isaretcisinde (EFAULT) hata verir; tv bu cercevedeki
       yigin degiskenidir, tz NULL. Hata olsa bile tv 0'a kurulu kalir (zaman 0 s okunur, tanimsiz deger yok) *)
    val _ = gettimeofday(tv, the_null_ptr)
    val sec = g0int2float_lint_double(tv.tv_sec)
    val usec = g0int2float_lint_double(tv.tv_usec)
in
    g0float_add_double(sec, g0float_div_double(usec, 1000000.0))
end

implement log_error(pf | msg) = fprintln!(stderr_ref, msg)

implement sleep_usec(pf | usec) = let
    (* seen: mp_sleep_usec (nanosleep, tv_nsec < 1e9 kurulu: EINVAL yok) yalniz sinyalle erken uyanmada (EINTR)
       -1 doner; uyku kare temposu icindir, kisa uyku dogrulugu etkilemez *)
    val _ = c_sleep_usec(usec)
in
    ()
end

// --- Bellek sinirinin tek yeri (kural R10): ham tahsis/serbest birakma yalniz bu dosyada cagrilir. ---
// G25: heap_new/heap_free ATS_MALLOC/ATS_MFREE ile AYNI ayiricidir (src/sys/memalloc.c, ATS_MEMALLOC_USER);
// sayaclar (sys/mem_io.sats) her ikisini de gorur. Ayirici NULL dondurmez: hata yapilandirilmis satir + exit(70).
// GUVENILEN C SOZLESMESI (agz): sayan ayirici NULL dondurmez; tahsis hatasinda `"event":"alloc_failed"` + exit(70)
// (src/sys/memalloc.c mp_mem_alloc_site; tests/alloc/alloc_fail.dats bunu calisma zamaninda sinar). Denetim ATS'te
// yapilmaz: anth_die_* libc.dats'i airlock.dats'a baglardi (tests/alloc ortak birimleri yalniz libc + effect_root).
extern fun c_mem_calloc(n: size_t, sz: size_t): [l:agz] ptr(l) = "mac#atsruntime_calloc_user"
extern fun c_mem_free(p: ptr): void = "mac#atsruntime_mfree_user"

// heap_new sifirlanmis bellek dondurur (calloc). NULL olmamasi tiptedir (`agz`), dayanagi c_mem_calloc sozlesmesi.
extern fun heap_new(sz: size_t): [l:agz] ptr(l) = "ext#heap_new"

implement heap_new(sz) = c_mem_calloc(g0int2uint_int_size(1), sz)

extern fun heap_free(p: ptr): void = "ext#heap_free"

implement heap_free(p) = c_mem_free(p)

// --- Ayirici sayaclari (sys/mem_io.sats) ---
extern fun c_mem_live_blocks(): [n:nat] int(n) = "mac#mp_mem_live_blocks"
extern fun c_mem_live_bytes(): [n:nat] lint(n) = "mac#mp_mem_live_bytes"
extern fun c_mem_first(): ptr = "mac#mp_mem_first"
extern fun c_mem_next(h: ptr): ptr = "mac#mp_mem_next"
extern fun c_mem_block_size(h: ptr): lint = "mac#mp_mem_block_size"
extern fun c_mem_block_site(h: ptr): lint = "mac#mp_mem_block_site"

implement mem_live_blocks() = c_mem_live_blocks()

implement mem_live_bytes() = c_mem_live_bytes()

// Canli blok dokumu: olcu k = kalan canli blok sayisi (liste uzunlugu sayaca esittir).
fun mem_dump_blocks{k:nat} .<k>. (pfl: !LOG_IO | h: ptr, k: int(k)): void =
    if k > 0 then (
        if h > the_null_ptr then let
            val () = fprint!(stderr_ref, "{\"level\":\"info\",\"event\":\"mem_live_block\",\"bytes\":")
            val () = fprint!(stderr_ref, c_mem_block_size(h), ",\"site_offset\":", c_mem_block_site(h), "}")
            val () = fprint_newline(stderr_ref)
        in
            mem_dump_blocks(pfl | c_mem_next(h), k - 1)
        end else
            ()
    ) else
        ()

fn mem_summary_line(pfl: !LOG_IO | ): void = let
    val () = fprint!(stderr_ref, "{\"level\":\"info\",\"event\":\"mem_live\",\"blocks\":", c_mem_live_blocks())
    val () = fprint!(stderr_ref, ",\"bytes\":", c_mem_live_bytes(), "}")
in
    fprint_newline(stderr_ref)
end

implement mem_live_report(pfl, pff | ) = let
    val mode = getenv_or_empty(pff | "MINEPAINT_MEMCHECK")
in
    if mode = "1" then
        mem_summary_line(pfl | )
    else if mode = "2" then let
        val () = mem_dump_blocks(pfl | c_mem_first(), c_mem_live_blocks())
    in
        mem_summary_line(pfl | )
    end else
        ()
end

extern fun bytes_zero(p: ptr, n: int): void = "ext#bytes_zero"

implement bytes_zero(p, n) = let
    (* seen: memset ilk argumani (p) aynen dondurur; bilgi tasimaz *)
    val _ = memset(p, 0, g0int2uint_int_size(n))
in
    ()
end

// --- Dosya sahipligi (sanctioned assume: File) ---
// GUVENILEN DEGISMEZ (File): deger, fopen(3)'un dondurdugu ve henuz fclose edilmemis bir `FILE *`'dir.
//   * NULL degildir: TIPTE (`[l:agz] ptr l`); tek kurucu file_open bunu ptr_isnot_null ile kanitlar.
//   * fopen'dan geldigi ve tam bir kez fclose edildigi: tipte DEGIL, bu dosyanin yazari korur. Dogrusallik
//     (absvtype File) disarida kopyalamayi/unutmayi engeller; burada kurucu yalniz file_open, tuketici yalniz
//     file_close / file_close_ok'tur.
assume File = [l:agz] ptr(l)

extern fun c_fopen{n:int}(path: !Text(n), mode: string): [l:addr] ptr(l) = "mac#fopen"
extern fun c_fclose(f: ptr): int = "mac#fclose"

implement file_open{n}(pf | path, mode) = let
    val p = c_fopen(path, mode)
in
    if ptr_isnot_null(p) then Some_vt(p) else None_vt()
end

implement file_close(pf | f) = let
    (* seen: file_close yuzu void doner ve yalniz okuma akislari icindir (window/effects.dats read_open, testler):
       okuma akisinda bosaltilacak tampon yoktur, fclose hatasi veri kaybettiremez ve tutamac her durumda
       serbesttir. Yazan her taraf file_close_ok kullanir (window/effects.dats write_tmp; sonuc SaveWriteFailed'a
       cevrilir). Sinir: bu ayrim tipte degil, cagri yerlerindedir *)
    val _ = c_fclose(f)
in
    ()
end

implement file_close_ok(pf | f) = c_fclose(f) = 0

extern fun c_ferror(f: ptr): int = "mac#ferror"

implement file_read_stop(pf | f) = if c_ferror(f) = 0 then ReadStopEof() else ReadStopError()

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
//                _Static_assert ile dogrulanir.
//   Text(n)    : B1 + B2 (text_new / text_free) + (T1) indeks n-1'deki bayt 0'dir. T1'i kuranlar yalniz:
//                text_new (calloc sifirli bellek, n >= 1) ve text_seal (c_text_store0: s[n-1] = 0). Bu dosyada
//                Text ve TextRaw ayni temsildir; disarida (text_io.dats dahil) soyutturlar ve T1'i bozan her C
//                yazicisi `!Text(n) >> TextRaw(n)` tiplidir (R19).
//   TextRaw(n) : B1 + B2; T1 garantisi YOK (C yazicisi n bayta kadar yazdi, sonlandirmamis olabilir).
// C yazicilarinin n bayti asmamasi (kapasite tipte n'e esit verilir) C kutuphanesine guvendir (G18 imzalari).
assume Buf(k,n) = [l:agz] ptr(l)
assume Text(n) = [l:agz] ptr(l)
assume TextRaw(n) = [l:agz] ptr(l)

implement buf_new{k}{n}(n) = heap_new(g0int2uint_int_size(n))

implement buf_free{k}{n}(b) = heap_free(b)

implement text_new{n}(n) = heap_new(g0int2uint_int_size(n))

implement text_free{n}(b) = heap_free(b)

// Muhur: son bayta 0 yazar (tek depolama; i = n-1 statik olarak < n).
extern fun c_text_store0{n,i:int | 0 <= i; i < n}(
    b: !TextRaw(n),
    i: int(i)
): void = "mac#mp_text_store0"

implement text_seal{n}(b, n) = c_text_store0{n,n - 1}(b, n - 1)

// text_len: sinirli ozyineleme (olcu n - 1 - i); son bayt sifir oldugundan (Text degismezi) tarama n-1'de durur.
fun text_scan{n:pos}{i:nat | i < n} .<n-i>. (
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

implement text_len{n}(b, n) = text_scan(b, n, 0)
