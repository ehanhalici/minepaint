// src/sys/libc.sats
// libc'nin saf (etkisiz) yuzu: float matematik ve Text(n) okuyan sscanf bicimleri (C baglamalari).
staload "sys/buf.sats"

fun powf(x: float, y: float):<> float = "mac#powf"
fun sscanf_i{n:int}(s: !Text(n), fmt: string, i: &int):<!wrt> int = "mac#sscanf"
fun sscanf_f{n:int}(s: !Text(n), fmt: string, a: &float):<!wrt> int = "mac#sscanf"
fun sscanf_fff{n:int}(
    s: !Text(n),
    fmt: string,
    a: &float,
    b: &float,
    c: &float
):<!wrt> int = "mac#sscanf"
fun sscanf_ifff{n:int}(
    s: !Text(n),
    fmt: string,
    i: &int,
    a: &float,
    b: &float,
    c: &float
):<!wrt> int = "mac#sscanf"
