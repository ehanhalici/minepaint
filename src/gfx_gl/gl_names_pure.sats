// src/gfx_gl/gl_names_pure.sats
// SAF (etki kaniti yok, GL cagrisi yok): GL nesne adlarinin duz degerleri ve onlar uzerindeki kararlar. Kabuk
// (gl_store.dats, gl_ui.dats) GFX_IO tutan govdede karsilastirma yapmaz (M008).
staload "canvas/history_pure.sats"

// Geri al havuzunun adlari: 4 atlas dokusu (4096x4096 RGBA8) + her birine FBO ve 1 karalama dokusu (64x64 RGBA8) +
// FBO'su. gfx_init acilista kurar; kuruluncaya dek hepsi 0'dir (GL'in "baglama yok" adi: hist_gl_none).
typedef HistGl = @{
    tex0 = uint,
    tex1 = uint,
    tex2 = uint,
    tex3 = uint,
    fbo0 = uint,
    fbo1 = uint,
    fbo2 = uint,
    fbo3 = uint,
    scratch_tex = uint,
    scratch_fbo = uint
}

fun hist_gl_none():<> HistGl
fun hist_gl_tex(g: HistGl, a: AtlasIx):<> uint
fun hist_gl_fbo(g: HistGl, a: AtlasIx):<> uint
// Ad henuz uretilmemis mi (0 gecerli bir nesne adi degildir).
fun gl_name_unset(n: uint):<> bool
