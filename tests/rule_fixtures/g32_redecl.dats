// check_rules.py --selftest fiksturu (G32): ATS'te implement edilen bir C adi tek bildirimlidir. `beklenen: KURAL`
// isaretli satirlar raporlanmali. Bildirim fiksturde de ayni dosyada: ilk bildirim sahibindir, sonrakiler ihlaldir.
staload "sys/capability.sats"
staload "gfx_gl/gl_io.sats"
staload "sys/effect_root.sats"

extern fun fx_env_open():<> void = "ext#fx_env_open"
implement fx_env_open() = ()

// ayni C adini baska ATS adi ve sahte imzayla yeniden bildirmek (efekt kaniti uretir)
extern fun forge_gl():<> (GL_IO | void) = "ext#fx_env_open" // beklenen: G32

// ayni ATS adi baska C adiyla
extern fun fx_env_open():<> void = "mac#fx_other" // beklenen: G32

// C kutuphanesi baglamasi (ATS'te gerceklenmiyor): iki ATS adi, ayni C adi -> raporlanmaz
extern fun fx_make_a(d: ptr): int = "mac#fx_lib_call"
extern fun fx_make_b(d: ptr): int = "mac#fx_lib_call"

// ext# olmayan ATS islevinin uretilen C adini baglamak
extern fun fx_mangled():<> (GL_IO | void) = "ext#_057_src_057_sys_057_effect_root_056_sats__env_mint__0" // beklenen: G32
