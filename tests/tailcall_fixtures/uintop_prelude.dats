(* T003u/T007 fikstur: prelude sablon orneklerindeki isaretsiz islem ve donusumler (arrayptr_make_elt: array.dats
   234/874/891; int indeksli ptr_add: pointer.dats:81; size_t indeksli ptr_add: pointer.dats:90) PRELUDE_UNSIGNED
   satirlariyla muaftir: fikstur alti satirin hepsini kullanmali, bayrak beklenmez. *)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

fn p_int(p: ptr, i: int): ptr = ptr_add<int>(p, i)

fn p_size(p: ptr, i: size_t): ptr = ptr_add<int>(p, i)

implement main0() = let
    val a = arrayptr_make_elt<int>(i2sz(4), 0)
    val p = arrayptr2ptr(a)
    val () = println!(p_int(p, 1) > p, p_size(p, i2sz(2)) > p)
in
    arrayptr_free(a)
end
