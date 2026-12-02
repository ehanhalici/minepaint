// calloc boyut carpimi tasarsa NULL doner; ATS libc ayiricisi (pats_ccomp_memalloc_libc.h, arac zinciri kodu)
// `exit(ATS): atsruntime_calloc_libc_exn: [calloc] failed.` yazar ve exit(1) cagirir: NULL cagirana ASLA donmez.
// Bu ayni zamanda "tahsis hatasi" yolunun tek simule edilebilir ornegidir (eski N'inci-tahsis kancasi gitti).
// ASan'in kendi ayiricisi tasmada varsayilan olarak durur; allocator_may_return_null=1 onu libc davranisina cevirir.
// beklenen-rc: 1
// beklenen: exit\(ATS\): atsruntime_calloc_libc_exn: \[calloc\] failed\.
// ortam: ASAN_OPTIONS=detect_leaks=1:allocator_may_return_null=1
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

extern fun c_calloc(n: size_t, sz: size_t): ptr = "mac#atsruntime_calloc_libc_exn"

implement main0() = let
    val big = g0uint_pred_size(i2sz(0))
    val half = g0uint_add_size(g0uint_div_size(big, i2sz(2)), i2sz(1))
    val p = c_calloc(half, i2sz(4))
in
    println!("durmadi: ", p)
end
