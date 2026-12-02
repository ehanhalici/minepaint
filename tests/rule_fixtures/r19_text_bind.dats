// check_rules.py --selftest fiksturu (R19, bildirim duzeyinde): muhurlu metni (Text/TextAt/text_v) yalniz
// TEXT_C_ALLOWED salt okurlari alir; hicbir C baglamasi Text uretemez. `beklenen: KURAL` isaretli satirlar raporlanmali.
staload "sys/buf.sats"

// izinli salt okur: raporlanmaz
extern fun ok_fputs{n:int}(s: !Text(n), f: ptr): int = "mac#fputs"

// muhursuz yazici: raporlanmaz
extern fun ok_writer{l:addr}{n:pos}(b: !TextRawAt(l, n), cap: size_t(n)): int = "mac#memset"

// izinsiz C islemi muhurlu metni aliyor
extern fun bad_reader{n:int}(s: !Text(n)): int = "mac#strlen" // beklenen: R19

// gorunum bicimi de sayilir
extern fun bad_view{l:addr}{n:int}(pf: !text_v(l, n) | p: ptr(l)): int = "mac#strlen" // beklenen: R19

// C baglamasi muhurlu Text uretemez (muhur yalniz ATS text_seal); cok satirli bildirim: `>> TextAt` ile "mac#" ayri
// satirlarda (eski satir-ici R19 bunu kaciriyordu)
extern fun bad_seal{l:addr}{n:pos}(
    b: !TextRawAt(l, n) >> TextAt(l, n),
    n: int(n)
): void = "mac#memset" // beklenen: R19
