// tests/surf_cpu_win32/surf_glue.dats
// modul: gfx
// Win32 + CPU yuzeyinin (src/surf_cpu_win32) C surucusu (surf_main.c) icin ince sarmalayicilar. Etki kanitlari burada uretilemez:
// sarmalayici onlari parametre alir, C'de yoklar.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "sys/mem_io.sats"
staload "sys/log_io.sats"
staload "win_win32/hwnd.sats"
staload "win/win.sats"
staload "win_state.sats"
staload "win/image_box.sats"
staload "gfx/gfx.sats"
staload "gfx/gfx_win.sats"
staload "gfx_cpu/frame_pure.sats"
staload "gfx_state.sats"
staload "surf_state.sats"
staload "surf_cpu_win32/gdi_pure.sats"

vtypedef SurfOpt = Option_vt(GfxWin)
// Baglanti ve kayitlari win_win32'nindir; yuzey onlardan yalniz W32_CONN'un ILK alanini (pencere tutamaci) okur. C surucusu bastaki
// alani dolu, gerisi sifir bir blok verir: sinama win_win32'nin kayitlarina bagli kalmaz.
// NULL: yuzey acilamadi.
extern fun srf_open(logio: !LOG_IO, cio: !CONN_IO | l: !WinLink, h: HwndTry): SurfOpt = "ext#srf_open"
implement srf_open(logio, cio | l, h) =
    case+ gfx_win_config(logio | l) of
    | ~None_vt() => None_vt()
    | ~Some_vt(cfg) => let
            val s = gfx_win_open(logio, cio | l, cfg, @{hwnd = h})
            val+ ~W32_CFG() = cfg
        in
            s
        end

extern fun srf_close(logio: !LOG_IO, cio: !CONN_IO | l: !WinLink, s: SurfOpt): void = "ext#srf_close"
implement srf_close(logio, cio | l, s) =
    case+ s of
    | ~Some_vt(w) => gfx_win_close(logio, cio | l, w)
    | ~None_vt() => ()

extern fun srf_fit(mio: !MEM_IO, gio: !GFX_IO, cio: !CONN_IO, logio: !LOG_IO | c: !WinConn, s: !SurfOpt, w: int, ht: int, g: !Gfx): void
    = "ext#srf_fit"
implement srf_fit(mio, gio, cio, logio | c, s, w, ht, g) =
    case+ s of
    | @Some_vt(x) => let
            val _ = gfx_win_fit(mio, gio, cio, logio | c, x, w, ht, g)
            prval () = fold@(s)
        in
        end
    | None_vt() => ()

extern fun srf_present(gio: !GFX_IO, cio: !CONN_IO | c: !WinConn, s: !SurfOpt, g: !Gfx): void = "ext#srf_present"
implement srf_present(gio, cio | c, s, g) =
    case+ s of
    | @Some_vt(x) => let
            val () = gfx_win_present(gio, cio | c, x, g)
            prval () = fold@(s)
        in
        end
    | None_vt() => ()

// Son gonderimin izi: 0 temiz (gitti ya da is yoktu), 2 baglam yok, 3 satirlar eksik, 4 baglam birakilamadi.
extern fun srf_fate(s: !SurfOpt): int = "ext#srf_fate"
implement srf_fate(s) =
    case+ s of
    | @Some_vt(x) => let
            val+ @GDI_SURF(t) = x
            val k = (
                case+ t.last of
                | SendIdle() => 0
                | SendDone() => 1
                | SendNoDc() => 2
                | SendShort() => 3
                | SendDcKept() => 4
            ): int
            prval () = fold@(x)
            prval () = fold@(s)
        in
            k
        end
    | None_vt() => ~1

// Gonderilecek iki dikdortgen dogrudan kurulur (sahnenin hesabi tests/gfx_cpu'da sinanir). Donus: tam gonderim istegi (force).
extern fun srf_rects(g: !Gfx, ax0: int, ax1: int, ay0: int, ay1: int, bx0: int, bx1: int, by0: int, by1: int): void = "ext#srf_rects"
implement srf_rects(g, ax0, ax1, ay0, ay1, bx0, bx1, by0, by1) = let
    val+ @GFX_BOX(r) = g
    val () = r.sc.win := clip_of(px_of_int(0), px_of_int(IMAGE_SIDE), px_of_int(0), px_of_int(IMAGE_SIDE))
    val () = r.sc.dmg := clip_of(px_of_int(ax0), px_of_int(ax1), px_of_int(ay0), px_of_int(ay1))
    val () = r.sc.ui_old := clip_of(px_of_int(bx0), px_of_int(bx1), px_of_int(by0), px_of_int(by1))
    val () = r.sc.pen.touched := clip_none()
    prval () = fold@(g)
in
end

extern fun srf_force(g: !Gfx): int = "ext#srf_force"
implement srf_force(g) = let
    val+ @GFX_BOX(r) = g
    val f = r.sc.force
    prval () = fold@(g)
in
    if f then 1 else 0
end
