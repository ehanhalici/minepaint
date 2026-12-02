// src/sys/libc.sats
// libc'nin saf (etkisiz) yuzu: float matematik ve Text(n) okuyan sscanf bicimleri (C baglamalari).
staload "sys/buf.sats"

fun expf(x: float):<> float = "mac#expf"
fun logf(x: float):<> float = "mac#logf"
fun fabsf(x: float):<> float = "mac#fabsf"
fun fmodf(x: float, y: float):<> float = "mac#fmodf"
fun powf(x: float, y: float):<> float = "mac#powf"
fun hypotf(x: float, y: float):<> float = "mac#hypotf"
fun cosf(x: float):<> float = "mac#cosf"
fun sinf(x: float):<> float = "mac#sinf"
fun sqrtf(x: float):<> float = "mac#sqrtf"
fun floorf(x: float):<> float = "mac#floorf"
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
