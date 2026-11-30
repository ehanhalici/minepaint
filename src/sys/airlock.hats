// src/sys/airlock.hats
// Hava kilidi sozlesmesini ve tipli olumcul cikis sablonlarini bir arada getirir.
#ifndef AIRLOCK_HATS
#define AIRLOCK_HATS

staload "sys/airlock.sats"

// Her vt@ype donus icin olumcul cikis: anth_die_into_c donmez (MP_NORETURN), `r` hic okunmaz.
implement{a} anth_die_flat(e) = let
    var r: a?
    val () = anth_die_into_c{a}(die_event_code(e), r)
in
    r
end

// Elde tutulan (dogrusal olabilen) degeri tuketerek olur.
implement{a} anth_die_drop(e, x) = let
    var r: a = x
    val () = anth_die_take_c{a}(die_event_code(e), r)
in
    ()
end

#endif
