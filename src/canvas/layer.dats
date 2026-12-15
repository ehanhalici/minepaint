// src/canvas/layer.dats
// Sonsuz katman: tile'lar arena dizilerinde tutulur (C bellegindeki bagli listeler yok). Bu dosya katman arenasinin
// sahibidir (assume, kanit uretimi, arena dizilerine yazma) ve GL KABUGUDUR (M008): tile dokusu/FBO'su kurma, tile'a
// baglanma ve tile'lari ekrana cizme. Karma/yoklama aritmetigi, tile olusturma karari ve tum cizim geometrisi saftir
// (canvas/tile_pure.dats); `!GL_IO` tutan fonksiyonlar yalniz o sonuclari GL'e verir.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/ret.sats"
staload "gl/gl_io.sats"
staload "sys/units.sats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "canvas/layer_box.sats"
staload "canvas/tile_pure.sats"
staload "canvas/layer_view.sats"
staload "canvas/canvas_id.sats"
staload "canvas/canvas_view.sats"
staload "canvas/gl_surface.sats"

typedef GLuint = uint

// Katman arenasi (G25: surec omurlu global yok): dogrusal kayit; GL nesne adlari (doku, FBO) GL'in kendi tipinde
// (GLuint) saklanir. LayerBox LayerArena'nin (layer_view.sats) temsilidir; disarida soyuttur. Katmanlar yok
// edilmez ve olusturma adimi yoktur: yuva c canvas c'nindir, arena kurulurken her yuva bos katmandir (tile sayisi 0).
vtypedef LayerRec = @{
    g_lcount = arrayptr(TileCount, LAYER_CAP),
    g_tx = arrayptr(TileCoord, TILE_ARR),
    g_ty = arrayptr(TileCoord, TILE_ARR),
    g_tex = arrayptr(GLuint, TILE_ARR),
    g_fbo = arrayptr(GLuint, TILE_ARR),
    g_table = arrayptr(Entry, TABLE_ARR)
}

datavtype LayerBox =
    LAYER_BOX of (LayerRec)

// DEGISMEZ: katman l'nin tile'lari tile_newest(l, g_lcount[l], i) yuvalaridir; g_table karmasi bu yuvalari (tx, ty)
// koordinatlarina eslestirir (g_tx/g_ty ile tutarli); g_tex/g_fbo o anki GL baglaminda olusturulmus doku/FBO
// adlaridir. Alan tipleri bu iliskileri tasimaz (karma tutarliligi ve GL ad gecerliligi). INDIRGENEMEZ: saydam bir
// datavtype kurucusunu acardi ve baska bir modul tutarsiz karma ya da gecersiz GL adlariyla LayerArena uydurabilirdi;
// kurucusu gizli tip ATS'te yalniz abstype + assume ile kurulur.
assume LayerArena = LayerBox

implement layer_arena_new() =
    LAYER_BOX(@{
        g_lcount = arrayptr_make_elt<TileCount>(i2sz(LAYER_CAP), 0),
        g_tx = arrayptr_make_elt<TileCoord>(i2sz(TILE_ARR), 0),
        g_ty = arrayptr_make_elt<TileCoord>(i2sz(TILE_ARR), 0),
        g_tex = arrayptr_make_elt<GLuint>(i2sz(TILE_ARR), 0u),
        g_fbo = arrayptr_make_elt<GLuint>(i2sz(TILE_ARR), 0u),
        g_table = arrayptr_make_elt<Entry>(i2sz(TABLE_ARR), NO_ENTRY)
    })

// Yalniz ATS bellegi birakilir: GL dokulari/FBO'lari baglamla birlikte (app_destroy, glXDestroyContext) gider;
// kapanista baglam artik yoktur, GL cagrisi yapilmaz.
implement layer_arena_free(la) = let
    val+ ~LAYER_BOX(ls) = la
    val () = arrayptr_free(ls.g_lcount)
    val () = arrayptr_free(ls.g_tx)
    val () = arrayptr_free(ls.g_ty)
    val () = arrayptr_free(ls.g_tex)
    val () = arrayptr_free(ls.g_fbo)
in
    arrayptr_free(ls.g_table)
end

