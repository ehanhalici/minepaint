// src/os_win/win.sats
// Windows isletim sistemi arka ucunun TEK C yuzu: saat, uyku, gunluk, dosya (kural G16). Kapali dizindir (kural M005).
// En dusuk surum Windows 10. Islevler, bulunduklari DLL ve sozlesmeleri scripts/check_win32.py WIN32_API tablosundadir.
staload "sys/buf.sats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "os_win/os_win_pure.sats"

// --- Saat ---
// Sayac C'de isaretli 64 bittir (LARGE_INTEGER); ayni yerlesimli isaretsiz ULARGE_INTEGER olarak okunur: ULONGLONG =
// size_t (B008), donusum gerekmez. Negatif deger cok buyuk gorunur ve ticks_seconds'ta reddedilir.
typedef TickCount = $extype_struct "ULARGE_INTEGER" of { QuadPart = size_t }

fun c_perf_counter(pf: !CLOCK_IO | t: &TickCount):<!exn,!ref,!wrt> int = "mac#QueryPerformanceCounter"
fun c_perf_frequency(pf: !CLOCK_IO | f: &TickCount):<!exn,!ref,!wrt> int = "mac#QueryPerformanceFrequency"

// --- Uyku ---
// Bekleme zamanlayicisi dogrusal tutamactir (assume yok): yalniz c_timer_create uretir, c_timer_close bir kez tuketir.
absvtype TimerAt(l:addr) = ptr(l)
// Kurulmus vade: c_timer_wait yalniz bununla cagrilir ve onu tuketir. Kurulmamis zamanlayiciyi beklemek ya da ayni
// kurulumu iki kez beklemek (sonsuza dek uyur) derlenmez; kurulup beklenmeyen zamanlayici da derlenmez.
absview TIMER_DUE(l:addr)
typedef DueTime = $extype_struct "LARGE_INTEGER" of { QuadPart = llint }

macdef TIMER_HIGH_RES = $extval(uint, "CREATE_WAITABLE_TIMER_HIGH_RESOLUTION")
macdef TIMER_ACCESS = $extval(uint, "(SYNCHRONIZE | TIMER_MODIFY_STATE)")
macdef WAIT_FOREVER = $extval(uint, "INFINITE")

// NULL: zamanlayici kurulamadi (or. Windows 10 1803'ten eski: bayrak bilinmiyor).
fun c_timer_create(
    pf: !CLOCK_IO | security: ptr null, name: ptr null, flags: uint, access: uint
):<!exn,!ref,!wrt> [l:agez] TimerAt(l) = "mac#CreateWaitableTimerExW"
fun timer_is_open{l:addr}(t: !TimerAt(l)):<> bool(l > null) = "mac#atspre_ptr_isnot_null"
fun c_timer_drop_null{l:addr | l <= null}(t: TimerAt(l)):<> bool(l <= null) = "mac#atspre_ptr_is_null"
// period = 0: tek sefer; geri cagirma yok; uykudaki makineyi uyandirmaz.
fun c_timer_set{l:agz}(
    pf: !CLOCK_IO | t: !TimerAt(l), due: &DueTime, period: int(0), callback: ptr null, arg: ptr null, resume: int(0)
):<!exn,!ref,!wrt> [r:int] (option_v(TIMER_DUE(l), r != 0) | int(r)) = "mac#SetWaitableTimer"
// 0 (WAIT_OBJECT_0) = vade geldi.
fun c_timer_wait{l:agz}(
    pf: !CLOCK_IO, due: TIMER_DUE(l) | t: !TimerAt(l), ms: uint
):<!exn,!ref,!wrt> [r:int] uint(r) = "mac#WaitForSingleObject"
fun c_timer_close{l:agz}(pf: !CLOCK_IO | t: TimerAt(l)):<!exn,!ref,!wrt> int = "mac#CloseHandle"
fun c_sleep_ms{m:nat | m < UINT_TOP}(pf: !CLOCK_IO | ms: uint(m)):<!exn,!ref,!wrt> void = "mac#Sleep"

// --- Gunluk ---
// STDERR_FILE(l): l'ye bayt yazilabilir. Pencere programinda tutamac yoktur (NULL) ya da gecersizdir (~1, ya da ana
// surecin kapanmis tutamaci): GetFileType bunlarin hepsine 0 (FILE_TYPE_UNKNOWN) der.
absprop STDERR_FILE(l:addr)
macdef STDERR_ID = $extval(uint, "STD_ERROR_HANDLE")
fun c_std_handle(pf: !LOG_IO | id: uint):<!exn,!ref,!wrt> [l:addr] ptr(l) = "mac#GetStdHandle"
fun c_file_type{l:addr}(
    pf: !LOG_IO | h: ptr(l)
):<!exn,!ref,!wrt> [r:int] (option_p(STDERR_FILE(l), r != 0) | uint(r)) = "mac#GetFileType"
// Yazilan bayt sayisi istenenden az olabilir (kismi yazma); asla cok degildir. Baytlar oldugu gibi yazilir (metin kipi
// yalniz CRT'nindir) ve donuste surecin elinde tampon kalmaz.
fun c_write_file{l:addr}{n,k:nat | k <= n}(
    pf: !LOG_IO, open_file: STDERR_FILE(l) | h: ptr(l), s: string(n), k: uint(k),
    written: &uint? >> uint(w), overlapped: ptr null
):<!exn,!ref,!wrt> #[w:nat | w <= k] [r:int] int(r) = "mac#WriteFile"
fun c_debug_string(pf: !LOG_IO | s: string):<!exn,!ref,!wrt> void = "mac#OutputDebugStringA"

