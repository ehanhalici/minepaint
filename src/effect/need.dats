// src/effect/need.dats
// Need/Answer erisicileri: her erisici yalniz kendi turunun kurucusunu acar; diger kurucular indeks
// geregi bu tipte bulunamaz, eslesme bu yuzden kapsamlidir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"
staload "effect/need.sats"

implement answer_session_read(a) = let
    val+ ~AnswerSessionRead(r) = a
in
    r
end

implement answer_session_write(a) = let
    val+ ~AnswerSessionWrite(fate) = a
in
    fate
end

implement answer_logged(a) = let
    val+ ~AnswerLogged() = a
in
    ()
end

implement session_lines_free{m}(ls) = let
    fun loop{k:nat} .<k>. (xs: SessionLines(k)): void =
        case+ xs of
        | ~list_vt_cons(x, rest) => (text_free(x); loop(rest))
        | ~list_vt_nil() => ()
in
    loop(ls)
end
