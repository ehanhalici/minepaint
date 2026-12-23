// tests/os/fake/fake.sats
// modul: sys
// Sahte isletim sisteminin C yuzu (tests/os/fake/fake_fs.c; YALNIZ test). Bilerek POSIX'e benzemez: cagrilar basarida 1
// dondurur (Windows BOOL gibi), ayar dizini ve ters bolu ayraci kendisinindir, dizin hakki yoktur.
staload "sys/buf.sats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"

typedef CInt = [r:int] int(r)

fun fk_ticks(pf: !CLOCK_IO | t: &double? >> double):<!exn,!ref,!wrt> CInt = "ext#fk_ticks"
fun fk_sleep(pf: !CLOCK_IO | usec: uint):<!exn,!ref,!wrt> CInt = "ext#fk_sleep"
fun fk_log(pf: !LOG_IO | msg: string):<!exn,!ref,!wrt> void = "ext#fk_log"

fun fk_config_root(pf: !FS_IO |):<!exn,!ref,!wrt> string = "ext#fk_config_root"
fun fk_root_known(pf: !FS_IO |):<!exn,!ref,!wrt> CInt = "ext#fk_root_known"
fun fk_mkdir{n:int}(pf: !FS_IO | path: !Text(n)):<!exn,!ref,!wrt> CInt = "ext#fk_mkdir"
fun fk_open{n:int}{k,m:int}(pf: !FS_IO | path: !Text(n), mode: int(m)):<!exn,!ref,!wrt> [l:agez] FileP(l, k, m) = "ext#fk_open"
fun fk_is_open{l:addr}{k,m:int}(f: !FileP(l, k, m)):<> bool(l > null) = "ext#fk_is_open"
fun fk_drop_null{l:addr | l <= null}{k,m:int}(f: FileP(l, k, m)):<> void = "ext#fk_drop_null"
fun fk_put{n:int}{l:agz}{k:int}(pf: !FS_IO | f: !FileP(l, k, fm_create), s: !Text(n)):<!exn,!ref,!wrt> CInt = "ext#fk_put"
fun fk_gets{b:addr}{n:pos}{l:agz}{k:int}(
    pf: !FS_IO | f: !FileP(l, k, fm_read), b: !TextRawAt(b, n), cnt: int(n)
):<!exn,!ref,!wrt> CInt = "ext#fk_gets"
fun fk_error{l:agz}{k:int}(pf: !FS_IO | f: !FileP(l, k, fm_read)):<!exn,!ref,!wrt> CInt = "ext#fk_error"
fun fk_sync{l:agz}{k:int}(
    pf: !FS_IO | f: !FileP(l, k, fm_create)
):<!exn,!ref,!wrt> [r:int] (option_p(FILE_SYNCED(l, k), r != 0) | int(r)) = "ext#fk_sync"
fun fk_close{l:agz}{k,m:int}(
    pf: !FS_IO | f: FileP(l, k, m)
):<!exn,!ref,!wrt> [r:int] (option_p(FILE_CLOSED(l, k), r != 0) | int(r)) = "ext#fk_close"
fun fk_remove{n:int}(pf: !FS_IO | path: !Text(n)):<!exn,!ref,!wrt> CInt = "ext#fk_remove"
fun fk_replace{n,m:int}(pf: !FS_IO | tmp: !Text(n), dst: !Text(m)):<!exn,!ref,!wrt> CInt = "ext#fk_replace"
