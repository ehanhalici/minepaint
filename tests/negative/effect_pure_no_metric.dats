// E01/G11: saf (:<>) fonksiyon sonlanmasi kanitlanmamis (:<!ntm>, metriksiz ozyineleme) bir fonksiyonu cagiramaz.
// (Etki kumesinde ntm olmayan metriksiz `fun` zaten TRANS1'de `a termination metric is missing` ile reddedilir; o
// asama check_ast.py'nin jsonize'ini de durdurdugu icin burada ntm'nin cagri yoluyla sizamayacagi sinanir.)
// modul: sys
// beklenen: disallowed effects may be incurred: \[ntm\]
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

// Sonlanmasi kanitlanmamis islev bildirimi (tanimi yok: metriksiz govde G11/check_ast.py tarafindan agacta reddedilir).
extern fun spin(x: int):<!ntm> int

fn bad(x: int):<> int = spin(x)
