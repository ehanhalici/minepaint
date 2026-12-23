// src/gfx_cpu/mem.sats
// CPU arka ucunun C siniri: sifirli bellek. Baska baglama yoktur.
staload "sys/mem_io.sats"
staload "win/image_box.sats"
staload "gfx_cpu/px.sats"

// calloc (ATS libc ayiricisi: NULL'da mesaj + exit(1), obur baslangic tahsisleriyle ayni sozlesme): yalniz acilista, pencere
// calismaya baslamadan. C standardi butun baytlari sifirlar; sifir baytlar TilePixelI(0, 0, 0, 0)'dir (dort indeksli bayt,
// dolgu yok), yani dizinin her ogesi gecerli saydam bir pikseldir (goruntude siyah WinPixelI(0, 0, 0)). Oge boyutu ikinci
// argumanda tipte sizeof'tur. arrayptr_free ile birakilir.
fun tile_px_calloc{n:pos}(n: size_t(n), sz: sizeof_t(TilePixel)):<!wrt> [l:agz] arrayptr(TilePixel, l, n) = "mac#atsruntime_calloc_libc_exn"
fun image_px_calloc{n:pos}(n: size_t(n), sz: sizeof_t(WinPixel)):<!wrt> [l:agz] arrayptr(WinPixel, l, n) = "mac#atsruntime_calloc_libc_exn"

// Bos tile yerleri dizisi (gfx_new: bir kez): sifir baytli isaretci NULL'dur (POSIX), yani her yer sifir ogeli bos dizidir
// (px.sats TileCell'in NULL kolu).
fun cells_calloc{n:pos}(n: size_t(n), sz: sizeof_t(TileCell)):<!wrt> arrayptr(TileCell, n) = "mac#atsruntime_calloc_libc_exn"

// Kosarken istenen bellek: calloc(3)'un kendisi, MEM_IO ile. Donus NULL olabilir ve bu TIPTEDIR: adres NULL degilse dizi n
// ogelidir, NULL ise SIFIR ogelidir (sys/mem_io.sats MemGot). Sifir ogeli dizide hicbir indeks gecerli degildir: sonuc px_here ile
// denetlenmeden kullanilamaz (tests/negative/mem_unchecked.dats). arrayptr_free NULL'da islemsizdir (free(3)).
fun tile_px_try{n:pos}(
    mio: !MEM_IO | n: size_t(n), sz: sizeof_t(TilePixel)
):<!exn,!ref,!wrt> MemGot(TilePixel, n) = "mac#calloc"
fun image_px_try{n:pos}(
    mio: !MEM_IO | n: size_t(n), sz: sizeof_t(WinPixel)
):<!exn,!ref,!wrt> MemGot(WinPixel, n) = "mac#calloc"
