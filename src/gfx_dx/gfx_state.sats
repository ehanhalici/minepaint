// src/gfx_dx/gfx_state.sats
// Direct3D 11 arka ucunun durum tipleri (yuz: gfx/gfx.sats Gfx, gfx/gfx_win.sats GfxWin). Yalniz gfx modulu ice alir
// (check_modules M005). Saydam datavtype: `assume` yoktur.
//
// Aygit, baglam ve takas zinciri TEK sahiplidir: yuzey (surf_dx_win32) onlari acar, gfx_win_attach cizim durumuna TASIR,
// gfx_free birakir. Baglanmamis durum GPU_NONE'dur ve her cizim cagrisi orada hicbir sey yapmadan doner. Aygitin bagli nesne
// sayisi kurucunun tipindedir: birakma yolu her nesneyi tam bir kez birakmadan derlenmez.
staload "canvas/layer_box.sats"
staload "gfx/draw_cmd.sats"
staload "gfx_dx/d3d.sats"
staload "gfx_dx/mix_pure.sats"
staload "gfx_dx/vert_pure.sats"
staload "gfx_dx/fate_pure.sats"
staload "gfx_dx/tiles.sats"

// b'ler 0/1: 0 ise o nesne kurulamadi. Kurulum hepsini dener, sonra tek kosulla bakar; calisan aygitta hepsi 1'dir.
vtypedef ShadersAt(d:addr, a:int, b:int, c:int, e:int) = @{
    vertex = Slot(d, DkVs, a), flat = Slot(d, DkPs, b), textured = Slot(d, DkPs, c), layout = Slot(d, DkLayout, e)
}
// smooth: dogrusal suzme (tile), sharp: en yakin texel (dock yedegi).
vtypedef StatesAt(d:addr, a:int, b:int, c:int) = @{
    raster = Slot(d, DkRaster, a), smooth = Slot(d, DkSampler, b), sharp = Slot(d, DkSampler, c)
}
vtypedef MixesAt(d:addr, a:int, b:int, c:int, e:int) = @{
    over = Slot(d, DkBlend(MIX_OVER), a), erase = Slot(d, DkBlend(MIX_ERASE), b), onto = Slot(d, DkBlend(MIX_ONTO), c),
    straight = Slot(d, DkBlend(MIX_STRAIGHT), e)
}
// Geri al havuzu: 4 atlas (4096 x 4096: her biri 4096 yama) ve takasin karalama dokusu; OpenGL ile ayni bellek (256 MB).
// Acilista kurulur: gfx/gfx.sats gfx_undo_new ve gfx_undo_fit cizim durumunu almaz, doku kosarken istenemez.
#define ATLAS_SIDE 4096
#define PATCH_SIDE 64
vtypedef PoolAt(d:addr, a:int, b:int, c:int, e:int, f:int) = @{
    at0 = Slot(d, DkTex(ATLAS_SIDE, ATLAS_SIDE), a), at1 = Slot(d, DkTex(ATLAS_SIDE, ATLAS_SIDE), b),
    at2 = Slot(d, DkTex(ATLAS_SIDE, ATLAS_SIDE), c), at3 = Slot(d, DkTex(ATLAS_SIDE, ATLAS_SIDE), e),
    scratch = Slot(d, DkTex(PATCH_SIDE, PATCH_SIDE), f)
}
// Pencere boyundaki nesneler: arka tampon, gorunumu, dock yedegi ve okuma gorunumu.
vtypedef BackAt2(d:addr, s:addr, w:int, h:int, a:int, b:int) = @{back = BackSlot(s, w, h, a), view = ViewSlot(d, s, b)}
vtypedef DockAt(d:addr, w:int, h:int, a:int, b:int) = @{tex = Slot(d, DkTex(w, h), a), srv = Slot(d, DkSrv, b)}

vtypedef Shaders(d:addr) = ShadersAt(d, 1, 1, 1, 1)
vtypedef States(d:addr) = StatesAt(d, 1, 1, 1)
vtypedef Mixes(d:addr) = MixesAt(d, 1, 1, 1, 1)
vtypedef Pool(d:addr) = PoolAt(d, 1, 1, 1, 1, 1)
// u: halkada son yenilemeden beri yazilmis kose.
vtypedef RingBox(d:addr, u:int) = @{used = int(u), x = Com(d, DkRing(u), 1)}

// Baglam, zincir, golgelendirici, durum, karisim, halka ve havuz: hep vardir.
#define FIXED_N 19
datavtype GpuSlot =
    | GPU_NONE of ()
    | {d,c,s:agz}{k:nat | k <= TILE_ARR}{u:nat | u <= RING_N}{t:int}{w,h:pos | w <= SIDE_MAX; h <= SIDE_MAX}
      {a,b,e,f:nat | a <= 1; b <= 1; e <= 1; f <= 1} GPU_ON of (
        dev_v(d, FIXED_N + 3 * k + b + e + f), ctx_v(c, d, 0, t), chain_v(s, d, a + b, w, h) |
        ptr(d), ptr(c), ptr(s), Shaders(d), States(d), Mixes(d), Pool(d), RingBox(d, u), TileSet(d, k),
        int(w), int(h), BackAt2(d, s, w, h, a, b), DockAt(d, w, h, e, f)
    )

// marks: tile tutamaci -> yigindaki yeri. verts, n: cizilmeyi bekleyen koseler. pen: arayuz yorumlayicisi. view: tuval
// gecisinin gorunumu. dock: yedegin alindigi dikdortgen. port: gecisin gorunum penceresi.
vtypedef GfxRec = @{
    gpu = GpuSlot,
    marks = TileMap,
    verts = Verts,
    n = [n:nat | n <= BATCH_N - CMD_VERTS] int(n),
    pen = UiPen,
    port = PortF,
    dock = DockPhys,
    health = Health
}

datavtype GfxState =
    GFX_BOX of (GfxRec)

// Geri al havuzu: butun parcalar acilista kurulan dort atlastadir (Pool), yani sayi hep UNDO_CHUNKS'tir (tek kurucu; bellek
// ayirmaz).
datavtype UndoPx(int) = UNDO_DX(UNDO_CHUNKS)
