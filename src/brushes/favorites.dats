#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "brushes/brush_sets.sats"

// favorites: bos set (FAVORITES_N = 0). Indeks tipi natLt(0) bos oldugundan ad/uygulama fonksiyonu yoktur;
// catalog.dats bu grupta her indeksi tipli ret olarak dondurur.
implement favorites_brush_count() = 0
