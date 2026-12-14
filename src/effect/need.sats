// src/effect/need.sats
// Etki istegi/yaniti sozlugu (G22): ispatli cekirdek (ui, window/step_pure) dis dunyadan yalniz tipli yanitlar alir:
// kabuk (window/effects.dats, window/events.dats) istegi kendi etki kanitiyla yerine getirir ve tur indeksi `k`
// istekle ayni olan DUZ bir yanit `Reply(k, a)` verir (asagida). Bekleyen devam fonksiyonuna baska turun yanitini
// vermek tip hatasidir. Yanitlar duz kayittir: istek/yanit basina yigin tahsisi yoktur. Bu modul yalniz veri tanimlar;
// etki kaniti (FS_IO/LOG_IO) burada yoktur.
staload "sys/buf.sats"

// --- Istek turleri (statik indeks) ---
// Oturum G/C'si satir satir ve DUZ yanitlarla yurur (asagida Reply(k, a); olay basina/satir basina yigin tahsisi yok):
// kabuk (window/effects.dats) satiri cagiranin sabit tamponuna okur ve cekirdege Reply(nk_session_line, int(i)) ile
// verir; okumanin bitisini Reply(nk_session_read, LoadReply), kaydin sonucunu Reply(nk_session_write, SaveReply) ile
// bildirir. Yanlis turde yanit vermek tip hatasidir (tests/negative/wrong_answer_kind.dats).
stadef nk_session_read = 0
stadef nk_session_write = 1
stadef nk_session_line = 2

// --- Oturum satirlari ---
// Satir tamponu NUL kanitli 256 baytlik metindir (fgets/snprintf kapasitesi); cagiran (kabuk) baslangicta BIR kez
// ayirir (window/effects.sats SessionBufs). Okuma tavani 4096 satir (bozuk/dev bir dosya acilisi kilitlemez); yazilan
// dosya sabit session_write_lines satirdir (12 swatch, 4 secim, renk, 8 kaydirici, dock yani, arkaplan).
stadef session_line_cap = 256
stadef session_read_max = 4096
stadef session_write_lines = 27

vtypedef SessionLine = Text(session_line_cap)

// Okumanin bitisi. Yol kurulamadi (HOME bos ya da yol sigmadi), dosya yok (ilk calisma; ret degil), okuma hatasi
// (fgets dosya sonundan once durdu ve akista ferror var), dosya sonu, ya da tavanda hala satir vardi (fazlasi
// okunmadi; cekirdek bunu ret olarak bildirir).
datatype LoadEnd =
    | LoadNoPath
    | LoadAbsent
    | LoadFailed
    | LoadComplete
    | LoadTruncated

// Okuma akisinin kapanisi (fclose sonucu): dosya acilmadiysa CloseNone. Yukleme sonucu kapanistan ONCE kesinlesir
// (okuma akisinda bosaltilacak tampon yoktur): cekirdek kapanis hatasini kapsamli eslesmeyle karsilar ve sonucu
// degistirmez; satir yazilmaz (scripts/fault_tests.sh (o5) sozlesmesi).
datatype CloseFate =
    | CloseNone
    | CloseOk
    | CloseFailed

typedef LoadReply = @{
    fin = LoadEnd,
    close = CloseFate
}

// Cikistaki kaydetme karari yukleme sonucundan turetilir (cekirdek: ui/sidebar_state.dats session_load_finish) ve
// kabuga (window/events.dats run_app) tipli olarak tasinir. Kaydetme, diskteki dosyada uygulamanin okuyamadigi veri
// kaldigi bilindiginde bastirilir: okuma hatasi (dosyanin geri kalani okunamadi) ya da 4096 satir tavaninda
// kesilme (geri kalani hic okunmadi). Ikisinde de cikista yazmak o veriyi yok ederdi; onceki dosya yerinde kalir.
// Dosya yok / yol yok / tek tek satir retleri kaydi engellemez (korunacak okunmamis veri yoktur).
datatype SavePolicy =
    | SaveAllowed
    | SaveSuppressedLoadFailed
    | SaveSuppressedLoadTruncated

