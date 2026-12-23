// src/window/app_box.sats
// Acilmis pencere uygulamasi: sahipli (dogrusal) kutu. app_create bir Option_vt dondurur (basarisizsa None); kabuk
// (window/events.dats run_app) kutuyu bir kez bozar, parcalarini dunya kutusuna tasir ve kapanista app_destroy'a verir.
// Kutu SAYDAM bir datavtype'tir (assume yok): kurmak icin bir WinConn ve bir GfxWin gerekir ve onlari yalniz window.dats
// edinir (win_link_open / gfx_win_open; check_modules M006), yani MpApp baska modulde uydurulamaz.
staload "sys/log_io.sats"
staload "sys/fs_io.sats"
staload "sys/mem_io.sats"
staload "gfx/gfx.sats"
staload "gfx/gfx_win.sats"
staload "win/win.sats"
staload "ui/ui.sats"

datavtype MpApp =
    | APP_BOX of (
          WinConn (* conn: baglanti ve pencere *),
          GfxWin (* surf: cizim yuzeyi *),
          ScaleRead (* scale: HiDPI olcegi, pencere gorunmeden once okunur (S9) *)
      )

fun app_create{w,h:pos}(
    mio: !MEM_IO, logio: !LOG_IO, fsio: !FS_IO | w: int(w),
    h: int(h),
    title: WinTitle
):<!exn,!ref,!wrt> [ok:bool] (option_v(@(GFX_IO, CONN_IO), ok) | option_vt(MpApp, ok)) = "ext#app_create"
// Imlec ve kalem, cizim yuzeyi, pencere, baglanti: edinilisin tersi sirada birakilir.
fun app_destroy(
    logio: !LOG_IO, gio: GFX_IO, cio: CONN_IO | c: WinConn,
    w: GfxWin
):<!exn,!ref,!wrt> void = "ext#app_destroy"
