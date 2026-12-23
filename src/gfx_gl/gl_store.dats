// src/gfx_gl/gl_store.dats
// OpenGL arka ucunun tile/dab/geri al kabugu (yuz: gfx/gfx.sats). Tile pikselleri 1024x1024 dokulardadir (her birine FBO),
// dab iki ucgen yelpazesidir, geri al bloklari GPU'da kopyalanir. Karar ve hesap saftir (canvas/dab_pure, tile_pure,
// history_pure); burada yalniz GL cagrilari siralanir (M008: aritmetik yok).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/units.sats"
staload "sys/nzfloat.sats"
staload "canvas/layer_box.sats"
staload "canvas/tile_pure.sats"
staload "canvas/dab_pure.sats"
staload "canvas/view_pure.sats"
staload "canvas/history_pure.sats"
staload "gfx/draw_cmd.sats"
staload "gfx/gfx.sats"
staload "gfx_state.sats"
staload "gfx_gl/gl_io.sats"
staload "gfx_gl/gl_names_pure.sats"

implement gfx_new() =
    GFX_BOX(@{
        tex = arrayptr_make_elt<uint>(i2sz(TILE_ARR), 0u),
        fbo = arrayptr_make_elt<uint>(i2sz(TILE_ARR), 0u),
        hist = hist_gl_none(),
        dock_tex = 0u
    })

// Yalniz ATS bellegi birakilir: GL dokulari/FBO'lari baglamla birlikte (gfx_win_close, glXDestroyContext) gider.
implement gfx_free(g) = let
    val+ ~GFX_BOX(gs) = g
    val () = arrayptr_free(gs.tex)
in
    arrayptr_free(gs.fbo)
end

// --- Dokular ---
// Bos dokuyu (size x size RGBA8, veri yok) kurar; doku bagli kalir (cagiran FBO'yu kurar ve baglamayi birakir).
fn make_texture(gio: !GFX_IO | size: int):<!exn,!ref,!wrt> uint = let
    val tex_id = gl_gen_texture(gio | )
    val () = glBindTexture(gio | GL_TEXTURE_2D, tex_id)
    val () = glTexImage2D(
        gio | GL_TEXTURE_2D,
        0,
        GL_RGBA,
        size,
        size,
        0,
        GL_RGBA,
        GL_UNSIGNED_BYTE,
        the_null_ptr
    )
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR)
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR)
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE)
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE)
in
    tex_id
end

// Dokuya bagli FBO'yu kurar; FBO bagli kalir.
fn make_fbo(gio: !GFX_IO | tex_id: uint):<!exn,!ref,!wrt> uint = let
    val fbo_id = gl_gen_framebuffer(gio | )
    val () = glBindFramebuffer(gio | GL_FRAMEBUFFER, fbo_id)
    val () =
        glFramebufferTexture2D(gio | GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, tex_id, 0)
in
    fbo_id
end

fn unbind_all(gio: !GFX_IO | ):<!exn,!ref,!wrt> void = let
    val () = glBindFramebuffer(gio | GL_FRAMEBUFFER, 0u)
in
    glBindTexture(gio | GL_TEXTURE_2D, 0u)
end

// Tile'lar GPU'dadir: yedek tutulmaz, geri al havuzu acilista kuruludur (gfx_init), goruntu boyutu pencere yuzeyinindir.
implement gfx_tile_reserve(mio, gio | n, g) = true

implement gfx_undo_new() = UNDO_GL()

implement gfx_undo_free(u) = let
    val+ ~UNDO_GL() = u
in
    ()
end

implement gfx_undo_fit(mio, gio | u, n) = let
    val+ UNDO_GL() = u
in
    true
end

implement gfx_resize(mio, gio | w, h, g) = SurfaceReady()

implement gfx_tile_create(mio, gio | t, need, g) = let
    val+ @GFX_BOX(gs) = g
    val tex_id = make_texture(gio | 1024)
    val fbo_id = make_fbo(gio | tex_id)
    val () = glClearColor(gio | 0.0f, 0.0f, 0.0f, 0.0f)
    val () = glClear(gio | GL_COLOR_BUFFER_BIT)
    val () = unbind_all(gio | )
    val () = arrayptr_set_at(gs.tex, t, tex_id)
    val () = arrayptr_set_at(gs.fbo, t, fbo_id)
    prval () = fold@(g)
