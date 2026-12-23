// G14/G27: atomik yazim ilkelleri (session.conf.tmp acma, mkdir, rename, unlink) yazilamaz dizinde BASARISIZ
// olur ve bunu dondurur (sessiz basari yok); kaynak dosya rename reddinden sonra yerinde kalir.
// root iken dizin izinleri etkisizdir: test atlanir.
// modul: sys
// beklenen-rc: 0
// beklenen: ^atomic_write_unwritable ok$
// gecici-dizin: evet
// kok-ise-atla: evet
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

fn opens_w{n:int}(pf: !FS_IO | path: !Text(n)): bool = let
    val f = c_fopen{n}{cf_session_tmp,fm_create}(pf | path, "w")
in
    if file_is_open(f) then
        file_close_ok(pf | f)
    else
        (ignoret(c_file_drop_null(f)); false)
end

implement main0() = let
    val (logio, clk, fsio, mio | ()) = env_open()
    val dir = getenv_or_empty(fsio | "MP_TEST_DIR")
    val tmp = text_new(256)
    val src = text_new(256)
    val dst = text_new(256)
    val sub = text_new(256)
    val r1 = mp_format_path(tmp, 256, dir, "/ro/session.conf.tmp")
    val r2 = mp_format_path(src, 256, dir, "/src.conf")
    val r3 = mp_format_path(dst, 256, dir, "/ro/session.conf")
    val r4 = mp_format_path(sub, 256, dir, "/ro/sub")
    val ok0 = check(
        r1 > 0 && r1 < 256 && r2 > 0 && r2 < 256 && r3 > 0 && r3 < 256 && r4 > 0 && r4 < 256,
        "yollar"
    )
    val ok1 = check(not(opens_w(fsio | tmp)), "yazilamaz dizinde .tmp acilmamali")
    val ok2 = check(c_mkdir(fsio | sub, 493u) <> 0, "yazilamaz dizinde mkdir basarisiz olmali")
    val ok3 = check(opens_w(fsio | src), "yazilabilir dizinde kaynak olusmali")
    val ok4 = check(c_rename(fsio | src, dst) <> 0, "yazilamaz dizine rename basarisiz olmali")
    val ok5 = check(c_unlink(fsio | src) = 0, "rename reddinden sonra kaynak yerinde kalmali")
    val ok6 = check(c_unlink(fsio | tmp) <> 0, "olmayan .tmp silinemez")
    val () = text_free(tmp)
    val () = text_free(src)
    val () = text_free(dst)
    val () = text_free(sub)
    val () = env_close(logio, clk, fsio, mio |)
in
    if ok0 && ok1 && ok2 && ok3 && ok4 && ok5 && ok6 then
        prerrln!("atomic_write_unwritable ok")
    else
        exit(1)
end
