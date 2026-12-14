// Gecersiz serbest birakma (tahsis edilmemis adres: blok ortasi): eskiden sihirli sayi yakaliyordu (exit 70);
// artik ASan raporlar.
// beklenen-rc: !0
// beklenen: AddressSanitizer: attempting free on address which was not malloc\(\)-ed
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

// uygulamanin ayiricisi (ATS libc ayiricisi; src'de ham tahsis yuzeyi yoktur, test dogrudan baglanir)
extern fun heap_new(sz: size_t): ptr = "mac#atsruntime_malloc_libc_exn"
extern fun heap_free(p: ptr): void = "mac#atsruntime_mfree_libc"

implement main0() = let
    val p = heap_new(i2sz(24))
    val q = ptr_add<char>(p, 8)
    val () = heap_free(q)
in
    println!("durmadi: ", p)
end
