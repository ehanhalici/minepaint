// src/gfx_gl/gl_names_pure.dats
// SAF: gl_names_pure.sats'in gerceklemesi.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "canvas/history_pure.sats"
staload "gfx_gl/gl_names_pure.sats"

implement hist_gl_none() =
    @{
        tex0 = 0u,
        tex1 = 0u,
        tex2 = 0u,
        tex3 = 0u,
        fbo0 = 0u,
        fbo1 = 0u,
        fbo2 = 0u,
        fbo3 = 0u,
        scratch_tex = 0u,
        scratch_fbo = 0u
    }

implement hist_gl_tex(g, a) =
    if a <= 0 then
        g.tex0
    else if a <= 1 then
        g.tex1
    else if a <= 2 then
        g.tex2
    else
        g.tex3

implement hist_gl_fbo(g, a) =
    if a <= 0 then
        g.fbo0
    else if a <= 1 then
        g.fbo1
    else if a <= 2 then
        g.fbo2
    else
        g.fbo3

implement gl_name_unset(n) = n = 0u
