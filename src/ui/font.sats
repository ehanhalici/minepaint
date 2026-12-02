// src/ui/font.sats
// 5x7 vektor fontun saf yuzu (gerceklemesi ui/font.dats; kullanicisi ui/scene.dats). Glif = 5 sutun, sutun = 7 satirlik
// bit maskesi (bit r = satir r). ok = false: ASCII disi bayt, karakter yeri bos kalir (sutunlar 0).
// Sutun maskesi 7 bittir: tipte [0, 128).
typedef GlyphCol = [b:nat | b < 128] int(b)

typedef Glyph = @{
    ok = bool,
    c0 = GlyphCol,
    c1 = GlyphCol,
    c2 = GlyphCol,
    c3 = GlyphCol,
    c4 = GlyphCol
}

// code: metin tamponunun ham bayti (0..255).
fun glyph_columns(code: int):<> Glyph = "ext#ui_glyph_columns"
// Karakter ilerlemesi (7 * olcek) ve n karakterlik metnin genisligi (n * ilerleme).
fun text_advance(scale: float):<> float = "ext#ui_text_advance"
fun text_width{n:nat}(n: int(n), scale: float):<> float = "ext#ui_text_width"
