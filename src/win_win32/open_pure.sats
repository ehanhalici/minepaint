// src/win_win32/open_pure.sats
// SAF: pencere acilisinin kararlari: olcek ve dis pencere boyutu.
staload "sys/screen_px.sats"

#define MIN_CLIENT_H 350     // win_x11/x11_window.dats set_min_size ile ayni
#define DEFAULT_DPI 96
#define TITLE_CAP 48         // baslik ve sinif adi (UTF-16 sozcuk, NUL dahil); WinTitle en cok 40 bayttir

// GetDpiForWindow -> arayuz olcegi. 0: okunamadi. Yuvarlama Xft.dpi ile aynidir (ui/ui.sats ui_scale_parse): q = (dpi + 12) / 24;
// aralik disi olcek ret, q = 4 (kirpma yok).
datatype DpiSeen =
    | DpiOk
    | DpiMissing
    | DpiOdd
typedef DpiScale = @{q = ScaleQ, seen = DpiSeen}
fun dpi_scale(dpi: uint):<> DpiScale = "ext#w32_dpi_scale"

// Dikdortgenin bir kenari [lo, hi); bozuk dikdortgende (islev basarisiz, aralik disi) `else_`.
fun span_or{e:nat | e <= SCREEN_PX_MAX}(ok: int, lo: int, hi: int, else_: int(e)):<> ScreenExtent = "ext#w32_span_or"

// Pencerenin kendi tamsayisi (GetWindowLongW): yazilmadiysa ya da aralik disiysa 0.
fun extent_or0(v: lint):<> ScreenExtent = "ext#w32_extent_or0"
// Istenen boyut (window/ sabiti); aralik disiysa 0 (Windows en kucuk boyutu uygular).
fun w32_extent_of(v: int):<> ScreenExtent = "ext#w32_extent_of"