in
    true
end

// Havuz dokulari okunmadan once yazilir (atlas yuvasi ClaimSlot kopyasiyla, karalama dokusu takasin ilk adimiyla), bu
// yuzden temizlenmez.
fn make_pool_texture(gio: !GFX_IO | size: int):<!exn,!ref,!wrt> @(uint, uint) = let
    val tex_id = make_texture(gio | size)
    val fbo_id = make_fbo(gio | tex_id)
    val () = unbind_all(gio | )
in
    @(tex_id, fbo_id)
end

// 4 atlas (4096x4096: 4096 yama) sirayla, sonra karalama (64x64).
fn make_history(gio: !GFX_IO | ):<!exn,!ref,!wrt> HistGl = let
    val @(t0, f0) = make_pool_texture(gio | 4096)
    val @(t1, f1) = make_pool_texture(gio | 4096)
    val @(t2, f2) = make_pool_texture(gio | 4096)
    val @(t3, f3) = make_pool_texture(gio | 4096)
    val @(st, sf) = make_pool_texture(gio | 64)
in
    @{
        tex0 = t0,
        tex1 = t1,
        tex2 = t2,
        tex3 = t3,
        fbo0 = f0,
        fbo1 = f1,
        fbo2 = f2,
        fbo3 = f3,
        scratch_tex = st,
        scratch_fbo = sf
    }
end

implement gfx_init(gio | g) = let
    val+ @GFX_BOX(gs) = g
    val () = gs.hist := make_history(gio | )
    prval () = fold@(g)
in
    ()
end

// --- Karisim ---
// Karisim denkleminin GL carpanlari (kaynak, hedef): kurucu basina tek cift. Tile ve dab karisiminin tek yolu budur:
// check_rules G35 ham glBlendFunc'u yalniz burada ve arayuz yorumlayicisinda (gl_ui.dats) kabul eder.
fn blend_factors{s,d:int}(eq: BlendEq(s, d)):<> @(int, int) =
    case+ eq of
    | BlendPremulOver() => @(GL_ONE, GL_ONE_MINUS_SRC_ALPHA)
    | BlendEraseScale() => @(GL_ZERO, GL_ONE_MINUS_SRC_ALPHA)
    | BlendPremulOnto() => @(GL_ONE, GL_ONE_MINUS_SRC_ALPHA)
    | BlendStraightOnto() => @(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA)

fn gl_blend{s,d:int}(gio: !GFX_IO | eq: BlendEq(s, d)):<!exn,!ref,!wrt> void = let
    val @(sf, df) = blend_factors(eq)
in
    glBlendFunc(gio | sf, df)
end

// Denklem tipte on-carpilmis kaynaktan (yelpaze rengi PremulRgba) on-carpilmis tile'a (TILE_ENC); kurucusu saf
// dab_blend'den (silgi BlendEraseScale, boya BlendPremulOver). Duz alfa denklemi buraya verilemez.
fn setup_blend(gio: !GFX_IO | eq: BlendEq(ENC_PREMUL, TILE_ENC)):<!exn,!ref,!wrt> void = let
    val () = glEnable(gio | GL_BLEND)
in
    gl_blend(gio | eq)
end

fn color(gio: !GFX_IO | c: PremulRgba):<!exn,!ref,!wrt> void = glColor4f(gio | c.pr, c.pg, c.pb, c.pa)

// Yelpazenin dis koseleri: i = 0 .. FAN_SEGMENTS (kose degeri saf fan_vertex'ten).
fun fan_ring{i:nat | i <= FAN_SEGMENTS + 1} .<FAN_SEGMENTS+1-i>. (
    gio: !GFX_IO | radius: float,
    i: int(i)
):<!exn,!ref,!wrt> void =
    if i <= FAN_SEGMENTS then let
        val @(vx, vy) = fan_vertex(radius, i)
        val () = glVertex2f(gio | vx, vy)
    in
        fan_ring(gio | radius, i + 1)
    end else
        ()

