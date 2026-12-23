// src/gfx_cpu/scene_pure.sats
// SAF (`:<!wrt>`): CPU arka ucunun kare muhasebesi: tile'lar, cizim listesi, neyin yeniden birlestirilecegi ve neyin
// pencereye gonderilecegi. Kabuk (cpu_store.dats, cpu_ui.dats, surf_cpu_*/*.dats) yalniz cagirir.
staload "canvas/layer_box.sats"
staload "canvas/tile_pure.sats"
staload "canvas/dab_pure.sats"
staload "canvas/history_pure.sats"
staload "win/image_box.sats"
staload "gfx/draw_cmd.sats"
staload "gfx_cpu/px.sats"
staload "gfx_cpu/frame_pure.sats"
staload "gfx_cpu/surf_pure.sats"
staload "gfx_state.sats"

fun scene_none():<> Scene
fun ent_none():<> DrawEnt

// --- Tile'lar ---
// Dab / yama tile'in pikseline uygulanir ve bloklar kirli yazilir. Kurulmamis tile'da is yoktur. Yamanin parcasi u'dadir
// (tipte).
fun pool_dab(r: &GfxRec, t: TileIx, tx: TileCoord, ty: TileCoord, cmd: DabCmd, br: BlockRange):<!wrt> void
fun pool_patch_save{j:int}(r: &GfxRec, u: !UndoPx(j), p: PatchIn(j)):<!wrt> void
fun pool_patch_swap{j:int}(r: &GfxRec, u: !UndoPx(j), p: PatchIn(j)):<!wrt> void

// --- Kare ---
fun scene_open(r: &GfxRec, v: CanvasView):<!wrt> void
fun scene_tile(r: &GfxRec, t: TileIx, q: TileQuad):<!wrt> void
// Yeniden birlestirme: liste, gorunum ve pencere ayniysa yalniz kirli bloklar ile onceki arayuz alani; degilse butun
// pencere. Arayuz bunun ustune cizilir.
fun scene_compose(r: &GfxRec, v: UiView):<!wrt> void
fun scene_ui(r: &GfxRec, c: DrawCmd):<!wrt> void
fun scene_dock_save(r: &GfxRec, d: DockPhys):<!wrt> void
fun scene_expose(r: &GfxRec):<!wrt> void

// --- Goruntu boyutu (bellegi kabuk ister: cpu_store.dats) ---
fun scene_surf_is{w,h,n:int}(r: &GfxRec, d: ImageDim(w, h, n)):<> bool
// Eski goruntuler birakilir, yenileri yerine gecer.
fun scene_surf_put{w,h:pos | w <= IMAGE_SIDE; h <= IMAGE_SIDE}{n:pos | n <= IMAGE_N}(
    r: &GfxRec,
    d: ImageDim(w, h, n),
    frame: ImagePx(n),
    dock: ImagePx(n)
):<!wrt> void
// Yeni boyut ayrilamadi: eski goruntu kalir, tasan kisim cizilmez. Donus: ilk kez mi (bir kez bildirilir).
fun scene_surf_short(r: &GfxRec):<!wrt> bool

// Gonderilecek iki dikdortgen: yeniden birlestirilen alan ve (onun icinde degilse) arayuzun bu ya da onceki karede
// boyadigi alan. Pencerede degisen her piksel ikisinden birindedir.
fun scene_send(sc: Scene):<> @(Clip, Clip)
// Kare gonderildi (sent = false: pencere sistemi kareyi almadi; sonraki kare butun pencereyi yeniden gonderir).
fun scene_sent(r: &GfxRec, sent: bool):<!wrt> void
