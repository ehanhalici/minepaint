// src/gfx_gl/gfx_state.sats
// OpenGL arka ucunun durum tipleri (yuz: gfx/gfx.sats Gfx, gfx/gfx_win.sats GfxWin). Yalniz gfx modulu ice alir
// (check_modules M005). Saydam datavtype: `assume` yoktur.
staload "canvas/layer_box.sats"
staload "gfx_gl/glctx_box.sats"
staload "gfx_gl/gl_names_pure.sats"

// tex/fbo: tile tutamacinin dokusu ve FBO'su (0 = henuz kurulmadi; gfx_tile_create yazar). hist: geri al havuzunun
// adlari (gfx_init'e dek hist_gl_none). dock_tex: dock onbellek dokusu (0 = henuz yok). Adlar GL baglaminin omru boyunca
// gecerlidir; baglamla birlikte giderler.
vtypedef GfxRec = @{
    tex = arrayptr(uint, TILE_ARR),
    fbo = arrayptr(uint, TILE_ARR),
    hist = HistGl,
    dock_tex = uint
}

datavtype GfxState =
    GFX_BOX of (GfxRec)

// Geri al havuzu: butun parcalar gfx_init'te kurulan dort atlastadir (GfxRec.hist), yani sayi hep UNDO_CHUNKS'tir (tek
// kurucu; bellek ayirmaz).
datavtype UndoPx(int) = UNDO_GL(UNDO_CHUNKS)

// Pencere yarisi: GLX baglaminin kendisi (sahipli C tutamaci).
vtypedef GfxSurface = GlCtx
