// src/gfx_dx/patch_pure.sats
// SAF: kopya bolgelerinin koseleri. Bolgenin dokunun icinde kaldigi TIPTEDIR; degerler defterin yama konumuyla
// (canvas/history_pure.sats PatchIn: ax, ay, px, py) aynidir: dx.patch_spot ispati.
staload "canvas/layer_box.sats"
staload "canvas/history_pure.sats"
staload "gfx/draw_cmd.sats"

// side kenarli dokuda 64 pikselllik blogun kosesi.
typedef Corner(side:int) = [x:nat | x + 64 <= side] @{lo = uint(x), hi = uint(x + 64)}
fun corner_first():<> Corner(64)
// Tile blogu (tx, ty) ve atlas yuvasi (ax, ay); satir 0 iki dokuda da ayni yondedir.
typedef Spot = @{tx = Corner(1024), ty = Corner(1024), ax = Corner(4096), ay = Corner(4096)}
fun patch_spot{j:int}(p: PatchIn(j)):<> Spot

// Dock'un pencere icindeki dikdortgeni; none: kopyalanacak piksel yok.
typedef RectIn(w:int, h:int) =
    [x0,x1,y1:int | 0 <= x0; x0 < x1; x1 <= w; 0 < y1; y1 <= h] @{x0 = uint(x0), x1 = uint(x1), y1 = uint(y1)}
fun dock_rect{w,h:pos | w <= 16384; h <= 16384}(
    d: DockPhys, w: int(w), h: int(h), r: &RectIn(w, h)? >> opt(RectIn(w, h), b)
):<!wrt> #[b:bool] bool(b)
fun dock_none():<> DockPhys
// Iki boyun ortak kismi (yedek yeni boydaki dokuya tasinirken).
fun side_min{a,b:pos | a <= 16384; b <= 16384}(a: int(a), b: int(b)):<> [c:pos | c <= a; c <= b] uint(c)
