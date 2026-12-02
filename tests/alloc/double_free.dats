// Cift serbest birakma: eskiden sayan ayiricinin sihirli sayisi yakaliyordu (exit 70); artik ASan raporlar.
// beklenen-rc: !0
// beklenen: AddressSanitizer: attempting double-free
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
