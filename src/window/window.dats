// src/window/window.dats
// Uygulama penceresinin yasam dongusu (yuz: window/app_box.sats): baglanti -> bicim -> pencere -> cizim yuzeyi -> olaylar.
// Pencere sistemi ve cizim arka ucu adlariyla gecmez (win/win.sats, gfx/gfx_win.sats). Her kaynak dogrusaldir: hata yolunda
// birakmamak derleme hatasidir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

staload "sys/capability.sats"
staload "sys/log_io.sats"
staload "sys/mem_io.sats"
staload "sys/fs_io.sats"
staload "gfx/gfx.sats"
staload "gfx/gfx_win.sats"
staload "win/win.sats"
staload "window/app_box.sats"
staload "ui/ui.sats"

// Pencere etki kanitlari (sys/capability.sats WIN_IO): temsil yalniz bu dosyada acik (G03 tek sahip) ve yerel bir
// dataview'dur: EFF_CONN yalniz conn_open'da (baglanti gercekten acildiginda), EFF_GFX yalniz gfx_start'ta (cizim yuzeyi
// gercekten acildiginda) uretilir; conn_close / app_destroy tuketir. Tur indeksi dataview'dadir: bu dosyada da CONN_IO ile
// GFX_IO birbirinin yerine gecmez.
// DEGISMEZ: WIN_IO(0) (CONN_IO) var <=> baglanti acik; WIN_IO(1) (GFX_IO) var <=> cizim yuzeyi acik.
// INDIRGENEMEZ: kanitin yalniz kaynagi acan islevde uretilebilmesi icin view'un temsili sahip disinda gizli olmalidir;
// .sats'ta adlandirilan bir tipin kuruculari ATS'te ancak abstype + assume ile gizlenir (saydam dataview'un
// kurucusu her ice alana acik olurdu). Iki sahip (window, effect_root) icin iki view, ikisi icin iki assume.
dataview win_eff(int) =
    | EFF_CONN(0) of ()
    | EFF_GFX(1) of ()

assume WIN_IO(k:int) = win_eff(k)

// Claim: CONN_IO kaniti yalniz baglanti gercekten acildiginda uretilir; conn_close kaniti baglantiyla birlikte tuketir.
fn conn_open(logio: !LOG_IO, fsio: !FS_IO | ):<!exn,!ref,!wrt> [ok:bool] (option_v(CONN_IO, ok) | option_vt(WinLink, ok)) =
    case+ win_link_open(logio, fsio | ) of
    | ~Some_vt(l) => (Some_v(EFF_CONN()) | Some_vt(l))
    | ~None_vt() => (None_v() | None_vt())

fn conn_close(logio: !LOG_IO, cio: CONN_IO | l: WinLink):<!exn,!ref,!wrt> void = let
    val () = win_link_close(logio, cio | l)
    prval EFF_CONN() = cio
in
    ()
end

// Claim: GFX_IO kaniti yalniz cizim yuzeyi gercekten acildiginda uretilir (gfx_win_open; basarisizligi arka uc loglar);
// app_destroy kaniti yuzeyle birlikte tuketir. Acilamayan pencereye yuzey kurulmaz.
fn gfx_start(
    logio: !LOG_IO, cio: !CONN_IO | l: !WinLink,
    cfg: !WinCfg,
    o: WinOpened
):<!exn,!ref,!wrt> [ok:bool] (option_v(GFX_IO, ok) | option_vt(GfxWin, ok)) =
    if o.ok then (
        case+ gfx_win_open(logio, cio | l, cfg, o.id) of
        | ~Some_vt(w) => (Some_v(EFF_GFX()) | Some_vt(w))
        | ~None_vt() => (None_v() | None_vt())
    ) else
        (None_v() | None_vt())

vtypedef AppResult = [ok:bool] (option_v(@(GFX_IO, CONN_IO), ok) | option_vt(MpApp, ok))

// --- app_create hata yollari: her yol o ana kadar edinilen kaynaklari ters sirada birakir ---
fn app_fail(logio: !LOG_IO | cio: CONN_IO, l: WinLink):<!exn,!ref,!wrt> AppResult = let
    val () = conn_close(logio, cio | l)
in
    (None_v() | None_vt())
end

fn app_with_cfg{w,h:pos}(
    mio: !MEM_IO, logio: !LOG_IO | cio: CONN_IO,
    l: WinLink,
    cfg: WinCfg,
    w: int(w),
    h: int(h),
    title: WinTitle
):<!exn,!ref,!wrt> AppResult = let
    val o = win_window_open(logio, cio | l, cfg, w, h, title)
    val (pf | r) = gfx_start(logio, cio | l, cfg, o)
    val () = win_cfg_free(logio, cio | cfg)
in
    case+ r of
    | ~None_vt() => let
            prval None_v() = pf
            val () = win_window_close(logio, cio | l, o.id)
        in
            app_fail(logio | cio, l)
        end
    | ~Some_vt(s) => let
            prval Some_v(gio) = pf
            val c = win_start(mio, logio, cio | l, o.id)
        in
            (Some_v(@(gio, cio)) | Some_vt(APP_BOX(c, s, o.scale)))
        end
end

implement app_create(mio, logio, fsio | w, h, title) = let
    val (pf | r) = conn_open(logio, fsio | )
in
    case+ r of
    | ~None_vt() => let
            prval None_v() = pf
        in
            (None_v() | None_vt())
        end
    | ~Some_vt(l) => let
            prval Some_v(cio) = pf
        in
            case+ gfx_win_config(logio | l) of
            | ~None_vt() => app_fail(logio | cio, l)
            | ~Some_vt(cfg) => app_with_cfg(mio, logio | cio, l, cfg, w, h, title)
        end
end

implement app_destroy(logio, gio, cio | c, w) = let
    val @(l, id) = win_stop(logio, cio | c)
    val () = gfx_win_close(logio, cio | l, w)
    prval EFF_GFX() = gio
    val () = win_window_close(logio, cio | l, id)
in
    conn_close(logio, cio | l)
end
