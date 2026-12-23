// src/sys/stdio.dats
// Yuzler: sys/stdio.sats ve sys/fs_io.sats'in ISO C ile yazilan kismi. Isletim sistemine ozgu cagri yoktur.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"
staload "sys/fs_io.sats"
staload "sys/ret.sats"
staload "sys/stdio.sats"

implement io_ok(r) = r = 0

implement file_got{l}{k,m}(g, f) =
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

// --- Okuma, yazma, kapanis ---
implement file_close_ok(fsio | f) = let
    val (_ | r) = c_fclose(fsio | f)
in
    io_ok(r)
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
    if io_ok(r) then let
        prval Some_p(flushed) = pf
    in
        file_to_disk(fsio, flushed | f)
    end else
        (None_p() | r)
end

implement file_commit(fsio | f) = let
    val (ps | s) = sync_to_disk(fsio | f)
    val (pc | c) = c_fclose(fsio | f)
in
    if not(io_ok(s)) then
        (None_v() | CommitSyncFailed())
    else if not(io_ok(c)) then
        (None_v() | CommitCloseFailed())
    else let
        prval Some_p(synced) = ps
        prval Some_p(closed) = pc
    in
        (Some_v(COMMIT_OF(synced, closed)) | CommitOk())
    end
end
