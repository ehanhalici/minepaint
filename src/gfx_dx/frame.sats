// src/gfx_dx/frame.sats
// Kareyi bitirme: yuzeyin (surf_dx_win32) cizim durumundan istedigi iki is.
staload "gfx/gfx.sats"
staload "gfx_state.sats"

// Biriken arayuz koseleri arka tampona cizilir.
fun frame_flush(gio: !GFX_IO | r: &GfxRec >> _):<!exn,!ref,!wrt> void
// Kare sunulur. Aygit gittiyse saglik kaydina yazilir (gfx_win_fit bir kez loglar).
fun frame_present(gio: !GFX_IO | r: &GfxRec >> _):<!exn,!ref,!wrt> void
