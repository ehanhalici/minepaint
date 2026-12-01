// src/draw_engine/minepaint_types.hats
// Native ATS2 Type Definitions for MinePaint Engine
#ifndef MINEPAINT_TYPES_HATS
#define MINEPAINT_TYPES_HATS

// Dynamics mapping arena (draw_engine/mapping.dats): her firca yuvasinin her ayari icin bir egri.
#define MAPPING_INPUTS 18
#define MAPPING_CURVE_POINTS 64

// Egri nokta sayisi tipte: 0 (egri yok) ya da [2, MAPPING_CURVE_POINTS] (tek noktali egri tanimsizdir, libmypaint
// ayni kosulu assert eder). Katalog tablolari ve egri arenasi bu tipi saklar: bozuk sayi temsil edilemez.
typedef CurveN = [n:nat | n <= MAPPING_CURVE_POINTS; n != 1] int(n)
// Egri nokta indeksi: [0, MAPPING_CURVE_POINTS).
typedef PointIx = [k:nat | k < MAPPING_CURVE_POINTS] int(k)

#endif
// MINEPAINT_TYPES_HATS
