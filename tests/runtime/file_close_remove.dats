// G26/G27: POSIX arka ucunda file_close_ok ve unlink sonuclari gercek: basari true; /dev/full'a bosaltilamayan tampon
// file_close_ok = false (ENOSPC); olmayan dosyayi silmek ve okumak icin acmak basarisizdir (false / None_vt).
// modul: sys
// beklenen-rc: 0
// beklenen: ^file_close_remove ok$
// gecici-dizin: evet
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"
staload "sys/fs_io.sats"
staload "sys/stdio.sats"
staload "os_posix/posix.sats"
staload "os_posix/os_pure.sats"
staload "sys/text_io.sats"
staload "sys/effect_root.sats"

fn check(ok: bool, what: string): bool = (if not ok then prerrln!("YANLIS: ", what); ok)

// path'e kisa bir satir yazar; donus = file_close_ok sonucu (acilamazsa false).
fn write_close{n:int}(pf: !FS_IO | path: !Text(n)): bool = let
    val content = text_new(8)
    val _r = mp_snprintf_i(content, 8, "v%d\n", 1)
    val f = c_fopen{n}{cf_session_tmp,fm_create}(pf | path, "w")
    val ok = (
        if file_is_open(f) then let
            val w = file_put(pf | f, content)
            val c = file_close_ok(pf | f)
        in
            w && c
        end else
            (ignoret(c_file_drop_null(f)); false)
    ): bool
    val () = text_free(content)
in
    ok
end

fn opens{n:int}(pf: !FS_IO | path: !Text(n)): bool = let
    val f = c_fopen{n}{cf_session,fm_read}(pf | path, "r")
in
    if file_is_open(f) then
        check(file_close_ok(pf | f), "okuma akisi kapandi")
    else
        (ignoret(c_file_drop_null(f)); false)
end

implement main0() = let
    val (logio, clk, fsio, mio | ()) = env_open()
    val dir = getenv_or_empty(fsio | "MP_TEST_DIR")
    val path = text_new(256)
    val pr = mp_format_path(path, 256, dir, "/a.txt")
    val ok1 = check(pr > 6 && pr < 256, "yol bicimlenmeli")
    val ok2 = check(write_close(fsio | path), "yazim + file_close_ok true olmali")
    val ok3 = check(opens(fsio | path), "yazilan dosya acilmali")
    val ok4 = check(c_unlink(fsio | path) = 0, "unlink var olan dosyada 0")
    val ok5 = check(c_unlink(fsio | path) <> 0, "unlink olmayan dosyada hata")
    val ok6 = check(not(opens(fsio | path)), "silinen dosya okumak icin acilmamali")
    val full = text_new(16)
    val _r = mp_format_path(full, 16, "/dev/full", "")
    val ok7 = check(not(write_close(fsio | full)), "/dev/full: file_close_ok false olmali (ENOSPC)")
    val () = text_free(full)
    val () = text_free(path)
    val () = env_close(logio, clk, fsio, mio |)
in
    if ok1 && ok2 && ok3 && ok4 && ok5 && ok6 && ok7 then
        prerrln!("file_close_remove ok")
    else
        exit(1)
end
