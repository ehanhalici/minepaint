// src/x11/image_box.sats
// SAF VERI YUZU (etki kaniti yok): pencereye gonderilen goruntunun pikseli ve dizisi, X grafik baglaminin tutamaci.
// Goruntu 24 bit TrueColor'dir; gorsel secimi (x11/image.sats truecolor_visual) kanal maskelerini ISTER, yani XPixel
// duzeni (mavi, yesil, kirmizi, bos bayt; little-endian 0x00RRGGBB) sunucununkiyle aynidir.
typedef XPixelI(b:int, g:int, r:int) = @{xb = uchar(b), xg = uchar(g), xr = uchar(r), xx = uchar(0)}
typedef XPixel = [b,g,r:nat | b <= 255; g <= 255; r <= 255] XPixelI(b, g, r)

// Goruntu w x h pikseldir (pencere boyutu), satir 0 ust kenar, satirlar bitisiktir: (x, y) pikseli y w + x. Boy n = h w
// kanitiyla tasinir (ImageDim); en buyuk goruntu IMAGE_SIDE x IMAGE_SIDE'dir, daha buyuk pencerenin tasan kismi cizilmez.
#define IMAGE_SIDE 8192
#define IMAGE_N 67108864
typedef ImageDim(w:int,h:int,n:int) = @(MUL(h, w, n) | int(w), int(h))
vtypedef ImagePx(n:int) = arrayptr(XPixel, n)

// Pencerenin X grafik baglami (`GC`): sahipli C tutamaci (x11/visual_box.sats VisAt ile ayni desen; `assume` yok).
absvtype GcAt(l:addr) = ptr(l)
vtypedef GcBox = [l:agz] GcAt(l)
