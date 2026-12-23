// CPU arka ucu: kosarken istenen bellegin sonucu NULL olabilir; denetlenmeden okunamaz (sys/mem_io.sats MemGot: NULL kolunda dizi
// sifir ogelidir, hicbir indeks gecerli degildir).
// modul: gfx
// beklenen: unsolved constraint: .*S2Ecst\(<\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/mem_io.sats"
staload "gfx_cpu/px.sats"
staload "gfx_cpu/mem.sats"

fn bad(mio: !MEM_IO |):<!exn,!ref,!wrt> void = let
    val a = tile_px_try(mio | i2sz(TILE_N), sizeof<TilePixel>)
    val p = arrayptr_get_at(a, 0)
in
    arrayptr_free(a)
end
