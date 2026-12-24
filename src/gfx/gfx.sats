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
staload "sys/mem_io.sats"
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
// Geri al yamalarinin pikselleri: tam j parca (canvas/layer_box.sats CHUNK_PATCHES yama). Defterle birlikte
// canvas/past.sats kutusunda durur.
vtypedef GfxUndo(j:int) = UndoPx(j)

// Bellek: gfx_new muhasebeyi bir kez ayirir. Piksel bellegi kosarken istenebilir ve isteyen her islev MEM_IO'yu odunc
// alir (T006 tablosu); MEM_IO'suz islev (cizim, arayuz, geri al / yinele) bellek isteyemez. Istek basarisizsa sonuc
// donus degerindedir ve arka ucun durumu degismemistir. gfx_init yuzey acikken bir kez calisir (GL: geri al havuzu). Kapanista gfx_free: yuzey artik yoktur, cizim cagrisi yapilmaz.
fun gfx_new():<!wrt> Gfx = "ext#gfx_new"
fun gfx_init(gio: !GFX_IO | g: !Gfx):<!exn,!ref,!wrt> void = "ext#gfx_init"
fun gfx_free(g: Gfx):<!wrt> void = "ext#gfx_free"

// --- Tile'lar (1024 x 1024 piksel, on-carpilmis: TILE_ENC) ---
// Elde en az n bos tile bulundurulur (canvas/layer.dats layer_focus: odagin halkasindaki eksik tile'lar). Donus false:
// bellek yetmedi. GL arka ucunda tile'lar GPU'dadir, yedek tutulmaz: hep true.
fun gfx_tile_reserve(mio: !MEM_IO, gio: !GFX_IO | n: RingCount, g: !Gfx):<!exn,!ref,!wrt> bool = "ext#gfx_tile_reserve"
// Tile t'nin saydam pikselleri kurulur (canvas/layer.dats create_tile: tile basina bir kez, ilk cizimden once). need:
// elde olmasi gereken bos tile sayisi, bu tile dahil (canvas/tile_pure.sats ring_need); eksigi istenir. Donus false:
// bellek yetmedi, tile kurulmadi ve yedek eksilmedi (canvas onu "katman dolu" gibi reddeder).
fun gfx_tile_create(
    mio: !MEM_IO, gio: !GFX_IO | t: TileIx,
    need: TileNeed,
    g: !Gfx
):<!exn,!ref,!wrt> bool = "ext#gfx_tile_create"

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
// Ilk parca acilista kurulur.
fun gfx_undo_new():<!wrt> [j:int | 1 <= j; j <= UNDO_CHUNKS] GfxUndo(j) = "ext#gfx_undo_new"
fun gfx_undo_free{j:nat | j <= UNDO_CHUNKS}(u: GfxUndo(j)):<!wrt> void = "ext#gfx_undo_free"
// Havuz n parcaya tamamlanir. Donus TIPTE parca sayisina baglidir: true ise n parca elde demektir; false ise bellek yetmedi.
fun gfx_undo_fit{j:int}{n:nat | n <= UNDO_CHUNKS}(
    mio: !MEM_IO, gio: !GFX_IO | u: !GfxUndo(j) >> GfxUndo(i),
    n: int(n)
):<!exn,!ref,!wrt> #[i:int | j <= i; i <= UNDO_CHUNKS] bool(i >= n) = "ext#gfx_undo_fit"
// Tile blogunun once-goruntusu atlas yuvasina kopyalanir. Yuvanin parcasi havuzdadir (tipte).
fun gfx_patch_save{j:int}(
    gio: !GFX_IO | p: PatchIn(j),
    u: !GfxUndo(j),
    g: !Gfx
):<!exn,!ref,!wrt> void = "ext#gfx_patch_save"
// Tile blogu ile atlas yuvasi yer degistirir (kendi tersidir: geri al ve yinele ayni islem).
fun gfx_patch_swap{j:int}(
    gio: !GFX_IO | p: PatchIn(j),
    u: !GfxUndo(j),
    g: !Gfx
):<!exn,!ref,!wrt> void = "ext#gfx_patch_swap"

// --- Pencere boyutu ---
// Goruntu pencere boyutuna getirilir (kare basinda; boyut ayniysa is yoktur). SurfaceShort: yeni boyutun bellegi yok, eski
// goruntu kalir ve tasan kisim cizilmez (bir kez bildirilir; SurfaceStillShort: hala oyle). GL'de hep SurfaceReady.
// SurfaceLost: ekran karti aygiti gitti (surucu guncellendi, coktu ya da sifirlandi): butun goruntuler kayip, geri gelmez; arka uc
// bir kez loglar, cizim cagrilari etkisizdir, cagiran duzenli kapanir (window/step_pure.sats app_surface). Yalniz Direct3D.
datatype SurfaceFate =
    | SurfaceReady
    | SurfaceShort
    | SurfaceStillShort
    | SurfaceLost
fun gfx_resize(mio: !MEM_IO, gio: !GFX_IO | w: int, h: int, g: !Gfx):<!exn,!ref,!wrt> SurfaceFate = "ext#gfx_resize"

// --- Tuval gecisi ---
// Bolgeyi arkaplanla temizler ve kamerayi kurar; end kurulumu geri alir. Aradaki her sey bu gorunume cizilir.
fun gfx_canvas_begin(gio: !GFX_IO | v: CanvasView, g: !Gfx):<!exn,!ref,!wrt> void = "ext#gfx_canvas_begin"
fun gfx_canvas_end(gio: !GFX_IO | g: !Gfx):<!exn,!ref,!wrt> void = "ext#gfx_canvas_end"
// Tile'lari bolgeye birlestirme. Denklem tipte tile kodlamasindan (TILE_ENC, on-carpilmis) okur: kaynak kodlamasi baska
// olan denklem (or. duz alfa) verilemez (tests/negative/blend_straight_on_premul_tile.dats). Hedef penceredir (ENC_OPAQUE).
fun gfx_tiles_begin(
    gio: !GFX_IO | eq: BlendEq(TILE_ENC, ENC_OPAQUE),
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
fun gfx_ui_begin(gio: !GFX_IO | v: UiView, g: !Gfx):<!exn,!ref,!wrt> void = "ext#gfx_ui_begin"
fun gfx_ui_cmd(gio: !GFX_IO | c: DrawCmd, g: !Gfx):<!exn,!ref,!wrt> void = "ext#gfx_ui_cmd"
// Yeni cizilen dock'un fiziksel dikdortgenini onbellege kopyalar (CmdTexOn sonraki karelerde ondan cizer).
fun gfx_dock_capture(gio: !GFX_IO | d: DockPhys, g: !Gfx):<!exn,!ref,!wrt> void = "ext#gfx_dock_capture"
// Pencerenin icerigi kayboldu (X Expose): sonraki kare butun pencereyi gonderir.
fun gfx_expose(gio: !GFX_IO | g: !Gfx):<!exn,!ref,!wrt> void = "ext#gfx_expose"
