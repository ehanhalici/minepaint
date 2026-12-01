// G25: kasitli sizinti (kutulu ref hic serbest birakilmaz; G08'in anlattigi GC'siz sizinti) kapanista
// mem_live satirinda gorunmeli; MINEPAINT_MEMCHECK=2 ayrica blogun dokumunu yazar.
// beklenen-rc: 0
// beklenen: "event":"mem_live_block","bytes":4,.*\n.*"event":"mem_live","blocks":1,"bytes":4\}
// ortam: MINEPAINT_MEMCHECK=2
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/mem_io.sats"
staload "sys/effect_root.sats"

implement main0() = let
    val (logio, clk, fsio | ()) = env_open()
    val r = ref<int>(41)
    val () = !r := !r + 1
in
    env_close(logio, clk, fsio |)
end
