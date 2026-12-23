// Dengeli tahsis/serbest birakma (datavtype, list_vt, arrayptr, Some_vt, kapanis, prelude dizesi, iki Text:
// array_ptr_alloc) ASan + LeakSanitizer altinda temiz bitmeli (sizinti yok: cikis kodu 0, sanitizer satiri yok).
// Eskiden sayan ayiricinin `mem_live blocks=0` iddiasiydi; sizinti denetimi artik LeakSanitizer'in cikis taramasidir.
// beklenen-rc: 0
// beklenen: dengeli: tamam
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/buf.sats"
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
    val (logio, clk, fsio, mio | ()) = env_open()
    val t = Node(Node(Leaf(), 1, Leaf()), 2, Leaf())
    val xs = $list_vt{int}(1, 2, 3)
    val arr = arrayptr_make_elt<int>(i2sz(16), 7)
    val opt = Some_vt(42)
    val k = 5
    (* dogrusal kapanis (yigin disi cloptr): prelude'un *_cloptr tuketicisi onu cagirip serbest birakir;
       cast'siz tipli yol (G01) *)
    (* tamsayi aritmetigi yalniz kanitli islemlerle (G20, scripts/check_tailcall.py T003): k = 5, 5 + 1 = 6 *)
    val f = lam (acc: int, x: &int >> int?!): int =<cloptr1> if x = 1 then k + 1 else acc
    val s = string_append("ab", "cd")
    val txt = text_new(32)
    val txt2 = text_new(256)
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
    val () = text_free(txt2)
    val () = prerrln!("dengeli: tamam")
in
    env_close(logio, clk, fsio, mio |)
end
