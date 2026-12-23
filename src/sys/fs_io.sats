// src/sys/fs_io.sats
// Dosya sistemi ve ortam etkisi: tum dosya/dizin/ortam cagrilari FS_IO kanitini odunc alir (kural R11). Kanit
// window_create_and_run'da uretilir. Yuz isletim sisteminden bagimsizdir; gerceklemesi secili arka uctadir
// (src/os_<ad>/os_files.dats): dosyanin nerede durdugunu, yol ayracini ve dizin haklarini yalniz o bilir.
staload "sys/capability.sats"
staload "sys/buf.sats"

stadef FS_IO = ENV_IO(2)

// Programin actigi butun dosyalar (k): oturum dosyasi ve onun gecici hali. Ikisi ayni dizindedir. Cagiran yol metni
// vermez, dosyayi adiyla verir: yol her islemde arka ucta yeniden kurulur, yani iki dosyanin yolu karistirilamaz.
stadef cf_session = 0
stadef cf_session_tmp = 1
datatype ConfigFile(int) =
    | ConfigSession(cf_session)
    | ConfigSessionTmp(cf_session_tmp)

// FileRead: okumak icin; FileCreate: bos olarak olustur (varsa kes). Baytlar oldugu gibidir: satir sonu cevrilmez.
stadef fm_read = 0
stadef fm_create = 1
datatype FileMode(int) =
    | FileRead(fm_read)
    | FileCreate(fm_create)

// Dosya sahipli (dogrusal) tutamactir: adresi l, hangi dosya oldugu k, kipi m tiptedir. Okumak icin acilan dosyaya
// yazmak ve tersi derleme hatasidir. Tutamac kutusuzdur (acma basina ATS tahsisi yoktur). `assume` YOKTUR: kurucusu
// arka ucun C baglamasidir.
absvtype FileP(l:addr, k:int, m:int) = ptr(l)
vtypedef File(k:int, m:int) = [l:agz] FileP(l, k, m)

// Yol tamponu cagiranindir; icerigi cagridan sonra anlamsizdir. OpenNoPath: ayar dizini bilinmiyor ya da yol tampona
// sigmiyor (dosyaya dokunulmaz); OpenFailed: dosya yok ya da acilamadi. Tutamac yalniz OpenOk'ta (0) vardir.
datatype OpenFate(int) =
    | OpenOk(0)
    | OpenNoPath(1)
    | OpenFailed(2)

// Ayar dizinlerini olusturur; false: en az biri olusturulmadi (var olan dizin de false'tur, ret degildir).
fun config_dirs{n:pos}(pf: !FS_IO | buf: !Text(n), cap: int(n)):<!exn,!ref,!wrt> bool = "ext#config_dirs"
fun config_open{n:pos}{k,m:int}(
    pf: !FS_IO | buf: !Text(n),
    cap: int(n),
    which: ConfigFile(k),
    mode: FileMode(m),
    f: &File(k, m)? >> opt(File(k, m), r == 0)
):<!exn,!ref,!wrt> #[r:int] OpenFate(r) = "ext#config_open"
// true = silindi; false = silinemedi (yok, izin ...). Yalniz gecici dosya silinebilir.
fun config_remove{n:pos}(
    pf: !FS_IO | buf: !Text(n),
    cap: int(n),
    which: ConfigFile(cf_session_tmp)
):<!exn,!ref,!wrt> bool = "ext#config_remove"

// Denetimli kapanis: false = tampon bosaltilamadi / yazma ya da kapanis hatasi. Dosya her iki durumda da kapanmistir
// (tutamac tuketilir).
fun file_close_ok{k,m:int}(pf: !FS_IO | f: File(k, m)):<!exn,!ref,!wrt> bool = "ext#file_close_ok"

// Metnin tamami (NUL'a kadar) yazildi mi?
fun file_put{n:int}{l:agz}{k:int}(
    pf: !FS_IO | f: !FileP(l, k, fm_create),
    s: !Text(n)
):<!exn,!ref,!wrt> bool = "ext#file_put"

// Muhurlu satir okuyucu. true = satir okundu; false hem dosya sonu hem okuma hatasidir: ayrim file_read_stop ile yapilir.
fun fgets{n:pos}{l:agz}{k:int}(
    pf: !FS_IO | b: !Text(n),
    cnt: int(n),
    f: !FileP(l, k, fm_read)
):<!exn,!ref,!wrt> bool = "ext#fgets_text"

// fgets false dondukten sonra durmanin nedeni.
datatype ReadStop =
    | ReadStopEof
    | ReadStopError

fun file_read_stop{l:agz}{k:int}(
    pf: !FS_IO | f: !FileP(l, k, fm_read)
):<!exn,!ref,!wrt> ReadStop = "ext#file_read_stop"

// --- Kalici yazim ---
// COMMITTED(k): k dosyasina yazilan her sey diske indi ve dosya basariyla kapandi. Iki olgu soyut onermedir; ureticileri
// yalniz C baglamalaridir (arka ucun basarili diske indirmesi, sys/stdio.sats'in basarili kapatmasi), baska yerde kurulamaz. Kanit
// dogrusaldir: config_replace onu tuketir.
absprop FILE_SYNCED(l:addr, k:int)
absprop FILE_CLOSED(l:addr, k:int)
dataview COMMITTED(k:int) = {l:addr} COMMIT_OF(k) of (FILE_SYNCED(l, k), FILE_CLOSED(l, k))

datatype CommitFate(int) =
    | CommitOk(0)
    | CommitSyncFailed(1)
    | CommitCloseFailed(2)

// Diske indirir ve kapatir (indirme basarisizsa da kapatir). Tutamaci tukettigi icin indirmeden sonra yazmak yazilamaz.
fun file_commit{k:int}(
    pf: !FS_IO | f: File(k, fm_create)
):<!exn,!ref,!wrt> [r:int] (option_v(COMMITTED(k), r == 0) | CommitFate(r)) = "ext#file_commit"

// Gecici dosyayi oturum dosyasinin yerine koyar; eskisi varsa uzerine yazar. Sonuc ya eski ya yeni dosyadir, ara durum
// yoktur; false = eskisi yerinde. Kanitsiz (diske inmemis ya da kapanmamis dosyayla) cagri derlenmez.
fun config_replace{n,m:pos}(
    pf: !FS_IO, done: COMMITTED(cf_session_tmp) | tmp: !Text(n),
    ncap: int(n),
    dst: !Text(m),
    mcap: int(m)
):<!exn,!ref,!wrt> bool = "ext#config_replace"

// Ortam degiskeni; yoksa bos dize (ISO C getenv, sys/libc.dats).
fun getenv_or_empty(pf: !FS_IO | name: string):<!exn,!ref,!wrt> string = "ext#getenv_or_empty"
