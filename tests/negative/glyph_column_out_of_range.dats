// G09/G27: font sutun maskesi 7 bittir (font.sats GlyphCol < 128): 8. bit tasiyan sutun glif olamaz.
// modul: ui
// beklenen: unsolved constraint: .*S2Ecst\(<\)
staload "ui/font.sats"

val g: Glyph = @{ok = true, c0 = 128, c1 = 0, c2 = 0, c3 = 0, c4 = 0}
