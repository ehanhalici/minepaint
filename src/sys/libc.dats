#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/io_box.sats"
staload "sys/fs_io.sats"
staload "sys/buf.sats"
staload "sys/clock_io.sats"
staload "sys/log_io.sats"
staload "sys/nzfloat.sats"
staload "sys/ret.sats"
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

extern fun c_gettimeofday(tv: &mp_timeval, tz: ptr null):<!exn,!ref,!wrt> int = "mac#gettimeofday"
extern fun c_nanosleep(req: &mp_timespec, rem: ptr null):<!exn,!ref,!wrt> int = "mac#nanosleep"
extern fun c_getenv(name: string):<!exn,!ref,!wrt> Stropt0 = "mac#getenv"

// POSIX gettimeofday basarida 0, hatada -1 doner (Linux: yalniz gecersiz isaretci, burada tv bir yigin degiskenidir ve
// tz NULL; yani pratikte hic). Hata deger olarak doner: @(false, 0.0); cagiran (window/events.dats) tek satir loglar.
implement get_time_seconds(pf | ) = let
    var tv: mp_timeval
    val () = tv.tv_sec := 0L
    val () = tv.tv_usec := 0L
    val r = c_gettimeofday(tv, the_null_ptr)
in
    if ret_zero(r) then
        @(true, timeval_seconds(tv.tv_sec, tv.tv_usec))
    else
        @(false, 0.0)
end

implement getenv_or_empty(pf | name) = let
    val v = c_getenv(name)
in
    // getenv NULL ise (degisken tanimsiz) bos dize: belgelenmis sozlesme (fs_io.sats), hata degil
    if stropt_is_some(v) then stropt_unsome(v) else ""
end

// fprintln!(stderr_ref, msg)'in actigi iki prelude C islevi (atspre_fprint_string + atspre_fprint_newline: fprintf "%s",
// fprintf "\n" + fflush) etkisi acik yazilmis baglamalarla cagrilir: prelude bildirimi etkisizdir (tum etkiler, ntm
// dahil) ve G/C kumesine (sys/EFFECTS.md) sigmaz. Uretilen C cagri dizisi ayni.
extern fun c_fprint_string(
    out: FILEref,
    s: string
):<!exn,!ref,!wrt> void = "mac#atspre_fprint_string"
extern fun c_fprint_newline(out: FILEref):<!exn,!ref,!wrt> void = "mac#atspre_fprint_newline"

implement log_error(pf | msg) = let
    val () = c_fprint_string(stderr_ref, msg)
in
    c_fprint_newline(stderr_ref)
end

// nanosleep: tv_nsec = (usec mod 1e6) * 1000 < 1e9 her zaman kurulur (isaretsiz bolme/kalan; tasma yok: tv_sec <= 4294,
// tv_nsec < 1e9 uint'e sigar), yani EINVAL yoktur; tek hata yolu sinyalle erken uyanmadir (EINTR, -1).
implement sleep_usec(pf | usec) = let
    var ts: mp_timespec
    val () = ts.tv_sec := usec_to_sec(usec)
    val () = ts.tv_nsec := usec_to_nsec(usec)
in
    if ret_zero(c_nanosleep(ts, the_null_ptr)) then
        SleepFull()
    else
        SleepInterrupted()
end

// --- Bellek sinirinin tek yeri (kural R10): ham tahsis/serbest birakma yalniz bu dosyada cagrilir. ---
// Ayirici ATS calisma zamaninin libc ayiricisidir (cmake/c_sysflags.txt -DATS_MEMALLOC_LIBC ->
// $PATSHOME/ccomp/runtime/pats_ccomp_memalloc_libc.h): ATS_MALLOC/ATS_CALLOC/ATS_REALLOC bu baslikta tanimli
// atsruntime_*_libc_exn islevleridir ve heap_new/heap_free AYNI ayiriciya baglanir. Elle yazilmis ayirici YOKTUR.
// GUVENILEN ARAC ZINCIRI SOZLESMESI (agz): *_libc_exn islevleri NULL dondurmez; malloc/calloc/realloc NULL
// dondururse stderr'e `exit(ATS): atsruntime_<op>_libc_exn: [<op>] failed.` yazar ve exit(1) cagirir (bizim kodumuz
// degil, arac zinciri: pats_ccomp_memalloc_libc.h). Sizinti denetimi LeakSanitizer'dir (tests/lsan.supp, tests/alloc).
extern fun c_mem_calloc(
    n: size_t,
    sz: size_t
):<!wrt> [l:agz] ptr(l) = "mac#atsruntime_calloc_libc_exn"
extern fun c_mem_free(p: ptr):<!wrt> void = "mac#atsruntime_mfree_libc"

