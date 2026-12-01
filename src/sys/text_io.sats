// src/sys/text_io.sats
// Muhurlu Text(n) yazicilarinin acik yuzu: her yazici sonucu text_seal ile Text(n)'e geri dondurur (sys/text_io.dats).
// Saf bicimleyicilerdir: dis dunya yuzu (fs_io.sats) ice ALINMAZ; dosyadan okuyan muhurlu `fgets` sys/fs_io.sats'tadir.
staload "sys/buf.sats"

// Bicimleme sonucu: >= 0 yazilmak istenen bayt sayisi (>= cap ise cikti kesildi; tampon yine de muhurlu Text'tir),
// ~1 bicimleme hatasi. Deger C adaptorunde (cprelude.h mp_snprintf_*) bu araliga normalize edilir.
typedef FmtLen = [r:int | r >= ~1] int(r)

fun mp_snprintf_f{n:pos}(
    b: !Text(n),
    cap: int(n),
    fmt: string,
    v: double
): FmtLen = "ext#mp_snprintf_f"
fun mp_snprintf_i{n:pos}(
    b: !Text(n),
    cap: int(n),
    fmt: string,
    v: int
): FmtLen = "ext#mp_snprintf_i"
fun mp_snprintf_fff{n:pos}(
    b: !Text(n),
    cap: int(n),
    fmt: string,
    x: double,
    y: double,
    z: double
): FmtLen = "ext#mp_snprintf_fff"
fun mp_snprintf_ifff{n:pos}(
    b: !Text(n),
    cap: int(n),
    fmt: string,
    i: int,
    x: double,
    y: double,
    z: double
): FmtLen = "ext#mp_snprintf_ifff"
fun mp_format_path{n:pos}(
    b: !Text(n),
    cap: int(n),
    s1: string,
    s2: string
): FmtLen = "ext#mp_format_path"
