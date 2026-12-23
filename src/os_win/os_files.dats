// src/os_win/os_files.dats
// Ayar dosyalari (yuz: sys/fs_io.sats), Windows: %APPDATA%\MinePaint altinda. Yol bastan sona genis karakterdir: kullanici
// adi ANSI kod sayfasina sigmasa da (Turkce, Cince ...) dosya acilir.
// Yol cagiranin Text(n) tamponunda DEGIL, yigindaki tipli wch dizisinde kurulur (bayt dizisini wchar_t saymak tip kacisi
// olurdu); cagiranin kapasitesi yine sinirdir (birim olarak, sonlandirici dahil). Dizi MAX_PATH (260) birimdir: daha uzun
// yol Windows'a hic verilmez, OpenNoPath / false olur.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"
staload "sys/fs_io.sats"
staload "sys/ret.sats"
staload "os_win/win.sats"
staload "os_win/os_win_pure.sats"

#define PATH_N 260
#define NAME_N 8
#define MODE_N 3
vtypedef PathRes(l:addr, n:int) = [b:int] (path_v(l, n, b) | PathFate(b))

// --- Yol ---
// Metni bos genis tampona cevirir (ortam degiskeninin adi, dosya kipi). PathMissing: sigmadi (sabit metinlerde olmaz).
fn widen_into{l:addr}{n:pos}(
    fsio: !FS_IO, dst: array_v(wch?, l, n) | p: ptr(l), n: int(n), s: string
):<!exn,!ref,!wrt> PathRes(l, n) = let
    val (pf | r) = c_widen(fsio, dst | CODE_UTF8, 0u, s, TO_NUL, p, n)
in
    if units_written(r) then let
        prval WIDEN_OK(w) = pf
    in
        (PATH_BUILT(w) | PathReady())
    end else let
        prval WIDEN_FAILED(a) = pf
    in
        (PATH_NONE(a) | PathMissing())
    end
end

// m birimlik metnin sonuna ek; c: sonlandirici dahil birim siniri.
fn widen_append{l:addr}{n:int}{c,m:nat | m < c; c <= n; c <= 32767}(
    fsio: !FS_IO, w: wide_v(l, m, n) | p: ptr(l), c: int(c), m: int(m), s: string
):<!exn,!ref,!wrt> PathRes(l, n) = let
    prval (head, rest) = wide_tail(w)
    val q = ptr_add<wch>(p, m)
    val (pf | r) = c_widen(fsio, rest | CODE_UTF8, 0u, s, TO_NUL, q, room_after(c, m))
in
    if units_written(r) then let
        prval WIDEN_OK(t) = pf
    in
        (PATH_BUILT(wide_join(head, t)) | PathReady())
    end else let
        prval WIDEN_FAILED(a) = pf
    in
        (PATH_NONE(wide_untail(head, a)) | PathMissing())
    end
end

fn appdata_into{l,q:addr}{n:int}{c:pos | c <= n; c <= 32767}{m,w:int}(
    fsio: !FS_IO, name: !wide_v(q, m, w), dst: array_v(wch?, l, n) | nm: ptr(q), p: ptr(l), c: int(c), suffix: string
):<!exn,!ref,!wrt> PathRes(l, n) = let
    val (pf | r) = c_getenv_wide(fsio, name, dst | nm, p, g1int2uint_int_uint(c))
in
    if env_found(r, c) then let
        prval ENV_FOUND(w) = pf
    in
        widen_append(fsio, w | p, c, env_units(r, c), suffix)
    end else let
        prval ENV_ABSENT(a) = pf
    in
        (PATH_NONE(a) | PathMissing())
    end
end

// %APPDATA% + suffix. PathMissing: APPDATA yok ya da bos, ya da yol sigmiyor.
fn path_into{l:addr}{n:pos}(
    fsio: !FS_IO, dst: array_v(wch?, l, PATH_N) | p: ptr(l), cap: int(n), suffix: string
):<!exn,!ref,!wrt> PathRes(l, PATH_N) = let
    var name: @[wch?][NAME_N]
    val nm = addr@(name)
    val (pn | named) = widen_into(fsio, view@(name) | nm, NAME_N, "APPDATA")