// heap_new sifirlanmis bellek dondurur (calloc). NULL olmamasi tiptedir (`agz`), dayanagi c_mem_calloc sozlesmesi.
extern fun heap_new(sz: size_t):<!wrt> [l:agz] ptr(l) = "ext#heap_new"

implement heap_new(sz) = c_mem_calloc(g0int2uint_int_size(1), sz)

extern fun heap_free(p: ptr):<!wrt> void = "ext#heap_free"

implement heap_free(p) = c_mem_free(p)

// --- Dosya sahipligi (sys/fs_io.sats FileP(l); assume YOK) ---
// FileP(l) soyut, adres indeksli C tutamacidir: kurucu fopen(3) baglamasi `[l:agez]` verir (fs_io.sats file_open),
// file_is_open prelude C testidir (bool(l > null)). Burada yalniz tuketiciler gerceklenir: acik akisi fclose(3)
// (`{l:agz}`), acilmamis (NULL) tutamaci prelude'un yan etkisiz `p == 0` testi tuketir (sonuc tipte dogru, dallanarak
// tuketilir; NULL bir kaynak degildir, C cagrisi bellek birakmaz).
extern fun c_fclose{l:agz}(f: FileP(l)):<!exn,!ref,!wrt> int = "mac#fclose"
extern fun c_file_drop_null{l:addr | l <= null}(
    f: FileP(l)
):<> bool(l <= null) = "mac#atspre_ptr_is_null"
extern fun c_ferror{l:agz}(f: !FileP(l)):<!exn,!ref,!wrt> int = "mac#ferror"

implement file_unopened(f) = if c_file_drop_null(f) then () else ()

implement file_close_ok(pf | f) = ret_zero(c_fclose(f))

implement file_read_stop(pf | f) =
    if ret_zero(c_ferror(f)) then
        ReadStopEof()
    else
        ReadStopError()

extern fun c_unlink{n:int}(path: !Text(n)):<!exn,!ref,!wrt> int = "mac#unlink"

implement file_remove{n}(pf | path) = ret_zero(c_unlink(path))

// --- Metin tamponlari (sys/buf.sats): saydam gorunumlu tipler, assume YOK ---
// Blok prelude ayiricisindan (array_ptr_alloc -> ATS_MALLOC -> libc ayiricisi) alinir; mfree_gc_v(l) onu tasir.
// text_fill: [0, n) baytlarini 0 yapar; sifirlanmis onek (pfa, n - r bayt) buyur, kalan (pfb, r bayt) kuculur.
// Geri sayar: siradaki indeks n - r (prelude g1uint_sub: r <= n tipte), kalan pred(r) (r > 0 tipte); ikisi de prelude
// imzasinda kanitli, sinirsiz succ yok (T003u). Kuyruk ozyinelemeli (olcu r): uretilen C'de goto dongusudur (T001).
fun text_fill{l:addr}{r,n:nat | r <= n} .<r>. (
    pfa: array_v(char, l, n - r), pfb: array_v(char?, l + (n - r) * sizeof(char), r) | p: ptr(l),
    r: size_t(r),
    n: size_t(n)
):<!wrt>(array_v(char, l, n) | void) =
    if r > i2sz(0) then let
        prval (pf1, pf2) = array_v_uncons(pfb)
        val () = ptr_set<char>(pf1 | ptr_add<char>(p, g1uint_sub_size(n, r)), '\000')
        prval pfa2 = array_v_extend(pfa, pf1)
    in
        text_fill(pfa2, pf2 | p, g1uint_pred_size(r), n)
    end else let
        prval () = array_v_unnil(pfb)
    in
        (pfa | ())
    end

implement text_new{n}(n) = let
    val sz = g1int2uint_int_size(n)
    val (pfz, pfgc | p) = array_ptr_alloc<char>(sz)
    val (pfa | ()) = text_fill(array_v_nil(), pfz | p, sz, sz)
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
):<> [m:nat | m < n] int(m) =
    if i + 1 < n then (
        if text_at{n,i}(b, i) = '\000' then
            i
        else
            text_scan(b, n, i + 1)
    ) else
        i

// n <= INT_MAX tipte (buf.sats on kosulu): tarama dogrudan baslar, dal yoktur.
implement text_len{n}(b, n) = text_scan(b, n, 0)
