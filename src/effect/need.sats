// src/effect/need.sats
// Etki istegi/yaniti sozlugu (G22): ispatli cekirdek (ui) dis dunyaya ihtiyacini tipli bir istekle `Need(k)`
// bildirir, kabuk (window/effects.dats) istegi yorumlar ve AYNI turden `Answer(k)` dondurur. Tur `k` statik
// indekstir: oturum okuma istegini bekleyen devam fonksiyonuna yazma yaniti vermek tip hatasidir.
// Istek ve yanit dogrusaldir (datavtype): her biri tam bir kez tuketilir (G07). Bu modul yalniz veri tanimlar;
// etki kaniti (FS_IO/LOG_IO) burada yoktur.
staload "sys/buf.sats"

// --- Istek turleri (statik indeks) ---
stadef nk_session_read = 0
stadef nk_session_write = 1
stadef nk_log = 2

// --- Oturum satirlari ---
// Her satir sahipli, NUL kanitli 256 baytlik metindir (fgets/snprintf kapasitesi). Okuma tavani 4096 satir
// (bozuk/dev bir dosya acilisi kilitlemez); yazma tavani 64 satir (oturum ~25 satir, <= 16 KB).
stadef session_line_cap = 256
stadef session_read_max = 4096
stadef session_write_max = 64

vtypedef SessionLine = Text(session_line_cap)
vtypedef SessionLines(m:int) = list_vt(SessionLine, m)

// Okumanin bitisi: tavanda hala satir vardiysa fazlasi okunmadi (cekirdek bunu ret olarak bildirir).
datatype ReadEnd =
    | ReadComplete
    | ReadTruncated

// Okuma yaniti: yol kurulamadi (HOME bos ya da yol sigmadi), dosya yok (ilk calisma; ret degil), okuma hatasi
// (fgets dosya sonundan once durdu ve akista ferror var: kismen okunan satirlar kabukta birakilir, cekirdege HICBIR
// satir gelmez) ya da satirlar.
datavtype SessionRead =
    | SessionReadNoPath of ()
    | SessionReadAbsent of ()
    | SessionReadFailed of ()
    | {m:nat | m <= session_read_max} SessionReadLines of (SessionLines(m), ReadEnd)

// Cikistaki kaydetme karari yukleme sonucundan turetilir (cekirdek: ui/session.dats session_read_apply) ve kabuga
// (window/events.dats run_session) tipli olarak tasinir. Kaydetme, diskteki dosyada uygulamanin okuyamadigi veri
// kaldigi bilindiginde bastirilir: okuma hatasi (dosyanin geri kalani okunamadi) ya da 4096 satir tavaninda
// kesilme (geri kalani hic okunmadi). Ikisinde de cikista yazmak o veriyi yok ederdi; onceki dosya yerinde kalir.
// Dosya yok / yol yok / tek tek satir retleri kaydi engellemez (korunacak okunmamis veri yoktur).
datatype SavePolicy =
    | SaveAllowed
    | SaveSuppressedLoadFailed
    | SaveSuppressedLoadTruncated

// Yazma istegi: cekirdegin bicimledigi satirlar ya da bicimleme tasmasi (satir 256 bayta ya da satir sayisi
// tavana sigmadi). Tasma kirpma degildir: kabuk dosyaya dokunmadan SaveFormatOverflow dondurur.
datavtype SessionText =
    | {m:nat | m <= session_write_max} SessionTextLines of (SessionLines(m))
    | SessionTextOverflow of ()

// Kaydetme sonucu. SaveOk disindaki her durumda onceki iyi dosya yerinde kalir.
datatype SaveFate =
    | SaveOk
    | SaveNoPath
    | SaveFormatOverflow
    | SaveOpenFailed
    | SaveWriteFailed
    | SaveSyncFailed
    | SaveRenameFailed

// Oturum yukleme/geri yukleme retleri: cekirdek log yazmaz, retleri veri olarak dondurur; kabuk her birini
// `{"level":"warn","event":..,"status":"rejected","reason":..,"fallback":..}` satirina cevirir.
// Sira dosyadaki sirayla aynidir.
datatype SessionReject =
    | RejectNoPath
    | RejectSwatchIndex
    | RejectSwatchColor
    | RejectActiveSwatch
    | RejectGroup
    | RejectBrushNegative
    | RejectScroll
    | RejectColor
    | RejectSlider
    | RejectUnknownLine
    | RejectTooManyLines
    | RejectBrushNotInGroup

vtypedef SessionRejects = List0_vt(SessionReject)

// --- Istek / yanit ---
datavtype Need(int) =
    | NeedSessionRead(nk_session_read) of ()
    | NeedSessionWrite(nk_session_write) of (SessionText)
    | NeedLogRejects(nk_log) of (SessionRejects)

datavtype Answer(int) =
    | AnswerSessionRead(nk_session_read) of (SessionRead)
    | AnswerSessionWrite(nk_session_write) of (SaveFate)
    | AnswerLogged(nk_log) of ()

// Toplam erisiciler: yalniz kendi turunun yanitini alir (baska tur tip hatasidir) ve yaniti tuketir.
fun answer_session_read(a: Answer(nk_session_read)): SessionRead = "ext#answer_session_read"
fun answer_session_write(a: Answer(nk_session_write)): SaveFate = "ext#answer_session_write"
fun answer_logged(a: Answer(nk_log)): void = "ext#answer_logged"

// Sahipli satir listesini (her satirin metnini) serbest birakir.
fun session_lines_free{m:nat}(ls: SessionLines(m)): void = "ext#session_lines_free"
