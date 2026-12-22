#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gfx_gl/gl_io.sats"

// --- Tekil nesne uretim sarmalayicilari (C cikis parametresi sinirda kalir) ---
implement gl_gen_texture(pf | ) = let
    var id: uint = 0u
    val () = glGenTextures(pf | 1, addr@(id))
in
    id
end

implement gl_gen_framebuffer(pf | ) = let
    var id: uint = 0u
    val () = glGenFramebuffers(pf | 1, addr@(id))
in
    id
end
