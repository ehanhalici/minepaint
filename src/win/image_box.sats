// src/win/image_box.sats
// SAF VERI YUZU (etki kaniti yok): pencereye gonderilen goruntunun pikseli ve dizisi. Goruntu 24 bit TrueColor'dir:
// WinPixel duzeni (mavi, yesil, kirmizi, bos bayt; little-endian 0x00RRGGBB) her pencere arka ucunun ISTEDIGI duzendir (X11:
// win_x11/image.sats truecolor_visual kanal maskeleri; Wayland: wl_shm XRGB8888).
typedef WinPixelI(b:int, g:int, r:int) = @{xb = uchar(b), xg = uchar(g), xr = uchar(r), xx = uchar(0)}
typedef WinPixel = [b,g,r:nat | b <= 255; g <= 255; r <= 255] WinPixelI(b, g, r)

// Goruntu w x h pikseldir (pencere boyutu), satir 0 ust kenar, satirlar bitisiktir: (x, y) pikseli y w + x. Boy n = h w
// kanitiyla tasinir (ImageDim); en buyuk goruntu IMAGE_SIDE x IMAGE_SIDE'dir, daha buyuk pencerenin tasan kismi cizilmez.
#define IMAGE_SIDE 8192
#define IMAGE_N 67108864
typedef ImageDim(w:int,h:int,n:int) = @(MUL(h, w, n) | int(w), int(h))
vtypedef ImagePx(n:int) = arrayptr(WinPixel, n)
