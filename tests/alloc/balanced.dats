// G25: dengeli tahsis/serbest birakma (datavtype, list_vt, arrayptr, Some_vt, kapanis, prelude dizesi,
// Text/Buf heap_new) sonunda canli ATS blok sayisi 0 olmali. Ara sayac da artmis olmali (sayac gercekten sayiyor).
// beklenen-rc: 0
// beklenen: "event":"mem_live","blocks":0,"bytes":0\}
// ortam: MINEPAINT_MEMCHECK=1
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/buf.sats"
staload "sys/mem_io.sats"
staload "sys/effect_root.sats"

(* agac boyut indeksli: Node(l, x, r) boyutu |l| + |r| + 1; tree_free metrigi boyuttur (G11) *)
datavtype tree(int) =
    | Leaf(0) of ()
    | {m,n:nat} Node(m + n + 1) of (tree(m), int, tree(n))

fun tree_free{s:nat} .<s>. (t: tree(s)): void =
    case+ t of
    | ~Leaf() => ()
    | ~Node(l, _, r) => (tree_free(l); tree_free(r))

implement main0() = let
    val (logio, clk, fsio | ()) = env_open()
    val b0 = mem_live_blocks()
    val t = Node(Node(Leaf(), 1, Leaf()), 2, Leaf())
    val xs = $list_vt{int}(1, 2, 3)
    val arr = arrayptr_make_elt<int>(i2sz(16), 7)
    val opt = Some_vt(42)
    val k = 5
    (* dogrusal kapanis (yigin disi cloptr): prelude'un *_cloptr tuketicisi onu cagirip serbest birakir;
       cast'siz tipli yol (G01) *)
    (* tamsayi aritmetigi yalniz kanitli islemlerle (G20, sys/checked_int.cats baglama kapisi): k = 5, 5 + 1 = 6 *)
    val f = lam (acc: int, x: &int >> int?!): int =<cloptr1> if x = 1 then k + 1 else acc
    val s = string_append("ab", "cd")
    val txt = text_new(32)
    val buf = buf_new{KIND_XEV}(256)
    val b1 = mem_live_blocks()
    val () =
        if b1 - b0 < 9 then (
            prerrln!("sayac artmadi: ", b0, " -> ", b1);
            exit(1)
        )
    val () = tree_free(t)
    val () = list_vt_free(xs)
    val () = arrayptr_free(arr)
    val () = (
        case+ opt of
          ~Some_vt(_) => ()
        | ~None_vt() => ()
    )
    val r = stream_vt_foldleft_cloptr<int><int>(stream_vt_make_sing<int>(1), 0, f)
    val () = assertloc(r = 6)
    val () = strptr_free(s)
    val () = text_free(txt)
    val () = buf_free(buf)
in
    env_close(logio, clk, fsio |)
end
