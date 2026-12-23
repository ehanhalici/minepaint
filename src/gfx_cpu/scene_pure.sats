// src/gfx_cpu/scene_pure.sats
// SAF (`:<!wrt>`): CPU arka ucunun kare muhasebesi: tile havuzu, cizim listesi, neyin yeniden birlestirilecegi ve neyin
// pencereye gonderilecegi. Kabuk (cpu_store.dats, cpu_ui.dats, cpu_win.dats) yalniz cagirir.
staload "canvas/layer_box.sats"
staload "canvas/tile_pure.sats"
staload "canvas/dab_pure.sats"
staload "canvas/history_pure.sats"
staload "x11/image_box.sats"
staload "gfx/draw_cmd.sats"
staload "gfx_cpu/px.sats"
staload "gfx_cpu/frame_pure.sats"
staload "gfx_state.sats"

fun scene_none():<> Scene
fun ent_none():<> DrawEnt

// --- Tile havuzu ---
// Bos yuva varsa tile'a verilir (yuvanin pikselleri calloc'tan beri dokunulmamistir: saydam); havuz doluysa false.
fun pool_claim(r: &GfxRec, t: TileIx):<!wrt> bool
// Dab / yama tile'in pikseline uygulanir ve bloklar kirli yazilir. Kurulmamis tile'da is yoktur.
fun pool_dab(r: &GfxRec, t: TileIx, tx: TileCoord, ty: TileCoord, cmd: DabCmd, br: BlockRange):<!wrt> void
fun pool_patch_save(r: &GfxRec, p: PatchInfo):<!wrt> void
fun pool_patch_swap(r: &GfxRec, p: PatchInfo):<!wrt> void

// --- Kare ---
fun scene_open(r: &GfxRec, v: CanvasView):<!wrt> void
fun scene_tile(r: &GfxRec, t: TileIx, q: TileQuad):<!wrt> void
// Yeniden birlestirme: liste, gorunum ve pencere ayniysa yalniz kirli bloklar ile onceki arayuz alani; degilse butun
// pencere. Arayuz bunun ustune cizilir.
fun scene_compose(r: &GfxRec, v: UiView):<!wrt> void
fun scene_ui(r: &GfxRec, c: DrawCmd):<!wrt> void
fun scene_dock_save(r: &GfxRec, d: DockPhys):<!wrt> void
fun scene_expose(r: &GfxRec):<!wrt> void

// Gonderilecek iki dikdortgen: yeniden birlestirilen alan ve (onun icinde degilse) arayuzun bu ya da onceki karede
// boyadigi alan. Pencerede degisen her piksel ikisinden birindedir.
fun scene_send(sc: Scene):<> @(Clip, Clip)
// Kare gonderildi (sent = false: Xlib beklenmeyen deger verdi; sonraki kare butun pencereyi yeniden gonderir).
fun scene_sent(r: &GfxRec, sent: bool):<!wrt> void
