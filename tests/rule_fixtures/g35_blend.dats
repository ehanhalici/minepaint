// G35 fiksturu: karisim denklemi yalniz tipli gl_blend(BlendEq(s, d)) ile kurulur; ham glBlendFunc cagrisi
// BLEND_RAW_FILES (gl/gl_io.sats, canvas/gl_surface.dats, ui/render_gl.dats) disinda ihlaldir.
staload "gl/gl_io.sats"
staload "sys/units.sats"
staload "canvas/gl_surface.sats"

fn ok_typed(gio: !GL_IO | ): void = gl_blend(gio | BlendPremulOver())
fn bad_raw(gio: !GL_IO | ): void = glBlendFunc(gio | GL_ONE, GL_ONE_MINUS_SRC_ALPHA) // beklenen: G35
