// AST fikstur (check_rules G15 ikizi): acik .sats yuzunde ciplak `int` donus; C baglamasi (mac#) ve indeksli
// donus muaf. G16: sinir disi C baglamasi. Cok satirli baslik regex'in satir/donus okumasindan kacmaz (iki kapi da gorur).
fun twin_bare(x: int): int // beklenen: G15@seen
fun twin_idx{n:int}(x: int(n)): int(n)
fun twin_eff(x: int):<!wrt> int // beklenen: G15@seen
fun twin_multi( // beklenen: G15@seen
    x: int
): int
fun twin_c(x: int): int = "mac#twin_face_c" // beklenen: G16@seen
fun twin_pair(x: int): @(bool, int)
