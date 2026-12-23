// src/win_x11/win_state.sats
// X11 arka ucunun durumu (win/win.sats tipleri): baglanti Xlib ekrani, bicim XVisualInfo, pencere kimligi XID ve kapatma
// atomu. WinConnState saydam bir datavtype'tir (assume yok): alanlari sahipli tutamaclardir ve onlari yalniz Xlib baglamalari
// uretir (win_x11/x_io.sats), yani baska modulde uydurulamaz.
staload "win_x11/x_io.sats"
staload "win_x11/event.sats"
staload "win_x11/display_box.sats"
staload "win_x11/visual_box.sats"

vtypedef WinLinkState = Display
vtypedef WinCfgState = Vis
typedef WinIdState = @{win = ulint, wm_delete = ulint}

datavtype WinConnState =
    | WIN_X11 of (
          Display (* dpy *),
          WinIdState (* id *),
          ulint (* cursor *),
          Xi2State (* xi2 *)
      )

typedef WinRawState = XEvent