fn draw_fan(gio: !GFX_IO | fan: DabFan):<!exn,!ref,!wrt> void = let
    val () = glBegin(gio | GL_TRIANGLE_FAN)
    val () = color(gio | fan.inner)
    val () = glVertex2f(gio | 0.0f, 0.0f)
    val () = color(gio | fan.outer)
    val () = fan_ring(gio | fan.radius, 0)
in
    glEnd(gio | )
end

// Renk her yelpaze icinde (glBegin sonrasi) verilir; burada yalniz karisim kipi kurulur.
fn print_dot(gio: !GFX_IO | cmd: DabCmd):<!exn,!ref,!wrt> void = let
    val () = setup_blend(gio | dab_blend(cmd.mode))
    val () = if cmd.hard then draw_fan(gio | cmd.hard_fan)
in
    draw_fan(gio | cmd.soft_fan)
end

fn apply_xform(gio: !GFX_IO | xf: DabXform):<!exn,!ref,!wrt> void = let
    val () = glTranslatef(gio | xf.x, xf.y, 0.0f)
    val () = if xf.rotate then glRotatef(gio | xf.angle_deg, 0.0f, 0.0f, 1.0f)
in
    if xf.scale then glScalef(gio | xf.sx, xf.sy, 1.0f)
end

// --- Tile'a cizim (FBO + izdusum) ---
fn tile_ortho(gio: !GFX_IO | o: TileOrtho):<!exn,!ref,!wrt> void =
    glOrtho(gio | o.left, o.right, o.bottom, o.top, ~1.0, 1.0)

fn bind_tile(gio: !GFX_IO | fbo: uint, o: TileOrtho):<!exn,!ref,!wrt> void = let
    val () = glBindFramebuffer(gio | GL_FRAMEBUFFER, fbo)
    val () = glViewport(gio | 0, 0, 1024, 1024)
    val () = glMatrixMode(gio | GL_PROJECTION)
    val () = glPushMatrix(gio | )
    val () = glLoadIdentity(gio | )
    val () = tile_ortho(gio | o)
    val () = glMatrixMode(gio | GL_MODELVIEW)
    val () = glPushMatrix(gio | )
in
    glLoadIdentity(gio | )
end

fn unbind_tile(gio: !GFX_IO | ):<!exn,!ref,!wrt> void = let
    val () = glMatrixMode(gio | GL_MODELVIEW)
    val () = glPopMatrix(gio | )
    val () = glMatrixMode(gio | GL_PROJECTION)
    val () = glPopMatrix(gio | )
    val () = glMatrixMode(gio | GL_MODELVIEW)
in
    glBindFramebuffer(gio | GL_FRAMEBUFFER, 0u)
end

// GL yelpazenin kendisini tarar: br'ye bakmaz (yazdigi pikseller br icindedir: dab_blocks'un ispati).
implement gfx_dab(gio | t, tx, ty, cmd, br, g) = let
    val+ @GFX_BOX(gs) = g
    val () = bind_tile(gio | arrayptr_get_at(gs.fbo, t), tile_ortho_of(tx, ty))
    prval () = fold@(g)
    val () = glDisable(gio | GL_TEXTURE_2D)
    val () = glDisable(gio | GL_DEPTH_TEST)
    val () = glPushMatrix(gio | )
    val () = apply_xform(gio | cmd.xform)
    val () = print_dot(gio | cmd)
    val () = glPopMatrix(gio | )
in
    unbind_tile(gio | )
end

// --- Geri al bloklari ---
// 64x64 blogu src_fbo'dan dst_tex'e kopyalar: (dx, dy) hedefte, (sx, sy) kaynakta sol-alt kose (piksel). Donusten once
// FBO ve doku baglamasi 0'a doner.
fn copy_block(
    gio: !GFX_IO | src_fbo: uint,
    dst_tex: uint,
    dx: int,
    dy: int,
    sx: int,
    sy: int
):<!exn,!ref,!wrt> void = let
    val () = glBindFramebuffer(gio | GL_FRAMEBUFFER, src_fbo)
    val () = glBindTexture(gio | GL_TEXTURE_2D, dst_tex)
    val () = glCopyTexSubImage2D(gio | GL_TEXTURE_2D, 0, dx, dy, sx, sy, 64, 64)
    val () = glBindTexture(gio | GL_TEXTURE_2D, 0u)
