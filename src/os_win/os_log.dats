// src/os_win/os_log.dats
// Hata gunlugu (yuz: sys/log_io.sats): stderr varsa oraya, yoksa hata ayiklayiciya. WriteFile kullanilir: CRT'nin metin
// kipi `\n`i `\r\n` yapardi ve surec icinde tampon tutardi.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/log_io.sats"
staload "os_win/win.sats"
staload "os_win/os_win_pure.sats"

// Kalan baytlari yazar; kismi yazmada kaldigi yerden surer. false: yazma basarisiz ya da ilerlemiyor.
fun put_bytes{l:addr}{n:nat} .<n>. (
    logio: !LOG_IO, file: STDERR_FILE(l) | h: ptr(l),
    s: string(n),
    z: size_t(n)
):<!exn,!ref,!wrt> bool =
    if log_left(z) then let
        var w: uint
        val r = c_write_file(logio, file | h, s, log_chunk(z), w, the_null_ptr)
    in
        if wrote_some(r, w) then
            put_bytes(logio, file | h, text_rest(s, w), size_rest(z, w))
        else
            false
    end else
        true

fn put_text{l:addr}(logio: !LOG_IO, file: STDERR_FILE(l) | h: ptr(l), s: string):<!exn,!ref,!wrt> bool = let
    val @(s1, z) = text_sized(s)
in
    put_bytes(logio, file | h, s1, z)
end

// Satir stderr'e butunuyle yazildi mi?
fn put_line(logio: !LOG_IO | msg: string):<!exn,!ref,!wrt> bool = let
    val h = c_std_handle(logio | STDERR_ID)
    val (pf | kind) = c_file_type(logio | h)
in
    if dword_zero(kind) then
        false
    else let
        prval Some_p(file) = pf
    in
        if put_text(logio, file | h, msg) then put_text(logio, file | h, "\n") else false
    end
end

// Yazilamayan satir kaybolmaz: hata ayiklayiciya (DebugView) butun olarak gider.
implement log_error(logio | msg) =
    if put_line(logio | msg) then
        ()
    else let
        val () = c_debug_string(logio | msg)
    in
        c_debug_string(logio | "\n")
    end
