// src/gfx/gfx.sats
// CIZIM ARA KATMANI: canvas, ui ve window yalniz bu yuzu (ve gfx/gfx_win.sats, gfx/draw_cmd.sats) bilir; hicbir grafik
// API'sinin adi bu yuzden disari cikmaz. Gerceklemesi derleme zamaninda secilir (MINEPAINT_BACKEND): src/gfx_gl (OpenGL)
// ya da src/gfx_cpu (saf ATS + XPutImage); oteki dizin derlenmez. Calisma zamaninda dal ya da dolayli cagri yoktur.
//
// Kanit: her cizim islevi GFX_IO'yu ODUNC alir. GFX_IO yalniz cizim yuzeyi acikken vardir (window/window.dats
// gfx_start uretir, gfx_stop tuketir); saf islevlerin imzasinda yoktur. Kanitlar derlemede silinir.
//
// Komutlar tek tek islenir, biriktirilmez: bir harekette 65536 dab olabilir ve bir tampon sicak yola kopya eklerdi.
staload "sys/capability.sats"
staload "sys/units.sats"
staload "sys/nzfloat.sats"
staload "sys/screen_px.sats"
staload "canvas/layer_box.sats"
staload "canvas/tile_pure.sats"
staload "canvas/dab_pure.sats"
staload "canvas/history_pure.sats"
staload "gfx/draw_cmd.sats"
staload "gfx_state.sats"

stadef GFX_IO = WIN_IO(1)

// Arka ucun dogrusal durumu (tile pikselleri ya da GL adlari, geri al havuzu, dock onbellegi). Temsili arka ucun
// gfx_state.sats'indadir (saydam datavtype; `-IATS src/gfx_<arka uc>` ile bulunur) ve onu yalniz gfx modulu ice alir
// (check_modules M005). Dunya kutusu (window/events.dats World) tutar, cizen islevler `!Gfx` odunc alir.
vtypedef Gfx = GfxState

// gfx_new BUTUN bellegi bir kez ayirir (kare adiminda tahsis yoktur: T006); gfx_init yuzey acikken bir kez calisir
// (geri al havuzu). Kapanista gfx_free: yuzey artik yoktur, cizim cagrisi yapilmaz.
fun gfx_new():<!wrt> Gfx = "ext#gfx_new"
fun gfx_init(gio: !GFX_IO | g: !Gfx):<!exn,!ref,!wrt> void = "ext#gfx_init"
fun gfx_free(g: Gfx):<!wrt> void = "ext#gfx_free"

// --- Tile'lar (1024 x 1024 piksel, on-carpilmis: TILE_ENC) ---
// Tile t'nin saydam pikselleri kurulur (canvas/layer.dats create_tile: tile basina bir kez, ilk cizimden once).
fun gfx_tile_create(gio: !GFX_IO | t: TileIx, g: !Gfx):<!exn,!ref,!wrt> void = "ext#gfx_tile_create"

// Dab komutunu tile t'ye (dunya konumu tx, ty) basar. br dab'in bu tile'da yazabilecegi bloklardir (history_pure.sats
// dab_blocks) ve geri al gecmisine ONCEDEN kaydedilmistir: arka uc bu bloklarin disina yazamaz.
fun gfx_dab(
    gio: !GFX_IO | t: TileIx,
    tx: TileCoord,
    ty: TileCoord,
    cmd: DabCmd,
    br: BlockRange,
    g: !Gfx
):<!exn,!ref,!wrt> void = "ext#gfx_dab"

// --- Geri al gecmisi: 64x64 bloklar ---
// Tile blogunun once-goruntusu atlas yuvasina kopyalanir.
fun gfx_patch_save(gio: !GFX_IO | p: PatchInfo, g: !Gfx):<!exn,!ref,!wrt> void = "ext#gfx_patch_save"
// Tile blogu ile atlas yuvasi yer degistirir (kendi tersidir: geri al ve yinele ayni islem).
fun gfx_patch_swap(gio: !GFX_IO | p: PatchInfo, g: !Gfx):<!exn,!ref,!wrt> void = "ext#gfx_patch_swap"

// --- Tuval gecisi ---
// Pencerenin [vx, vx + w) x [0, h) bolgesi, kamera (dunya -> bolge: s = cam + zoom * d) ve arkaplan rengi.
typedef CanvasView = @{
    vx = ScreenExtent,
    w = ScreenExtent,
    h = ScreenExtent,
    cam_x = float,
    cam_y = float,
    zoom = PosF,
    bg_r = float,
    bg_g = float,
    bg_b = float
}

// Bolgeyi arkaplanla temizler ve kamerayi kurar; end kurulumu geri alir. Aradaki her sey bu gorunume cizilir.
fun gfx_canvas_begin(gio: !GFX_IO | v: CanvasView, g: !Gfx):<!exn,!ref,!wrt> void = "ext#gfx_canvas_begin"
fun gfx_canvas_end(gio: !GFX_IO | g: !Gfx):<!exn,!ref,!wrt> void = "ext#gfx_canvas_end"
// Tile'lari bolgeye birlestirme. Denklem tipte tile kodlamasindan (TILE_ENC, on-carpilmis) okur: kaynak kodlamasi baska
// olan denklem (or. duz alfa) verilemez (tests/negative/blend_straight_on_premul_tile.dats).
fun gfx_tiles_begin{d:int}(
    gio: !GFX_IO | eq: BlendEq(TILE_ENC, d),
    g: !Gfx
):<!exn,!ref,!wrt> void = "ext#gfx_tiles_begin"
fun gfx_tile_draw(
    gio: !GFX_IO | t: TileIx,
    q: TileQuad,
    v: CanvasView,
    g: !Gfx
):<!exn,!ref,!wrt> void = "ext#gfx_tile_draw"
fun gfx_tiles_end(gio: !GFX_IO | g: !Gfx):<!exn,!ref,!wrt> void = "ext#gfx_tiles_end"

// --- Arayuz gecisi ---
// Pencere (w x h fiziksel piksel), mantiksal izdusum (ortografi genisligi/yuksekligi) ve arayuz olcegi (q / 4).
typedef UiView = @{
    w = int,
    h = int,
    ortho_w = double,
    ortho_h = double,
    scale = float
}

fun gfx_ui_begin(gio: !GFX_IO | v: UiView, g: !Gfx):<!exn,!ref,!wrt> void = "ext#gfx_ui_begin"
fun gfx_ui_cmd(gio: !GFX_IO | c: DrawCmd, g: !Gfx):<!exn,!ref,!wrt> void = "ext#gfx_ui_cmd"
// Yeni cizilen dock'un fiziksel dikdortgenini onbellege kopyalar (CmdTexOn sonraki karelerde ondan cizer).
fun gfx_dock_capture(gio: !GFX_IO | d: DockPhys, g: !Gfx):<!exn,!ref,!wrt> void = "ext#gfx_dock_capture"
