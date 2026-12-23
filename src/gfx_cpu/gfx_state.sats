// src/gfx_cpu/gfx_state.sats
// CPU arka ucunun durum tipleri (yuz: gfx/gfx.sats Gfx, gfx/gfx_win.sats GfxWin). Yalniz gfx modulu ice alir
// (check_modules M005). Saydam datavtype: `assume` yoktur.
//
// Bellek: gfx_new yalniz muhasebe dizilerini ayirir. Piksel bellegi gerektikce, MEM_IO ile istenir (cpu_store.dats):
// tile'lar (calisilan karenin eksik komsulari kadar yedek), geri al parcalari, pencere boyutunda goruntu.
staload "x11/image_box.sats"
staload "canvas/layer_box.sats"
staload "canvas/tile_pure.sats"
staload "canvas/history_pure.sats"
staload "gfx/draw_cmd.sats"
staload "gfx_cpu/px.sats"
staload "gfx_cpu/frame_pure.sats"
staload "gfx_cpu/raster_pure.sats"
staload "gfx_cpu/spare_pure.sats"
staload "gfx_cpu/surf_pure.sats"

// Bir karede cizilen tile: tutamac ve dunya dortgeni.
typedef DrawEnt = @{t = TileIx, q = TileQuad}

// Birlestirilmis goruntunun neye ait oldugu. Goruntu (view, cizim listesi, tile pikselleri)'nin islevidir: ucu de ayni
// kaldikca pikseller yeniden hesaplanmaz.
//   seen/n_seen : goruntudeki gorunum ve liste uzunlugu; same: bu karenin gorunumu ve listesi su ana dek ayni
//   force       : pencere icerigi kayboldu ya da henuz yok (gfx_expose, ilk kare): butun pencere gonderilir
//   short       : pencere boyutunda goruntu ayrilamadi ve bildirildi (eski boyutla cizilir; her kare yeniden denenir)
//   dmg         : bu karede yeniden birlestirilen dikdortgen; ui_old: onceki karede arayuzun boyadigi alan
typedef Scene = @{
    view = CanvasView,
    seen = CanvasView,
    n = natLte(TILE_ARR),
    n_seen = natLte(TILE_ARR),
    same = bool,
    force = bool,
    short = bool,
    win = Clip,
    dmg = Clip,
    ui_old = Clip,
    dockr = Clip,
    pen = UiPen
}

// tiles: tile tutamacinin pikselleri (NULL: kurulmadi). spare: ayrilmis bos tile'lar. dirt: tile'in son birlestirmeden
// beri degisen bloklari. ents: cizim listesi (onceki karenin listesi uzerine yazilir). surf: goruntu ve dock yedegi.
vtypedef GfxRec = @{
    tiles = arrayptr(TileCell, TILE_ARR),
    spare = SpareAny,
    dirt = arrayptr(BlockRange, TILE_ARR),
    ents = arrayptr(DrawEnt, TILE_ARR),
    line = LinePx,
    surf = Surf,
    sc = Scene
}

datavtype GfxState =
    GFX_BOX of (GfxRec)

// Geri al pikselleri: tam j parca; parca c, yama yuvalari [256 c, 256 c + 256).
vtypedef UndoPx(j:int) = Tiles(UNDO_CHUNKS, j)

// Pencere yarisi: X grafik baglami (sahipli C tutamaci).
vtypedef GfxSurface = GcBox
