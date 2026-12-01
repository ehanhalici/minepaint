// G23/G27: Text tip-durumu calisma zamaninda da tutar: text_new -> ham C yazicisi (Text >> TextRaw) -> text_seal
// -> okuyucu (text_len/text_at). Kirpilan snprintf ciktisinda son bayt 0 kalir; muhurlu fgets EOF'ta false doner.
// modul: sys
// beklenen-rc: 0
// beklenen: ^text_seal ok$
// gecici-dizin: evet
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/buf.sats"
staload "sys/fs_io.sats"
staload "sys/text_io.sats"
staload "sys/effect_root.sats"

fn check(ok: bool, what: string): bool = (if not ok then prerrln!("YANLIS: ", what); ok)

// "hello42\n" yazar; true = yazildi ve kapanis basarili.
fn write_sample{n:int}(pf: !FS_IO | path: !Text(n)): bool = let
    val content = text_new(16)
    val r = mp_snprintf_i(content, 16, "hello%d\n", 42)
    val f = file_open(pf | path, "w")
    val ok = (
        if file_is_open(f) then let
            val w = fputs(pf | content, f)
            val c = file_close_ok(pf | f)
        in
            w >= 0 && c
        end else
            (file_unopened(f); false)
    ): bool
    val () = text_free(content)
in
    check(r = 8, "snprintf donusu 8 olmali") && ok
end

// Ham okuyucu (TextRaw) + text_seal; ardindan muhurlu fgets EOF'ta false.
fn read_back{n:int}(pf: !FS_IO | path: !Text(n)): bool = let
    val f = file_open(pf | path, "r")
in
    if file_is_open(f) then let
        val line = text_new(32)
        val got = c_fgets_raw(pf | line, 32, f)
        val () = text_seal(line, 32)
        val len = text_len(line, 32)
        val h = text_at(line, 0)
        val nl = (if len = 8 then text_at(line, 7) else ~1): int
        val last = text_at(line, 31)
        val more = fgets(pf | line, 32, f)
        val last2 = text_at(line, 31)
        val () = text_free(line)
        val closed = file_close_ok(pf | f)
    in
        check(got, "c_fgets_raw satir okumali")
            && check(len = 8, "text_len 8 olmali")
            && check(h = 104, "ilk bayt 'h'")
            && check(nl = 10, "satir sonu")
            && check(last = 0, "muhur: son bayt 0")
            && check(not more, "EOF'ta fgets false")
            && check(last2 = 0, "EOF sonrasi da muhurlu")
            && check(closed, "okuma akisi kapandi")
    end else (
        file_unopened(f);
        check(false, "yazilan dosya acilamadi")
    )
end

implement main0() = let
    val (logio, clk, fsio | ()) = env_open()
    val dir = getenv_or_empty(fsio | "MP_TEST_DIR")
    val path = text_new(256)
    val pr = mp_format_path(path, 256, dir, "/seal.txt")
    val ok_path = check(pr > 9 && pr < 256, "yol bicimlenmeli")
    // Kirpma: 6 bayt istenir, 3 bayt + NUL sigar; donus >= kapasite.
    val small = text_new(4)
    val tr = mp_snprintf_i(small, 4, "%d", 123456)
    val ok_trunc =
        check(tr = 6, "kirpma donusu 6")
            && check(text_len(small, 4) = 3, "kirpilmis uzunluk 3")
            && check(text_at(small, 3) = 0, "kirpilmis son bayt 0")
    val () = text_free(small)
    val ok_write = write_sample(fsio | path)
    val ok_read = read_back(fsio | path)
    val () = text_free(path)
    val () = env_close(logio, clk, fsio |)
in
    if ok_path && ok_trunc && ok_write && ok_read then
        prerrln!("text_seal ok")
    else
        exit(1)
end
