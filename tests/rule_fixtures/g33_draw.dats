// G33 fiksturu: cizim dosyasi (DRAW_FILES / bu onek) ekrana dize goturemez; yazi ui/text_art resim tablosundandir.
// Bicim dizesi yalniz dinamik sayi/hex metninde (mp_snprintf_f / mp_snprintf_i ayni satirda) izinli.
staload "ui/text_art.sats"

fn ok_fmt(t: int): int = mp_snprintf_i(t, 8, "#%06X", 1)
fn ok_art(): TextLabelAny = TaKapat()
fn bad_lit(): int = draw_label("KAPAT") // beklenen: G33
fn bad_typ(s: string): int = 1 // beklenen: G33
