// G14/G27: pencere/panel boyutu tipte [0, SCREEN_PX_MAX]: aralik disi sabit ScreenExtent olamaz (ayristirici
// screen_extent_try disinda yol yok).
// modul: sys
// beklenen: unsolved constraint: .*S2Ecst\(<=\)
staload "sys/screen_px.sats"

val too_tall: ScreenExtent = 65536
