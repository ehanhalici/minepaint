// AST fikstur (E01, NTM_CHAIN): selftest bu dosyayi gecici olarak kabuk kumesine ve `e01n_chain`'i NTM_CHAIN'e ekler.
// `ntm` yalniz zincir girdisinde ve tam olarak :<!ntm,!exn,!ref,!wrt> olarak izinlidir; baska her yerde ihlaldir.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

fun e01n_chain(x: int):<!ntm,!exn,!ref,!wrt> void = ()

fun e01n_other(x: int):<!ntm,!exn,!ref,!wrt> void = () // beklenen: E01@MISSED

fn e01n_none(x: int): int = x // beklenen: E01@MISSED

fun e01n_chain_partial(x: int):<!ntm> void = () // beklenen: E01@MISSED
