// src/gfx_cpu/gfx_state.sats
// CPU arka ucunun durum tipleri (yuz: gfx/gfx.sats Gfx, gfx/gfx_win.sats GfxWin). Yalniz gfx modulu ice alir
// (check_modules M005). Saydam datavtype: `assume` yoktur. Butun bellek gfx_new'da bir kez ayrilir.
staload "x11/image_box.sats"
staload "canvas/layer_box.sats"
staload "canvas/tile_pure.sats"
staload "canvas/history_pure.sats"
staload "gfx/draw_cmd.sats"
staload "gfx_cpu/px.sats"
staload "gfx_cpu/frame_pure.sats"
staload "gfx_cpu/raster_pure.sats"

vtypedef TilePool = arrayptr(TilePx1024, POOL_N)
vtypedef UndoPx = arrayptr(TilePixel, UNDO_N)

// Bir karede cizilen tile: tutamac ve dunya dortgeni.
typedef DrawEnt = @{t = TileIx, q = TileQuad}

// Birlestirilmis goruntunun neye ait oldugu. Goruntu (view, cizim listesi, tile pikselleri)'nin islevidir: ucu de ayni
// kaldikca pikseller yeniden hesaplanmaz.
//   seen/n_seen : goruntudeki gorunum ve liste uzunlugu; same: bu karenin gorunumu ve listesi su ana dek ayni
//   force       : pencere icerigi kayboldu ya da henuz yok (gfx_expose, ilk kare): butun pencere gonderilir
//   dmg         : bu karede yeniden birlestirilen dikdortgen; ui_old: onceki karede arayuzun boyadigi alan
typedef Scene = @{
    view = CanvasView,
    seen = CanvasView,
    n = natLte(TILE_ARR),
    n_seen = natLte(TILE_ARR),
    same = bool,
    force = bool,
    win = Clip,
    dmg = Clip,
    ui_old = Clip,
    dockr = Clip,
    pen = UiPen
}

// hold: havuzdan odunc alinan tile dizisinin yeri (scene_pure.dats: yuva ile yer degistirir; bosta kendi dizisi durur).
// slot: tile tutamacinin havuz yuvasi (~1: kurulmadi); used: kurulan tile sayisi. dirt: yuvanin son birlestirmeden beri
// degisen bloklari. ents: cizim listesi (onceki karenin listesi uzerine yazilir).
vtypedef GfxRec = @{
    tiles = TilePool,
    hold = TilePx1024,
    slot = arrayptr(SlotE, TILE_ARR),
    used = natLte(POOL_N),
    dirt = arrayptr(BlockRange, POOL_N),
    undo = UndoPx,
    ents = arrayptr(DrawEnt, TILE_ARR),
    line = LinePx,
    frame = ImagePx,
    dock = ImagePx,
    sc = Scene
}

datavtype GfxState =
    GFX_BOX of (GfxRec)

// Pencere yarisi: X grafik baglami (sahipli C tutamaci).
vtypedef GfxSurface = GcBox