in
    glBindFramebuffer(gio | GL_FRAMEBUFFER, 0u)
end

implement gfx_patch_save(gio | p, u, g) = let
    val+ @GFX_BOX(gs) = g
    val () = copy_block(
        gio | arrayptr_get_at(gs.fbo, p.tile), hist_gl_tex(gs.hist, p.atlas), p.ax, p.ay, p.px, p.py
    )
    prval () = fold@(g)
in
    ()
end

// Tile blogu -> karalama, atlas yuvasi -> tile blogu, karalama -> atlas yuvasi.
implement gfx_patch_swap(gio | p, u, g) = let
    val+ @GFX_BOX(gs) = g
    val tile_tex = arrayptr_get_at(gs.tex, p.tile)
    val tile_fbo = arrayptr_get_at(gs.fbo, p.tile)
    val () = copy_block(gio | tile_fbo, gs.hist.scratch_tex, 0, 0, p.px, p.py)
    val () = copy_block(gio | hist_gl_fbo(gs.hist, p.atlas), tile_tex, p.px, p.py, p.ax, p.ay)
    val () = copy_block(gio | gs.hist.scratch_fbo, hist_gl_tex(gs.hist, p.atlas), p.ax, p.ay, 0, 0)
    prval () = fold@(g)
in
    ()
end

// --- Tuval gecisi ---
implement gfx_canvas_begin(gio | v, g) = let
    val @(ortho_w, ortho_h) = canvas_ortho_extent(v.w, v.h)
    val () = glViewport(gio | v.vx, 0, v.w, v.h)
    val () = glMatrixMode(gio | GL_PROJECTION)
    val () = glLoadIdentity(gio | )
    val () = glOrtho(gio | 0.0, ortho_w, ortho_h, 0.0, ~1.0, 1.0)
    val () = glMatrixMode(gio | GL_MODELVIEW)
    val () = glLoadIdentity(gio | )
    val () = glClearColor(gio | v.bg_r, v.bg_g, v.bg_b, 1.0f)
    val () = glClear(gio | GL_COLOR_BUFFER_BIT)
    val () = glPushMatrix(gio | )
    val () = glTranslatef(gio | v.cam_x, v.cam_y, 0.0f)
in
    glScalef(gio | nzf_val(v.zoom), nzf_val(v.zoom), 1.0f)
end

implement gfx_canvas_end(gio | g) = glPopMatrix(gio | )

implement gfx_tiles_begin(gio | eq, g) = let
    val () = glEnable(gio | GL_TEXTURE_2D)
    val () = glEnable(gio | GL_BLEND)
    val () = gl_blend(gio | eq)
in
    glColor4f(gio | 1.0f, 1.0f, 1.0f, 1.0f)
end

implement gfx_tiles_end(gio | g) = glDisable(gio | GL_TEXTURE_2D)

// Tile dokusu dortgene tek dortgen olarak basilir (konum ve doku koordinatlari saf tile_draw_plan'dan).
fn textured_quad(gio: !GFX_IO | tex: uint, q: TileQuad):<!exn,!ref,!wrt> void = let
    val () = glBindTexture(gio | GL_TEXTURE_2D, tex)
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE)
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE)
    val () = glBegin(gio | GL_QUADS)
    val () = (glTexCoord2f(gio | q.tex0.ts, q.tex0.tt); glVertex2f(gio | q.x0, q.y0))
    val () = (glTexCoord2f(gio | q.tex1.ts, q.tex0.tt); glVertex2f(gio | q.x1, q.y0))
    val () = (glTexCoord2f(gio | q.tex1.ts, q.tex1.tt); glVertex2f(gio | q.x1, q.y1))
    val () = (glTexCoord2f(gio | q.tex0.ts, q.tex1.tt); glVertex2f(gio | q.x0, q.y1))
in
    glEnd(gio | )
end

implement gfx_tile_draw(gio | t, q, v, g) = let
    val+ @GFX_BOX(gs) = g
    val () = textured_quad(gio | arrayptr_get_at(gs.tex, t), q)
    prval () = fold@(g)
in
    ()
end

// Her kare butun pencereyi yeniden cizer ve takas eder: Expose icin ek is yoktur.
implement gfx_expose(gio | g) = ()
