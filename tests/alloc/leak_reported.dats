// Kasitli sizinti (kutulu ref hic serbest birakilmaz; G08'in anlattigi GC'siz sizinti) LeakSanitizer tarafindan
// raporlanmali ve sureci basarisiz yapmali. Bu, "bizim kodumuzdaki sizinti yakalanir" negatif testidir:
// `// lsan-bastirma: evet` ile tests/lsan.supp (yalniz ucuncu taraf kutuphane cerceveleri) ACIKTIR ve sizinti yine de
// raporlanir: bastirma dosyasi ATS koduna ait sizintiyi gizlemez. (Sanitizer cikis kodu 23.)
// beklenen-rc: !0
// beklenen: LeakSanitizer: detected memory leaks
// lsan-bastirma: evet
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/effect_root.sats"

// Sizinti ayri bir islevdedir ve ardindan yigin sifirlanir (-O0'da ayrilan blogun adresi olu bir yigin yuvasinda
// kalabilir; LeakSanitizer yigini muhafazakar tarar ve blogu "erisilebilir" sanabilir).
fun leak(): void = let
    val r = ref<int>(41)
in
    !r := 42
end

fun scrub(): void = let
    var buf = @[int][8192] (0)
in
    ()
end

implement main0() = let
    val (logio, clk, fsio, mio | ()) = env_open()
    val () = leak()
    val () = scrub()
in
    env_close(logio, clk, fsio, mio |)
end