// Kaydetme sonucu. SaveOk disindaki her durumda onceki iyi dosya yerinde kalir. SaveFormatOverflow: bir satir 256
// bayta sigmadi (dosyaya dokunulmadan once denetlenir; kirpilmis oturum yazilmaz).
datatype SaveFate =
    | SaveOk
    | SaveNoPath
    | SaveFormatOverflow
    | SaveOpenFailed
    | SaveWriteFailed
    | SaveSyncFailed
    | SaveRenameFailed

// Kayit dizinlerinin olusturulmasi (mkdir ~/.config, ~/.config/minepaint): mkdir sonucu bilgi tasir ama karar gecici
// dosyanin fopen'idir (dizin zaten varsa EEXIST ya da baska hata zararsizdir; yoksa fopen basarisiz olur ve
// SaveOpenFailed tek satir loglanir: fault_tests (k7)/(k8)). Cekirdek kapsamli eslesmeyle karsilar.
datatype DirFate =
    | DirsReady
    | DirsNotCreated

// Basarisiz kayittan sonra gecici dosyanin silinmesi (unlink): TmpKept = gecici dosya hic olusmadi ya da silinemedi.
// Artik .tmp iyi dosyayi etkilemez (sonraki kayit "w" ile kesip yeniden yazar, yukleme onu okumaz); satir yazilmaz
// (fault_tests (k9) sozlesmesi). TmpUntouched: kayit basarili ya da hic denenmedi.
datatype TmpFate =
    | TmpUntouched
    | TmpRemoved
    | TmpKept

typedef SaveReply = @{
    fate = SaveFate,
    dirs = DirFate,
    tmp = TmpFate
}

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
    | RejectDock
    | RejectBackground
    | RejectUnknownLine
    | RejectTooManyLines
    | RejectBrushNotInGroup

// Satir retleri tamponu: okuma sirasinda satir retleri (en cok satir basina bir) dosya sirasiyla buraya yazilir ve
// yalniz okuma basariyla bittiyse loglanir (okuma hatasinda hicbir satir ve ret uygulanmaz). Cagiran (kabuk)
// baslangicta BIR kez ayirir; indeks tipte [0, session_read_max).
vtypedef RejectBuf = arrayptr(SessionReject, session_read_max)

fun reject_buf_new():<!wrt> RejectBuf = "ext#reject_buf_new"
fun reject_buf_free(b: RejectBuf):<!wrt> void = "ext#reject_buf_free"
fun reject_buf_set{k:nat | k < session_read_max}(
    b: !RejectBuf,
    k: int(k),
    r: SessionReject
):<!wrt> void = "ext#reject_buf_set"
fun reject_buf_get{k:nat | k < session_read_max}(
    b: !RejectBuf,
    k: int(k)
):<> SessionReject = "ext#reject_buf_get"

// --- Duz yanitlar (tahsissiz): oturum (nk_session_*, yukarida) ve olay dongusu ---
// Olay dongusunun saf adimi (window/step_pure.sats) disaridan yalniz bu yanitlari alir; her yanit isteginin
// turunu statik indeks olarak tasir. Yanit DUZ bir kayittir (olay basina yigin tahsisi yok): `kind` alani tur
// indeksinin tekil tamsayisidir, `body` yukudur. Saati bekleyen devam fonksiyonuna X olayi yaniti (ya da tersi)
// vermek tip hatasidir: tur indeksi (ve yuk tipi) eslesmelidir (tests/negative/wrong_reply_kind_*.dats).
// Yorumlayici (kabuk) her yaniti kendi etki kanitiyla uretir: window/events.dats perform_*.
stadef nk_pending = 3 // bekleyen X olay sayisi (XPending; X_IO)
stadef nk_xevent = 4 // siradaki X olayi, kabukta bir kez cozulmus (XNextEvent + saat; X_IO, CLOCK_IO)
stadef nk_peek = 5 // kuyrukta siradaki olaya tuketmeden bakis (XEventsQueued + XPeekEvent; X_IO)
stadef nk_clock = 6 // saat ornegi (CLOCK_IO)

typedef Reply(k:int,a:t@ype) = @{
    kind = int(k),
    body = a
}
