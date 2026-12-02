// src/window/effects.sats
// Kabugun oturum yorumlayicisi (G22): dosya sistemi ve gunluk kanitlariyla oturumu satir satir okur/yazar ve cekirdege
// (ui) tipli duz yanitlar verir (effect/need.sats Reply(nk_session_*, ...)). FS_IO/LOG_IO yalniz kabukta (window)
// tutulur. Tum tamponlar (tek satir tamponu, iki yol tamponu, satir retleri tamponu) cagiranin SessionBufs kaydindadir
// ve baslangicta bir kez ayrilir: yukleme ve kayit tahsis yapmaz.
staload "sys/buf.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "effect/need.sats"
staload "canvas/canvas.sats"
staload "ui/ui.sats"

vtypedef SessionBufs = @{
    line = SessionLine,
    path = Text(512),
    tmp = Text(512),
    rejects = RejectBuf
}

fun session_bufs_new():<!wrt> SessionBufs = "ext#session_bufs_new"
fun session_bufs_free(b: SessionBufs):<!wrt> void = "ext#session_bufs_free"

// ~/.config/minepaint/session.conf'u satir satir okur, her satiri cekirdege verir; okuma hatasi ve retler tek satir
// olarak loglanir. Donus: cikistaki kaydetme politikasi.
fun session_load{n,nb:int}(
    fsio: !FS_IO, logio: !LOG_IO | b: &SessionBufs,
    canvas_ptr: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!exn,!ref,!wrt> SavePolicy = "ext#session_load"

// Oturumu atomik olarak yazar (gecici dosya + fflush + fsync + denetimli fclose + rename); basarisizlik tek satir.
fun session_save(
    fsio: !FS_IO, logio: !LOG_IO | b: &SessionBufs,
    u: &UiState
):<!exn,!ref,!wrt> void = "ext#session_save"

// Kaydetme bastirildiginda (SavePolicy != SaveAllowed) nedeni tek satir olarak kaydeder; SaveAllowed satir yazmaz.
// Oturum log metinlerinin tamami effects.dats icindedir.
fun report_save_suppressed(
    logio: !LOG_IO | p: SavePolicy
):<!exn,!ref,!wrt> void = "ext#report_save_suppressed"