// --- Dosyalar ---
macdef W_PATH_MAX = $extval(int(260), "MAX_PATH")
macdef CODE_UTF8 = $extval(uint, "CP_UTF8")
macdef TO_NUL = $extval(int(~1), "(-1)")
macdef MOVE_REPLACE = $extval(uint, "(MOVEFILE_REPLACE_EXISTING | MOVEFILE_WRITE_THROUGH)")

// NUL'la biten UTF-8 metni (cb = ~1: TO_NUL) genis karaktere cevirir; en cok c birim yazar. c > 0 tiptedir: c = 0 yalniz boy
// sorar ve hicbir sey yazmaz.
fun c_widen{l:addr}{n,c:pos | c <= n}(
    pf: !FS_IO, dst: array_v(wch?, l, n) | code: uint, flags: uint(0), s: string, cb: int(~1), p: ptr(l), c: int(c)
):<!exn,!ref,!wrt> [r:nat | r <= c] (widen_out(l, n, r) | int(r)) = "mac#MultiByteToWideChar"
fun c_getenv_wide{q,l:addr}{m,w,n:int}{c:pos | c <= n}(
    pf: !FS_IO, name: !wide_v(q, m, w), dst: array_v(wch?, l, n) | nm: ptr(q), p: ptr(l), c: uint(c)
):<!exn,!ref,!wrt> [r:nat] (getenv_out(l, n, c, r) | uint(r)) = "mac#GetEnvironmentVariableW"

// GUVENILEN: path, k dosyasinin yoludur ve mode, m kipinin metnidir (os_files.dats config_open ikisini de k ve m'den kurar).
fun c_wfopen{l,q:addr}{i,n,j,w:int}{k,m:int}(
    pf: !FS_IO, path: !wide_v(l, i, n), mode: !wide_v(q, j, w) | p: ptr(l), md: ptr(q)
):<!exn,!ref,!wrt> [f:agez] FileP(f, k, m) = "mac#_wfopen"
fun file_is_open{l:addr}{k,m:int}(f: !FileP(l, k, m)):<> bool(l > null) = "mac#atspre_ptr_isnot_null"
// Acilmamis (NULL) tutamaci prelude'un yan etkisiz `p == 0` testi tuketir: NULL bir kaynak degildir.
fun c_file_drop_null{l:addr | l <= null}{k,m:int}(f: FileP(l, k, m)):<> bool(l <= null) = "mac#atspre_ptr_is_null"

// Kalicilik zinciri: _commit (FlushFileBuffers) yalniz bosaltilmis tampondan (FLUSHED) ve ayni dosyanin taniticisiyla
// (FD_OF) sonra cagrilir; 0 donusu FILE_SYNCED'dir. fclose tutamaci her durumda tuketir.
absprop FLUSHED(l:addr, k:int)
absprop FD_OF(l:addr, d:int)
fun c_fflush{l:agz}{k:int}(
    pf: !FS_IO | f: !FileP(l, k, fm_create)
):<!exn,!ref,!wrt> [r:int] (option_p(FLUSHED(l, k), r == 0) | int(r)) = "mac#fflush"
fun c_fileno{l:agz}{k,m:int}(pf: !FS_IO | f: !FileP(l, k, m)):<!exn,!ref,!wrt> [d:int] (FD_OF(l, d) | int(d)) = "mac#_fileno"
fun c_commit{l:addr}{k,d:int}(
    pf: !FS_IO, flushed: FLUSHED(l, k), of_file: FD_OF(l, d) | d: int(d)
):<!exn,!ref,!wrt> [r:int] (option_p(FILE_SYNCED(l, k), r == 0) | int(r)) = "mac#_commit"
fun c_fclose{l:agz}{k,m:int}(
    pf: !FS_IO | f: FileP(l, k, m)
):<!exn,!ref,!wrt> [r:int] (option_p(FILE_CLOSED(l, k), r == 0) | int(r)) = "mac#fclose"

fun c_ferror{l:agz}{k,m:int}(pf: !FS_IO | f: !FileP(l, k, m)):<!exn,!ref,!wrt> int = "mac#ferror"
fun c_fputs{n:int}{l:agz}{k:int}(
    pf: !FS_IO | s: !Text(n),
    f: !FileP(l, k, fm_create)
):<!exn,!ref,!wrt> int = "mac#fputs"
// Yalniz muhursuz TextRaw(n) odunc alir (en cok n-1 bayt + NUL yazar). Donus C'nin `char *`'idir (NULL = dosya sonu ya
// da hata, aksi tampon).
fun c_fgets_raw{b:addr}{n:pos}{l:agz}{k:int}(
    pf: !FS_IO | buf: !TextRawAt(b, n),
    cnt: int(n),
    f: !FileP(l, k, fm_read)
):<!exn,!ref,!wrt> ptr = "mac#fgets"
fun c_create_dir{l:addr}{m,n:int}(
    pf: !FS_IO, path: !wide_v(l, m, n) | p: ptr(l), security: ptr null
):<!exn,!ref,!wrt> int = "mac#CreateDirectoryW"
fun c_delete_file{l:addr}{m,n:int}(pf: !FS_IO, path: !wide_v(l, m, n) | p: ptr(l)):<!exn,!ref,!wrt> int = "mac#DeleteFileW"
fun c_move_file{l,q:addr}{m,n,j,w:int}(
    pf: !FS_IO, old: !wide_v(l, m, n), new: !wide_v(q, j, w) | po: ptr(l), pn: ptr(q), flags: uint
):<!exn,!ref,!wrt> int = "mac#MoveFileExW"
