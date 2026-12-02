// src/sys/fs_io.sats
// Dosya sistemi ve ortam etkisi: tum dosya/dizin/ortam cagrilari FS_IO kanitini odunc alir
// (kural R11: bu bildirimler yalniz burada). Kanit window_create_and_run'da uretilir.
staload "sys/capability.sats"
staload "sys/buf.sats"

stadef FS_IO = ENV_IO(2)

// Dosya sahipli (dogrusal) C tutamacidir ve fopen'in dondurdugu adresle indekslidir: FileP(l). l > null acik dosyadir
// (File), aksi basarisiz fopen'dir (NULL). Tutamac kutusuzdur: fopen basina yigin tahsisi yoktur (oturum G/C'si
// tahsissizdir). Basarisizlik deger olarak doner: cagiran file_is_open ile ayirir; acik dosyayi file_close_ok tuketir,
// acilmamis tutamaci file_unopened. Digerleri !File odunc alir. `assume` YOKTUR: kurucu fopen(3)'un kendisi, NULL testi
// prelude'un C testi (atspre_ptr_isnot_null), tuketiciler sys/libc.dats'ta (fclose; NULL icin yan etkisiz test).
absvtype FileP(l:addr) = ptr(l)
vtypedef File = [l:agz] FileP(l)

fun file_open{n:int}(
    pf: !FS_IO | path: !Text(n),
    mode: string
):<!exn,!ref,!wrt> [l:agez] FileP(l) = "mac#fopen"
fun file_is_open{l:addr}(f: !FileP(l)):<> bool(l > null) = "mac#atspre_ptr_isnot_null"
fun file_unopened{l:addr | l <= null}(f: FileP(l)):<> void = "ext#file_unopened"
// Denetimli kapanis (tek kapanis islevi): fclose 0 donerse true; false = tampon bosaltilamadi / yazma ya da kapanis
// hatasi (EIO, ENOSPC ...). Dosya her iki durumda da kapanmistir (tutamac tuketilir); sonuc cagiranda tuketilir
// (oturum yazimi: SaveWriteFailed; oturum okumasi: effect/need.sats CloseFate).
fun file_close_ok(pf: !FS_IO | f: File):<!exn,!ref,!wrt> bool = "ext#file_close_ok"
// unlink(2): true = silindi; false = silinemedi (yok, izin ...). Artik `session.conf.tmp` temizligi icin.
fun file_remove{n:int}(pf: !FS_IO | path: !Text(n)):<!exn,!ref,!wrt> bool = "ext#file_remove"
// Muhurlu satir okuyucu: text_unseal + c_fgets_raw + text_seal (gerceklemesi sys/text_io.dats). true = satir okundu.
// false hem dosya sonu hem okuma hatasidir: ayrim file_read_stop ile yapilir.
fun fgets{n:pos}{l:agz}(
    pf: !FS_IO | b: !Text(n),
    cnt: int(n),
    f: !FileP(l)
):<!exn,!ref,!wrt> bool = "ext#fgets_text"

// fgets false dondukten sonra durmanin nedeni (ferror(3) akis hata gostergesi; gerceklemesi sys/libc.dats).
// Hata gostergesi yoksa fgets'in false donmesinin tek nedeni dosya sonudur (feof ayrica sorulmaz).
datatype ReadStop =
    | ReadStopEof
    | ReadStopError

fun file_read_stop{l:agz}(
    pf: !FS_IO | f: !FileP(l)
):<!exn,!ref,!wrt> ReadStop = "ext#file_read_stop"
// Ham yazici: fgets(3) dogrudan; yalniz muhursuz TextRaw(n) odunc alir (n baytlik dizi, en cok n-1 bayt + NUL yazar).
// Donus C'nin `char *`'idir (NULL = dosya sonu ya da hata, aksi tampon); yalniz yukaridaki muhurlu `fgets` kullanir.
fun c_fgets_raw{b:addr}{n:pos}{l:agz}(
    pf: !FS_IO | buf: !TextRawAt(b, n),
    cnt: int(n),
    f: !FileP(l)
):<!exn,!ref,!wrt> ptr = "mac#fgets"
fun fputs{n:int}{l:agz}(pf: !FS_IO | s: !Text(n), f: !FileP(l)):<!exn,!ref,!wrt> int = "mac#fputs"
fun fflush{l:agz}(pf: !FS_IO | f: !FileP(l)):<!exn,!ref,!wrt> int = "mac#fflush"
fun fileno{l:agz}(pf: !FS_IO | f: !FileP(l)):<!exn,!ref,!wrt> int = "mac#fileno"
fun fsync(pf: !FS_IO | fd: int):<!exn,!ref,!wrt> int = "mac#fsync"
fun rename{n,m:int}(pf: !FS_IO | old: !Text(n), new: !Text(m)):<!exn,!ref,!wrt> int = "mac#rename"
// getenv(3); ortam degiskeni yoksa bos dize (gerceklemesi sys/libc.dats: Stropt0 + stropt_is_some/stropt_unsome).
fun getenv_or_empty(pf: !FS_IO | name: string):<!exn,!ref,!wrt> string = "ext#getenv_or_empty"
fun mkdir{n:int}(pf: !FS_IO | path: !Text(n), mode: uint):<!exn,!ref,!wrt> int = "mac#mkdir"
