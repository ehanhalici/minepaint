/* tests/proofs/wide.h
   Kayan nokta KULLANMAYAN tam karsilastirma yardimcilari (fmath_fmod.c): pozitif sonlu float/double bit
   deseninden tamsayi anlamli ve us (M 2^E), __int128 ile us farki bolunerek tam isaret. */
#ifndef MP_WIDE_H
#define MP_WIDE_H
typedef unsigned __int128 u128;

/* bit uzunlugu (0 -> 0), dongusuz ikili arama */
static int blen(u128 a) {
  int n = 0;
  if (a >> 64) { a >>= 64; n += 64; }
  if (a >> 32) { a >>= 32; n += 32; }
  if (a >> 16) { a >>= 16; n += 16; }
  if (a >> 8) { a >>= 8; n += 8; }
  if (a >> 4) { a >>= 4; n += 4; }
  if (a >> 2) { a >>= 2; n += 2; }
  if (a >> 1) { a >>= 1; n += 1; }
  return n + (int)a;
}
/* isaret(A 2^p - B 2^q), A, B < 2^120 */
static int cmp_pow(u128 A, int p, u128 B, int q) {
  if (A == 0 || B == 0) return (A != 0) - (B != 0);
  int la = blen(A) + p, lb = blen(B) + q;
  if (la != lb) return la > lb ? 1 : -1;
  if (p >= q) { A <<= (p - q); } else { B <<= (q - p); }
  return (A > B) - (A < B);
}
/* isaret(P 2^p + Q 2^q - N 2^n), 0 <= Q 2^q <= P 2^p, P, Q, N < 2^120 */
static int sign3(u128 P, int p, u128 Q, int q, u128 N, int n) {
  if (cmp_pow(N, n, P, p + 1) > 0) return -1;            /* N > 2P >= P + Q */
  int c = cmp_pow(P, p, N, n);
  if (c >= 0) return (c > 0 || Q != 0) ? 1 : 0;          /* N <= P: P + Q - N >= Q */
  int m0 = p < n ? p : n;                                /* P < N <= 2P: us farki <= blen farki + 1 */
  u128 D = (N << (n - m0)) - (P << (p - m0));            /* D 2^m0 = N 2^n - P 2^p > 0, tam */
  return cmp_pow(Q, q, D, m0);
}

/* pozitif sonlu float |f| = M 2^E */
static void fdec(float f, u128 *M, int *E) {
  uint32_t u = f_bits(f) & 0x7fffffffu, ex = u >> 23, m = u & 0x7fffffu;
  if (ex == 0) { *M = m; *E = -149; } else { *M = m | 0x800000u; *E = (int)ex - 150; }
}
static void ddec(double f, u128 *M, int *E) {
  uint64_t u = d_bits(f) & 0x7fffffffffffffffull, ex = u >> 52, m = u & 0xfffffffffffffull;
  if (ex == 0) { *M = m; *E = -1074; } else { *M = m | (1ull << 52); *E = (int)ex - 1075; }
}

#endif
