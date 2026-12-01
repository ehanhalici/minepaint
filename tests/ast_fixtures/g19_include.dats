// AST fikstur (G19): ATS disi uzantili #include ve kapinin taramadigi dosya. // beklenen: G19@MISSED
// inc_payload.inc regex kapisinin taradigi uzantilarda degildir: icindeki `while` yalniz AST'de gorunur.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "tests/ast_fixtures/inc_payload.inc" // beklenen: G19@MISSED
#include "tests/ast_fixtures/inc_clean.hats"

fn probe_use(n: int): int = probe_hidden(n) + probe_clean(n)