// Yuva c = canvas c'nin katmani: katman islemleri canvas tutamacini alir, yuva indeksini canvas_index okur (ters yon,
// int'ten tutamac, yoktur).
fn find_tile(
    l: LIx,
    tx: TileCoord,
    ty: TileCoord,
    ls: &LayerRec
):<> [b:bool][t:nat | t < TILE_ARR; b || t == 0] @(bool(b), int(t)) =
    tile_lookup(ls.g_table, ls.g_tx, ls.g_ty, l, tx, ty)

implement layer_find_tile(c, tx, ty, la) = let
    val l = canvas_index(c)
    val+ @LAYER_BOX(ls) = la
    val r = find_tile(l, tx, ty, ls)
    prval () = fold@(la)
in
    r
end

// --- Tile Olusturma (1024x1024 doku + FBO) ---
fn init_tile_texture_and_fbo(gio: !GL_IO | ):<!exn,!ref,!wrt> @(GLuint, GLuint) = let
    val tex_id = gl_gen_texture(gio | )
    val () = glBindTexture(gio | GL_TEXTURE_2D, tex_id)
    val () = glTexImage2D(
        gio | GL_TEXTURE_2D,
        0,
        GL_RGBA,
        1024,
        1024,
        0,
        GL_RGBA,
        GL_UNSIGNED_BYTE,
        the_null_ptr
    )
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR)
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR)
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE)
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE)
    val fbo_id = gl_gen_framebuffer(gio | )
    val () = glBindFramebuffer(gio | GL_FRAMEBUFFER, fbo_id)
    val () =
        glFramebufferTexture2D(gio | GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, tex_id, 0)
    val () = glClearColor(gio | 0.0f, 0.0f, 0.0f, 0.0f)
    val () = glClear(gio | GL_COLOR_BUFFER_BIT)
    val () = glBindFramebuffer(gio | GL_FRAMEBUFFER, 0u)
    val () = glBindTexture(gio | GL_TEXTURE_2D, 0u)
in
    @(tex_id, fbo_id)
end

// Saf kararin devami: GL nesneleri kurulduktan sonra tile kaydi, tablo yuvasi ve sayac yazilir.
fn commit_tile(
    l: LIx,
    plan: TileCreatePlan,
    tx: TileCoord,
    ty: TileCoord,
    tex: GLuint,
    fbo: GLuint,
    ls: &LayerRec
):<!wrt> void = let
    val e = plan.tile
    val () = arrayptr_set_at(ls.g_tx, e, tx)
    val () = arrayptr_set_at(ls.g_ty, e, ty)
    val () = arrayptr_set_at(ls.g_tex, e, tex)
    val () = arrayptr_set_at(ls.g_fbo, e, fbo)
    val () = tile_commit_slot(ls.g_table, l, plan.slot, e)
in
    arrayptr_set_at(ls.g_lcount, l, plan.next_count)
end

// Saf karar -> GL -> saf devam. Karar ret ise (katman dolu: MAX_TILES ya da tabloda bos yuva yok) tile
// olusturulmaz: @(false, 0) ("yok") doner ve dab o tile'a cizilmez (gorunur ret: cizim o bolgede durur). GL_IO
// tasiyan bu yolda LOG_IO yoktur; ret loglanmaz.
fn create_tile(
    gio: !GL_IO | l: LIx,
    tx: TileCoord,
    ty: TileCoord,
    ls: &LayerRec
):<!exn,!ref,!wrt> [b:bool][t:nat | t < TILE_ARR; b || t == 0] @(bool(b), int(t)) = let
    val plan = tile_create_plan(ls.g_table, l, arrayptr_get_at(ls.g_lcount, l), tx, ty)
in
    if plan.ok then let
        val @(tex, fbo) = init_tile_texture_and_fbo(gio | )
        val () = commit_tile(l, plan, tx, ty, tex, fbo, ls)
        val tile = plan.tile
    in
        @(true, tile)
    end else
        @(false, 0)
end

implement layer_get_or_create_tile(gio | c, tx, ty, la) = let
    val l = canvas_index(c)
    val+ @LAYER_BOX(ls) = la
    val r =
        (let
            val @(found, e) = find_tile(l, tx, ty, ls)
        in
            if found then
                @(true, e)
            else
                create_tile(gio | l, tx, ty, ls)
        end)
    prval () = fold@(la)
in
    r
end

// Tile'in GL adlari @(doku, FBO): salt okuma.
implement layer_tile_gl(e, la) = let
    val+ @LAYER_BOX(ls) = la
    val r = @(arrayptr_get_at(ls.g_tex, e), arrayptr_get_at(ls.g_fbo, e))
    prval () = fold@(la)