in
    case+ named of
    | PathReady() => let
            prval PATH_BUILT(w) = pn
            val res = appdata_into(fsio, w, dst | nm, p, path_room(cap, W_PATH_MAX), suffix)
            prval () = view@(name) := wide_drop(w)
        in
            res
        end
    | PathMissing() => let
            prval () = view@(name) := path_drop(pn)
        in
            (PATH_NONE(dst) | PathMissing())
        end
end

// --- Dizin, silme ---
fn path_do{l:addr}{n,b:int}(
    fsio: !FS_IO, pf: !path_v(l, n, b) | p: ptr(l), at: PathFate(b), deed: PathDeed
):<!exn,!ref,!wrt> bool =
    case+ at of
    | PathMissing() => false
    | PathReady() => let
            prval PATH_BUILT(w) = pf
            val r = (
                case+ deed of
                | MakeDir() => c_create_dir(fsio, w | p, the_null_ptr)
                | DeleteFile() => c_delete_file(fsio, w | p)
            ): int
            prval () = pf := PATH_BUILT(w)
        in
            ret_nonzero(r)
        end

fn do_at{n:pos}(fsio: !FS_IO | cap: int(n), suffix: string, deed: PathDeed):<!exn,!ref,!wrt> bool = let
    var path: @[wch?][PATH_N]
    val p = addr@(path)
    val (pf | at) = path_into(fsio, view@(path) | p, cap, suffix)
    val ok = path_do(fsio, pf | p, at, deed)
    prval () = view@(path) := path_drop(pf)
in
    ok
end

// Dizin zaten varsa CreateDirectoryW basarisiz olur (false; ret degil). %APPDATA%'nin kendisi olusturulmaz.
implement config_dirs(fsio | buf, cap) = do_at(fsio | cap, "\\MinePaint", MakeDir())

implement config_remove(fsio | buf, cap, which) = do_at(fsio | cap, config_suffix_win(which), DeleteFile())

// --- Acma ---
// Acilan tutamac cagirana gecer; NULL bir kaynak degildir.
fn file_got{l:agez}{k,m:int}(
    g: FileP(l, k, m), f: &File(k, m)? >> opt(File(k, m), r == 0)
):<!wrt> #[r:int] OpenFate(r) =
    if file_is_open(g) then let
        val () = f := g
        prval () = opt_some{File(k, m)}(f)
    in
        OpenOk()
    end else let
        val () = if c_file_drop_null(g) then () else ()
        prval () = opt_none{File(k, m)}(f)
    in
        OpenFailed()
    end

fn file_open_at{l:addr}{i,n:int}{k,m:int}(
    fsio: !FS_IO, path: !wide_v(l, i, n) | p: ptr(l),
    mode: FileMode(m),
    f: &File(k, m)? >> opt(File(k, m), r == 0)
):<!exn,!ref,!wrt> #[r:int] OpenFate(r) = let
    var md: @[wch?][MODE_N]
    val q = addr@(md)
    val (pm | ready) = widen_into(fsio, view@(md) | q, MODE_N, mode_text_win(mode))
in
    case+ ready of
    | PathReady() => let
            prval PATH_BUILT(w) = pm
            val g = c_wfopen{..}{..}{k,m}(fsio, path, w | p, q)
            prval () = view@(md) := wide_drop(w)
        in
            file_got(g, f)
        end
    | PathMissing() => let
            prval () = view@(md) := path_drop(pm)
            prval () = opt_none{File(k, m)}(f)
        in
            OpenFailed()
        end
end

implement config_open{n}{k,m}(fsio | buf, cap, which, mode, f) = let
    var path: @[wch?][PATH_N]
    val p = addr@(path)
    val (pf | at) = path_into(fsio, view@(path) | p, cap, config_suffix_win(which))
