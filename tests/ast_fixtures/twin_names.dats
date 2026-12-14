// AST fikstur (check_rules regex kurallarinin AST ikizleri): ad kurallari (kullanim ve bildirim adi) ve etki
// yuzu bildirim adlari. `@MISSED` satirlari regex'in satir satir okuyamadigi yazimlardir (AST kapsami buyutur).
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

extern fun mp_id_ptr(x: int): int // beklenen: R4@seen
extern fun airlock_probe_n(x: int): int // beklenen: R8@seen
extern fun malloc(n: int): int // beklenen: R10@seen
extern fun glProbe(x: int): int // beklenen: R9@seen
extern fun glXProbe(x: int): int // beklenen: R9@seen
extern fun XProbe(x: int): int // beklenen: R11@seen
extern fun getenv(x: int): int // beklenen: R11@seen
extern fun usleep(x: int): int // beklenen: R11@seen
extern fun XOpenDisplay(x: int): int // beklenen: R11@seen R14@seen
extern fun text_of(x: int): int // beklenen: R13@seen
extern fun airlock_below(x: int): int
extern fun c_memcpy(x: int): int // beklenen: G31@seen
extern fun cap_mint(x: int): int // beklenen: R18@seen

fn twin_use(x: int): int = let
    val a = mp_id_ptr(x) // beklenen: R4@seen
    val b = airlock_probe_n(a) // beklenen: R8@seen
    val c = malloc(b) // beklenen: R10@seen
    val d = XOpenDisplay(c) // beklenen: R14@seen
    val e = text_of(d) // beklenen: R13@seen
    val f = airlock_below(e) // beklenen: G13@seen
    val g = c_memcpy(f) // beklenen: G31@seen
    val h = cap_mint(g) // beklenen: R18@seen
    val () = fprint_string(stderr_ref, "x") // beklenen: R11@seen
    val i = airlock_below // beklenen: G13@MISSED
        (h)
in i end
