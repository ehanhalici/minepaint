// Cift serbest birakma: eskiden sayan ayiricinin sihirli sayisi yakaliyordu (exit 70); artik ASan raporlar.
// beklenen-rc: !0
// beklenen: AddressSanitizer: attempting double-free
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

// uygulamanin ayiricisi (ATS libc ayiricisi; src'de ham tahsis yuzeyi yoktur, test dogrudan baglanir)
extern fun heap_new(sz: size_t): ptr = "mac#atsruntime_malloc_libc_exn"
extern fun heap_free(p: ptr): void = "mac#atsruntime_mfree_libc"

implement main0() = let
    val keep = heap_new(i2sz(24))
    val p = heap_new(i2sz(24))
    val () = heap_free(p)
    val () = heap_free(p)
    val () = heap_free(keep)
in
    println!("durmadi")
end