in
    case+ at of
    | PathReady() => let
            prval PATH_BUILT(w) = pf
            val fate = file_open_at(fsio, w | p, mode, f)
            prval () = view@(path) := wide_drop(w)
        in
            fate
        end
    | PathMissing() => let
            prval () = view@(path) := path_drop(pf)
            prval () = opt_none{File(k, m)}(f)
        in
            OpenNoPath()
        end
end

// --- Okuma, yazma, kapanis ---
implement file_close_ok(fsio | f) = let
    val (_ | r) = c_fclose(fsio | f)
in
    crt_ok(r)
end

implement file_put(fsio | f, s) = ret_nonneg(c_fputs(fsio | s, f))

implement fgets{n}(fsio | b, cnt, f) = let
    val () = text_unseal(b)
    val r = c_fgets_raw(fsio | b, cnt, f)
    val () = text_seal(b, cnt)
in
    ptr_isnot_null(r)
end

// Hata gostergesi yoksa fgets'in false donmesinin tek nedeni dosya sonudur (feof ayrica sorulmaz).
implement file_read_stop(fsio | f) =
    if ret_zero(c_ferror(fsio | f)) then
        ReadStopEof()
    else
        ReadStopError()

// --- Kalici yazim ---
// Sonuc 0 ise dosyanin butun icerigi diske inmistir (kanit), degilse basarisiz cagrinin donusudur.
fn sync_to_disk{l:agz}{k:int}(
    fsio: !FS_IO | f: !FileP(l, k, fm_create)
):<!exn,!ref,!wrt> [r:int] (option_p(FILE_SYNCED(l, k), r == 0) | int(r)) = let
    val (pf | r) = c_fflush(fsio | f)
in
    if crt_ok(r) then let
        prval Some_p(flushed) = pf
        val (of_file | d) = c_fileno(fsio | f)
    in
        c_commit(fsio, flushed, of_file | d)
    end else
        (None_p() | r)
end

implement file_commit(fsio | f) = let
    val (ps | s) = sync_to_disk(fsio | f)
    val (pc | c) = c_fclose(fsio | f)
in
    if not(crt_ok(s)) then
        (None_v() | CommitSyncFailed())
    else if not(crt_ok(c)) then
        (None_v() | CommitCloseFailed())
    else let
        prval Some_p(synced) = ps
        prval Some_p(closed) = pc
    in
        (Some_v(COMMIT_OF(synced, closed)) | CommitOk())
    end
end

fn path_move{l,q:addr}{n,w,a,b:int}(
    fsio: !FS_IO, old: !path_v(l, n, a), new: !path_v(q, w, b) | po: ptr(l), pn: ptr(q), at: PathFate(a), to: PathFate(b)
):<!exn,!ref,!wrt> bool =
    case+ (at, to) of
    | (PathReady(), PathReady()) => let
            prval PATH_BUILT(x) = old
            prval PATH_BUILT(y) = new
            val r = c_move_file(fsio, x, y | po, pn, MOVE_REPLACE)
            prval () = old := PATH_BUILT(x)
            prval () = new := PATH_BUILT(y)
        in
            ret_nonzero(r)
        end
    | (PathMissing(), PathReady()) => false
    | (PathReady(), PathMissing()) => false
    | (PathMissing(), PathMissing()) => false

implement config_replace(fsio, done | tmp, ncap, dst, mcap) = let
    prval COMMIT_OF(_, _) = done
    var a: @[wch?][PATH_N]
    var b: @[wch?][PATH_N]
    val p = addr@(a)
    val q = addr@(b)
    val (pa | at) = path_into(fsio, view@(a) | p, ncap, config_suffix_win(ConfigSessionTmp()))
    val (pb | to) = path_into(fsio, view@(b) | q, mcap, config_suffix_win(ConfigSession()))
    val moved = path_move(fsio, pa, pb | p, q, at, to)
    prval () = view@(a) := path_drop(pa)
    prval () = view@(b) := path_drop(pb)
in
    moved
end
