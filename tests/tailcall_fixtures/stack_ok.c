/* T008 fikstur: en agir yol st_root -> st_mid (1024 B) -> st_leaf (4096 B); st_side (64 B) hafif dal. noinline:
   Release (-O3) derlemesinde de cerceveler ayri kalir. Beklenen: yol bu uc islevle baslar, sinir >= 4096 + 1024 +
   RED_ZONE + 3 * RET_ADDR ve iki yapilandirmada da ihlal yok (oz-sinama: scripts/check_tailcall.py). */
__attribute__((noinline)) int st_leaf(int i) { volatile char b[4096]; b[i & 4095] = (char)i; return b[(i + 1) & 4095]; }
__attribute__((noinline)) int st_side(int i) { volatile char b[64]; b[i & 63] = (char)i; return b[0]; }
__attribute__((noinline)) int st_mid(int i) { volatile char b[1024]; b[i & 1023] = (char)i; return st_leaf(b[3]) + 1; }
int st_root(int i) { return st_mid(i) + st_side(i); }