in
    r
end

// --- Tile Cizim Baglantisi (FBO + Projeksiyon) ---
fn tile_ortho(gio: !GL_IO | o: TileOrtho):<!exn,!ref,!wrt> void =
    glOrtho(gio | o.left, o.right, o.bottom, o.top, ~1.0, 1.0)

implement layer_bind_tile(gio | e, la) = let
    val+ @LAYER_BOX(ls) = la
    val r =
        (let
            val () = glBindFramebuffer(gio | GL_FRAMEBUFFER, arrayptr_get_at(ls.g_fbo, e))
            val () = glViewport(gio | 0, 0, 1024, 1024)
            val () = glMatrixMode(gio | GL_PROJECTION)
            val () = glPushMatrix(gio | )
            val () = glLoadIdentity(gio | )
            val () = tile_ortho(
                gio | tile_ortho_of(arrayptr_get_at(ls.g_tx, e), arrayptr_get_at(ls.g_ty, e))
            )
            val () = glMatrixMode(gio | GL_MODELVIEW)
            val () = glPushMatrix(gio | )
        in
            glLoadIdentity(gio | )
        end)
    prval () = fold@(la)
in
    r
end

// --- Tile Baglantisini Kapatma ---
implement layer_unbind_tile(gio | ) = let
    val () = glMatrixMode(gio | GL_MODELVIEW)
    val () = glPopMatrix(gio | )
    val () = glMatrixMode(gio | GL_PROJECTION)
    val () = glPopMatrix(gio | )
    val () = glMatrixMode(gio | GL_MODELVIEW)
    val () = glBindFramebuffer(gio | GL_FRAMEBUFFER, 0u)
in
    ()
end

// --- Gorunur Tile'lari Ekrana Cizme ---
// GL: dokuyu dortgene tek dortgen olarak basar (deger ve doku koordinatlari saf tile_draw_plan'dan).
fn render_tile_quad(gio: !GL_IO | tex: GLuint, q: TileQuad):<!exn,!ref,!wrt> void = let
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

fn draw_one_tile(
    gio: !GL_IO | e: TileIx,
    view: ViewRect,
    ls: &LayerRec
):<!exn,!ref,!wrt> void = let
    val @(visible, q) = tile_draw_plan(arrayptr_get_at(ls.g_tx, e), arrayptr_get_at(ls.g_ty, e), view)
in
    if visible then render_tile_quad(gio | arrayptr_get_at(ls.g_tex, e), q)
end

// Olcu n - i: n = katmandaki tile sayisi. En yeni tile once cizilir (sira saf tile_newest'te).
fun draw_tiles_from{n:nat | n <= MAX_TILES}{i:nat | i <= n} .<n-i>. (
    gio: !GL_IO | l: LIx,
    i: int(i),
    n: int(n),
    view: ViewRect,
    ls: &LayerRec
):<!exn,!ref,!wrt> void =
    if i < n then let
        val () = draw_one_tile(gio | tile_newest(l, n, i), view, ls)
    in
        draw_tiles_from(gio | l, i + 1, n, view, ls)
    end else
        ()

implement layer_draw_tiles(gio | eq, c, view, la) = let
    val l = canvas_index(c)
    val+ @LAYER_BOX(ls) = la
    val n = arrayptr_get_at(ls.g_lcount, l)
    val r = (
        if ret_pos(n) then let
            val () = glEnable(gio | GL_TEXTURE_2D)
            val () = glEnable(gio | GL_BLEND)
            // Tile dokusu on-carpilmis renk tutar (dab'lar gl_surface.dats'ta BlendEq(ENC_PREMUL, TILE_ENC) ile yazilir:
            // rgb <= a). Denklem tipte tile kodlamasindan okur (cagiran BlendPremulOnto: ekran = doku + arka plan *
            // (1 - a)); GL_SRC_ALPHA rengi ikinci kez a ile carpip yari saydam boyayi koyulastiriyordu.
            val () = gl_blend(gio | eq)
            val () = glColor4f(gio | 1.0f, 1.0f, 1.0f, 1.0f)
            val () = draw_tiles_from(gio | l, 0, n, view, ls)
        in
            glDisable(gio | GL_TEXTURE_2D)
        end else
            ()
    )
    prval () = fold@(la)
in
    r
end
