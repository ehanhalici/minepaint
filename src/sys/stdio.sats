// src/sys/stdio.sats
// ISO C <stdio.h>'in acik dosya (FILE *) uzerindeki TEK yuzu (kural G16): isletim sistemi arka uclari (src/os_*) paylasir.
// Dosyayi acmak, yerine koymak, silmek ve diske indirmek ISO C'de yoktur ya da sistemden sisteme degisir: arka uctadir.
staload "sys/buf.sats"
staload "sys/fs_io.sats"

// 0 donen C cagrisi basarilidir; sonuc tipte r'ye baglidir (kalicilik kanitlari bununla acilir).
fun io_ok{r:int}(r: int(r)):<> bool(r == 0)

// --- Tutamac ---
fun file_is_open{l:addr}{k,m:int}(f: !FileP(l, k, m)):<> bool(l > null) = "mac#atspre_ptr_isnot_null"
// Acilmamis (NULL) tutamaci prelude'un yan etkisiz `p == 0` testi tuketir: NULL bir kaynak degildir.
fun c_file_drop_null{l:addr | l <= null}{k,m:int}(f: FileP(l, k, m)):<> bool(l <= null) = "mac#atspre_ptr_is_null"
// Arka ucun acma cagrisindan donen tutamac cagirana gecer; NULL ise OpenFailed.
fun file_got{l:agez}{k,m:int}(
    g: FileP(l, k, m), f: &File(k, m)? >> opt(File(k, m), r == 0)
):<!wrt> #[r:int] OpenFate(r)

// --- Okuma, yazma, kapanis ---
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
// Tutamaci her durumda tuketir.
fun c_fclose{l:agz}{k,m:int}(
    pf: !FS_IO | f: FileP(l, k, m)
):<!exn,!ref,!wrt> [r:int] (option_p(FILE_CLOSED(l, k), r == 0) | int(r)) = "mac#fclose"

// --- Kalicilik zinciri: fflush -> file_to_disk -> fclose (file_commit) ---
// FLUSHED: C tamponu isletim sistemine gecti; tek ureticisi basarili fflush'tir.
absprop FLUSHED(l:addr, k:int)
fun c_fflush{l:agz}{k:int}(
    pf: !FS_IO | f: !FileP(l, k, fm_create)
):<!exn,!ref,!wrt> [r:int] (option_p(FLUSHED(l, k), r == 0) | int(r)) = "mac#fflush"
// Arka ucun TEK adimi (src/os_<ad>/os_files.dats): bosaltilmis dosyayi diske indirir. FILE_SYNCED yalniz 0 donusuyle gelir.
fun file_to_disk{l:agz}{k:int}(
    pf: !FS_IO, flushed: FLUSHED(l, k) | f: !FileP(l, k, fm_create)
):<!exn,!ref,!wrt> [r:int] (option_p(FILE_SYNCED(l, k), r == 0) | int(r))
