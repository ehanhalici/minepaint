// src/gfx_cpu/mem.sats
// CPU arka ucunun C siniri: sifirli bellek. Baska baglama yoktur.
staload "x11/image_box.sats"
staload "gfx_cpu/px.sats"

// calloc (ATS libc ayiricisi: NULL'da mesaj + exit(1), obur tahsislerle ayni sozlesme). C standardi butun baytlari sifirlar;
// sifir baytlar TilePixelI(0, 0, 0, 0)'dir (dort indeksli bayt, dolgu yok), yani dizinin her ogesi gecerli saydam bir
// pikseldir. Oge boyutu ikinci argumanda tipte sizeof'tur. arrayptr_free ile birakilir.
fun tile_px_calloc{n:pos}(n: size_t(n), sz: sizeof_t(TilePixel)):<!wrt> arrayptr(TilePixel, n) = "mac#atsruntime_calloc_libc_exn"

// Goruntu dizisi: ayni ayirici; sifir baytlar siyah XPixelI(0, 0, 0)'dir.
fun image_px_calloc{n:pos}(n: size_t(n), sz: sizeof_t(XPixel)):<!wrt> arrayptr(XPixel, n) = "mac#atsruntime_calloc_libc_exn"
