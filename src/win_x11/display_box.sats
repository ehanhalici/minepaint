// src/win_x11/display_box.sats
// X11 ekrani sahipli (dogrusal) C tutamacidir, `XOpenDisplay`'in dondurdugu adresle indekslidir: DisplayAt(l).
// `assume` YOKTUR: tip yalniz C baglamalarinca uretilir/tuketilir (win_x11/x_io.sats): XOpenDisplay `[l:agez]` verir,
// display_isnot_null (prelude C testi) l > null'u kanitlar, XCloseDisplay `{l:agz}` tuketir; NULL tutamac
// display_drop_null ile dusurulur. X cagrilari `!Display` (NULL olmayan) odunc alir. Ham MpDisplay gorunumu yoktur.
absvtype DisplayAt(l:addr) = ptr(l)
vtypedef Display = [l:agz] DisplayAt(l)
