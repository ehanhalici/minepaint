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

// --- Dosya sahipligi (sys/fs_io.sats FileP(l); assume YOK) ---
// FileP(l) soyut, adres indeksli C tutamacidir: kurucu fopen(3) baglamasi `[l:agez]` verir (fs_io.sats file_open),
// file_is_open prelude C testidir (bool(l > null)). Burada yalniz tuketiciler gerceklenir: acik akisi fclose(3)
// (`{l:agz}`), acilmamis (NULL) tutamaci prelude'un yan etkisiz `p == 0` testi tuketir (sonuc tipte dogru, dallanarak
// tuketilir; NULL bir kaynak degildir, C cagrisi bellek birakmaz).
extern fun c_fclose{l:agz}(f: FileP(l)): int = "mac#fclose"
extern fun c_file_drop_null{l:addr | l <= null}(
    f: FileP(l)
): bool(l <= null) = "mac#atspre_ptr_is_null"
extern fun c_ferror{l:agz}(f: !FileP(l)): int = "mac#ferror"

implement file_unopened(f) = if c_file_drop_null(f) then () else ()

implement file_close_ok(pf | f) = c_fclose(f) = 0

implement file_read_stop(pf | f) =
    if c_ferror(f) = 0 then
        ReadStopEof()
    else
        ReadStopError()

extern fun c_unlink{n:int}(path: !Text(n)): int = "mac#unlink"

implement file_remove{n}(pf | path) = c_unlink(path) = 0

// --- Metin tamponlari (sys/buf.sats): saydam gorunumlu tipler, assume YOK ---
// Blok prelude ayiricisindan (array_ptr_alloc -> ATS_MALLOC -> sayan ayirici) alinir; mfree_gc_v(l) onu tasir.
// text_fill: [0, n) baytlarini 0 yapar; sifirlanmis onek (pfa) buyur, kalan (pfb) kuculur. Kuyruk ozyinelemeli
// (olcu n - i): uretilen C'de goto dongusudur (T001).
fun text_fill{l:addr}{i,n:nat | i <= n} .<n-i>. (
    pfa: array_v(char, l, i), pfb: array_v(char?, l + i * sizeof(char), n - i) | p: ptr(l),
    i: size_t(i),
    n: size_t(n)
): (array_v(char, l, n) | void) =
    if i < n then let
        prval (pf1, pf2) = array_v_uncons(pfb)
        val () = ptr_set<char>(pf1 | ptr_add<char>(p, i), '\000')
        prval pfa2 = array_v_extend(pfa, pf1)
    in
        text_fill(pfa2, pf2 | p, succ(i), n)
    end else let
        prval () = array_v_unnil(pfb)
    in
        (pfa | ())
    end

implement text_new{n}(n) = let
    val sz = g1int2uint_int_size(n)
    val (pfz, pfgc | p) = array_ptr_alloc<char>(sz)
    val (pfa | ()) = text_fill(array_v_nil(), pfz | p, i2sz(0), sz)
    prval (pfh, pft) = array_v_unextend(pfa)
    val () = ptr_set<char(0)>(pft | ptr_add<char>(p, pred(sz)), '\000')
in
    (TEXT_CAP(), (pfh, pft), pfgc | p)
end

implement text_free{n}(b) = let
    val (pfc, (pfh, pft), pfgc | p) = b
in
    array_ptr_free(array_v_extend(pfh, pft), pfgc | p)
end

// Gorunum donusumu: son bayt da artik herhangi bir char'dir (char(0) <= char).
implement text_unseal{n}(b) = let
    val (pfc, (pfh, pft), pfgc | p) = b
    prval () = b := (pfc, array_v_extend(pfh, pft), pfgc | p)
in
end

// Muhur: son bayta (indeks n-1) 0 yazar (ATS ptr_set); ardindan tip son baytin 0 oldugunu BILIR.
implement text_seal{n}(b, n) = let
    val (pfc, pfa, pfgc | p) = b
    prval (pfh, pft) = array_v_unextend(pfa)
    val () = ptr_set<char(0)>(pft | ptr_add<char>(p, pred(g1int2uint_int_size(n))), '\000')
    prval () = b := (pfc, (pfh, pft), pfgc | p)
in
end

implement text_raw_addr(b) = let
    val (pfc, pfa, pfgc | p) = b
    prval () = b := (pfc, pfa, pfgc | p)
in
    p
end

// Bayt okuma: i + 1 < n tipte, yani i ilk n-1 baytlik dizinin icindedir (ATS dizi erisimi).
implement text_at{n,i}(b, i) = let
    val (pfc, (pfh, pft), pfgc | p) = b
    val c = array_get_at_guint<char>(!p, g1int2uint_int_size(i))
    prval () = b := (pfc, (pfh, pft), pfgc | p)
in
    c
end

// text_len: sinirli ozyineleme (olcu n - 1 - i); son bayt sifir oldugundan (Text degismezi) tarama n-1'de durur.
fun text_scan{n:pos | n <= INT_MAX}{i:nat | i < n} .<n-i>. (
    b: !Text(n),
    n: int(n),
    i: int(i)
): [m:nat | m < n] int(m) =
    if i + 1 < n then (
        if text_at{n,i}(b, i) = '\000' then
            i
        else
            text_scan(b, n, i + 1)
    ) else
        i

// n <= INT_MAX tipte (buf.sats on kosulu): tarama dogrudan baslar, dal yoktur.
implement text_len{n}(b, n) = text_scan(b, n, 0)
