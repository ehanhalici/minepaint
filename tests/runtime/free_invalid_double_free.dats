// G25/G27: uygulama ayiricisinda (test kancasi YOK) cift serbest birakma sihirli sayi ile yakalanir:
// free_invalid + exit(70). ASan derlemesinde (RUNTIME_TEST_SANITIZE) ASan once davranir; o tani da kabul edilir.
// modul: sys
// beklenen: "event":"free_invalid","status":"failed","reason":"bad_magic"|AddressSanitizer: (heap-use-after-free|attempting double-free)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

extern fun heap_new(sz: size_t): ptr = "ext#heap_new"
extern fun heap_free(p: ptr): void = "ext#heap_free"

implement main0() = let
    val keep = heap_new(i2sz(24))
    val p = heap_new(i2sz(24))
    val () = heap_free(p)
    val () = heap_free(p)
    val () = heap_free(keep)
in
    println!("durmadi")
end
