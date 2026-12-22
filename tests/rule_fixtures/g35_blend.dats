// G35 fiksturu: karisim denklemi yalniz tipli gl_blend(BlendEq(s, d)) ile kurulur; ham glBlendFunc cagrisi
// BLEND_RAW_FILES (gfx_gl/gl_io.sats, gfx_gl/gl_store.dats, gfx_gl/gl_ui.dats) disinda ihlaldir.
staload "gfx_gl/gl_io.sats"
staload "sys/units.sats"

extern fun gl_blend{s,d:int}(gio: !GL_IO | eq: BlendEq(s, d)): void

fn ok_typed(gio: !GL_IO | ): void = gl_blend(gio | BlendPremulOver())
fn bad_raw(gio: !GL_IO | ): void = glBlendFunc(gio | GL_ONE, GL_ONE_MINUS_SRC_ALPHA) // beklenen: G35
