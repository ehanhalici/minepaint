/* tests/history/hist_main.c
 * Geri al / yinele defterinin (src/canvas/history_pure.dats) C surucusu: bagimsiz bir C referans modeline karsi
 * deterministik rastgele dizi + hedefli senaryolar + dab blok araligi geometrisi. ATS tarafi sarmalayicilar
 * tests/history/hist_glue.dats'tadir (tests/history/run.sh derler ve baglar).
 *
 * Referans model ayni SPESIFIKASYONU ayri bicimde yazar: kayitlar mantiksal bir dizidir (halka degil), her kaydin
 * yama listesi ve baslangic yuvasi acik saklanir, vurusun aldigi bloklar tile x blok boyunda tam bir damga dizisinde
 * modelin vurus sayaciyla tutulur (gercekte: parca basina isaret sayfasi), sonraki yama yuvasi `base` ile (son kaydin sonu) hesaplanir. Her islemden sonra:
 * len/cursor/pused, her claim/commit sonucu, her undo/redo araligi ve araligin her yamasi (tile, bx, by, yuva, atlas
 * formulu, tile piksel kosesi) karsilastirilir; periyodik olarak tum gecmis geri sarilip ileri sarilarak
 * dogrulanir. Son satir (stderr): `history_tests: total=N fail=F`.
 */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define HIST_CAP 1000
#define PATCH_CAP 16384
#define STAMP_CAP (16384 * 256)

/* --- ATS (hist_glue.dats, history_pure.dats) --- */
void *hist_new(void);
void hist_free(void *h);
void histt_begin(void *h);
int histt_claim(void *h, int tile, int bx, int by);
int histt_room(void *h, int tile, int bx, int by);
void histt_grow(void *h);
int histt_chunks(void *h);
int histt_commit(void *h);
int histt_undo(void *h);
int histt_redo(void *h);
int histt_patch(void *h, int pstart, int k);
int histt_len(void *h);
int histt_cursor(void *h);
int histt_pused(void *h);
int stroke_holds(int cap, int first, int count, int s);
int mark_row_has(unsigned w, int bx);
unsigned mark_row_add(unsigned w, int bx);
void histt_disk(float lx, float ly, float r);
int histt_dab(float x, float y, float soft_r, float hard_r, int hard, int scale, float sx, float sy, int tx, int ty);

/* --- ATS'in cagirdigi geri cagrilar --- */
static struct { int slot, atlas, ax, ay; } g_claim;
static struct { int found, ps, pc; } g_range;
static struct { int slot, tile, bx, by, atlas, ax, ay, px, py; } g_patch;
static struct { int any, bx0, bx1, by0, by1; } g_blocks;
void histc_claim(int slot, int atlas, int ax, int ay) { g_claim.slot = slot; g_claim.atlas = atlas; g_claim.ax = ax; g_claim.ay = ay; }
void histc_range(int found, int ps, int pc) { g_range.found = found; g_range.ps = ps; g_range.pc = pc; }
void histc_patch(int slot, int tile, int bx, int by, int atlas, int ax, int ay, int px, int py) {
  g_patch.slot = slot; g_patch.tile = tile; g_patch.bx = bx; g_patch.by = by;
  g_patch.atlas = atlas; g_patch.ax = ax; g_patch.ay = ay; g_patch.px = px; g_patch.py = py;
}
void histc_blocks(int any, int bx0, int bx1, int by0, int by1) {
  g_blocks.any = any; g_blocks.bx0 = bx0; g_blocks.bx1 = bx1; g_blocks.by0 = by0; g_blocks.by1 = by1;
}

unsigned *histc_page(void);
unsigned *histc_page(void) {
  unsigned *p = malloc(4096 * sizeof *p);
  if (!p) { fputs("sayfa yok\n", stderr); exit(2); }
  memset(p, 0xff, 4096 * sizeof *p);
  return p;
}

/* --- Sayac ve denetim --- */
static long g_total, g_fail;
static int g_printed;
#define CHECK(cond, ...) \
  do { \
    g_total++; \
    if (!(cond)) { \
      g_fail++; \
      if (g_printed < 25) { g_printed++; fprintf(stderr, "FAIL %s:%d: ", __FILE__, __LINE__); fprintf(stderr, __VA_ARGS__); fputc('\n', stderr); } \
    } \
  } while (0)

/* --- PRNG (xorshift64*, sabit tohum) --- */
static uint64_t g_rng = 0x9E3779B97F4A7C15ull;
static uint32_t rnd(void) {
  g_rng ^= g_rng >> 12; g_rng ^= g_rng << 25; g_rng ^= g_rng >> 27;
  return (uint32_t)((g_rng * 0x2545F4914F6CDD1Dull) >> 32);
}
static int rn(int n) { return (int)(rnd() % (uint32_t)n); }

/* --- Referans model --- */
typedef struct { int tile, bx, by; } P;
typedef struct { int ps, n; P *p; } E;

static E me[HIST_CAP + 2];
static int mlen, mcur, mbase, msum;      /* kayit sayisi, imlec, son kaydin sonu (yuva), kayit yamalari toplami */
static P *cur;                           /* acik vurusun yamalari */
static int ccount, coverflow;
static unsigned *mark;                   /* blok -> son alan vurus (model sayaci) */
static unsigned mserial;
static void *H;

/* Halka boyu: eldeki parcalar * 256 (ilk parca acilista vardir). g_grant: parca istegine yanit (b_room). */
static int g_cap;
static enum { GRANT_ONE, GRANT_SOME, GRANT_LIMIT } g_grant;
static int g_limit; /* GRANT_LIMIT: en cok parca */
static void m_init(void) {
  mark = calloc(STAMP_CAP, sizeof(unsigned));
  cur = malloc((PATCH_CAP + 2) * sizeof(P));
  if (!mark || !cur) { fputs("model bellegi yok\n", stderr); exit(2); }
  mserial = 1;
}
static void m_free_entry(int i) { free(me[i].p); me[i].p = NULL; }
static void m_drop_front(void) {
  msum -= me[0].n;
  m_free_entry(0);
  memmove(&me[0], &me[1], (size_t)(mlen - 1) * sizeof(E));
  mlen--;
  mcur = mcur > 0 ? mcur - 1 : 0;
}
static void m_clear_all(void) {
  for (int i = 0; i < mlen; i++) m_free_entry(i);
  mlen = mcur = msum = mbase = 0;
}
static void m_begin(void) { ccount = 0; coverflow = 0; mserial++; }
/* 0 skip, 1 overflow, 2 slot (slot = *slot) */
static int m_claim(int t, int bx, int by, int *slot) {
  int idx = t * 256 + by * 16 + bx;
  if (mark[idx] == mserial) return 0;
  if (coverflow) return 1;
  if (ccount == 0 && mlen > mcur) {
    mbase = mcur > 0 ? (me[mcur - 1].ps + me[mcur - 1].n) % g_cap : me[0].ps;
    for (int i = mcur; i < mlen; i++) { msum -= me[i].n; m_free_entry(i); }
    mlen = mcur;
  }
  if (msum + ccount == g_cap) {
    if (mlen > 0) m_drop_front();
    else { coverflow = 1; return 1; }
  }
  *slot = (mbase + ccount) % g_cap;
  cur[ccount].tile = t; cur[ccount].bx = bx; cur[ccount].by = by;
  ccount++;
  mark[idx] = mserial;
  return 2;
}
static int m_commit(void) {
  if (coverflow) { m_clear_all(); ccount = 0; coverflow = 0; return 2; }
  if (ccount == 0) return 0;
  if (mlen == HIST_CAP) m_drop_front();
  me[mlen].ps = mbase % g_cap;
  me[mlen].n = ccount;
  me[mlen].p = malloc((size_t)ccount * sizeof(P));
  memcpy(me[mlen].p, cur, (size_t)ccount * sizeof(P));
  mlen++;
  mcur = mlen;
  msum += ccount;
  mbase = (mbase + ccount) % g_cap;
  ccount = 0;
  return 1;
}
static int m_undo(void) { if (ccount > 0 || mcur == 0) return -1; mcur--; return mcur; }
static int m_redo(void) { if (ccount > 0 || mcur >= mlen) return -1; return mcur++; }

/* --- Gercek + model birlikte --- */
static void check_state(const char *what) {
  CHECK(histt_len(H) == mlen, "%s: len %d != %d", what, histt_len(H), mlen);
  CHECK(histt_cursor(H) == mcur, "%s: cursor %d != %d", what, histt_cursor(H), mcur);
  CHECK(histt_pused(H) == msum + ccount, "%s: pused %d != %d", what, histt_pused(H), msum + ccount);
}
static void check_atlas(int slot, int atlas, int ax, int ay, const char *what) {
  CHECK(atlas == slot / 4096, "%s: atlas", what);
  CHECK(ax == (slot % 64) * 64, "%s: ax", what);
  CHECK(ay == ((slot / 64) % 64) * 64, "%s: ay", what);
}
static int b_begin(void) { histt_begin(H); m_begin(); check_state("begin"); return 0; }
/* Kabugun claim'den onceki adimi (canvas/dab_surface.dats claim_block): istek tam olarak, kullanilan bolge eldeki
   parcalarin sonuna dayandiginda, tavan altinda, blok ilk kez alinacakken ve alma yineleme dalini kesmeyecekken gelir. */
static void b_room(int t, int bx, int by) {
  int first = mlen > 0 ? me[0].ps : mbase, used = msum + ccount, have = g_cap / 256;
  int fresh = mark[t * 256 + by * 16 + bx] != mserial && !coverflow;
  int want = have < 64 && first + used == g_cap && fresh && !(ccount == 0 && mcur < mlen);
  int r = histt_room(H, t, bx, by);
  CHECK(r == have + (want ? 1000 : 0), "room %d != %d%s", r, have, want ? " + istek" : "");
  if (!want) return;
  int got = g_grant == GRANT_SOME ? rn(2) : g_grant == GRANT_LIMIT ? have < g_limit : 1;
  if (!got) return;
  histt_grow(H);
  CHECK(histt_chunks(H) == have + 1, "bir parca buyudu: %d", histt_chunks(H));
  /* bolge sarmamistir: yeni son, eski sonun hemen ardidir */
  mbase = first + msum;
  g_cap += 256;
}
static int b_claim(int t, int bx, int by) {
  int slot = -1;
  b_room(t, bx, by);
  int mk = m_claim(t, bx, by, &slot);
  int rk = histt_claim(H, t, bx, by);
  CHECK(rk == mk, "claim kind %d != %d (tile %d bx %d by %d)", rk, mk, t, bx, by);
  if (rk == 2 && mk == 2) {
    CHECK(g_claim.slot == slot, "claim slot %d != %d", g_claim.slot, slot);
    check_atlas(g_claim.slot, g_claim.atlas, g_claim.ax, g_claim.ay, "claim");
  }
  check_state("claim");
  return rk;
}
static int b_commit(void) {
  int mk = m_commit();
  int rk = histt_commit(H);
  CHECK(rk == mk, "commit kind %d != %d", rk, mk);
  check_state("commit");
  return rk;
}
static void check_entry(int mi, const char *what) {
  CHECK(g_range.found == 1, "%s: found", what);
  CHECK(g_range.ps == me[mi].ps && g_range.pc == me[mi].n, "%s: aralik (%d,%d) != (%d,%d)", what, g_range.ps,
        g_range.pc, me[mi].ps, me[mi].n);
  if (g_range.ps != me[mi].ps || g_range.pc != me[mi].n) return;
  for (int k = 0; k < me[mi].n; k++) {
    int ok = histt_patch(H, g_range.ps, k);
    CHECK(ok == 1, "%s: patch_at", what);
    int slot = (me[mi].ps + k) % g_cap;
    CHECK(g_patch.slot == slot, "%s: patch slot %d != %d", what, g_patch.slot, slot);
    CHECK(g_patch.tile == me[mi].p[k].tile && g_patch.bx == me[mi].p[k].bx && g_patch.by == me[mi].p[k].by,
          "%s: patch (%d,%d,%d) != (%d,%d,%d) k=%d", what, g_patch.tile, g_patch.bx, g_patch.by, me[mi].p[k].tile,
          me[mi].p[k].bx, me[mi].p[k].by, k);
    check_atlas(slot, g_patch.atlas, g_patch.ax, g_patch.ay, what);
    CHECK(g_patch.px == me[mi].p[k].bx * 64 && g_patch.py == me[mi].p[k].by * 64, "%s: px/py", what);
  }
}
static int b_undo(void) {
  int mi = m_undo();
  int rf = histt_undo(H);
  CHECK(rf == (mi >= 0), "undo found %d != %d", rf, mi >= 0);
  if (rf && mi >= 0) check_entry(mi, "undo");
  else CHECK(g_range.ps == 0 && g_range.pc == 0, "undo: NoEntry degerleri");
  check_state("undo");
  return rf;
}
static int b_redo(void) {
  int mi = m_redo();
  int rf = histt_redo(H);
  CHECK(rf == (mi >= 0), "redo found %d != %d", rf, mi >= 0);
  if (rf && mi >= 0) check_entry(mi, "redo");
  else CHECK(g_range.ps == 0 && g_range.pc == 0, "redo: NoEntry degerleri");
  check_state("redo");
  return rf;
}
/* Tum gecmisi geri sar, ileri sar (kayitlar ve yamalar dogrulanir), imleci geri koy. */
static void sweep(void) {
  int c0 = mcur, n = 0;
  while (b_undo()) n++;
  CHECK(n == c0, "sweep: geri alinabilir kayit %d != %d", n, c0);
  int m = 0;
  while (b_redo()) m++;
  CHECK(m == mlen, "sweep: yinelenebilir kayit %d != %d", m, mlen);
  for (int i = 0; i < mlen - c0; i++) b_undo();
  CHECK(mcur == c0, "sweep: imlec geri konmadi");
}

/* --- Rastgele dizi --- */
static void claim_random(int tilespace, int *recent, int *nrecent) {
  int t, bx, by;
  if (*nrecent > 0 && rn(4) == 0) {
    int j = rn(*nrecent) * 3;
    t = recent[j]; bx = recent[j + 1]; by = recent[j + 2];
  } else {
    t = rn(tilespace); bx = rn(16); by = rn(16);
    if (*nrecent < 64) { recent[*nrecent * 3] = t; recent[*nrecent * 3 + 1] = bx; recent[*nrecent * 3 + 2] = by; (*nrecent)++; }
    else { int j = rn(64) * 3; recent[j] = t; recent[j + 1] = bx; recent[j + 2] = by; }
  }
  b_claim(t, bx, by);
}

static void random_run(long nops) {
  int open = 0, recent[64 * 3], nrecent = 0;
  int tilespace = 16384, claim_pct = 70;
  for (long op = 0; op < nops; op++) {
    if (op % 4000 == 0) {
      static const int TS[] = {2, 6, 16384, 40, 16384};
      static const int CP[] = {70, 95, 80, 97, 55};
      int ph = rn(5);
      tilespace = TS[ph]; claim_pct = CP[ph];
      nrecent = 0;
    }
    if (op % 9973 == 0 && ccount == 0) sweep();
    int r = rn(100);
    if (!open) {
      if (r < 45) { b_begin(); open = 1; nrecent = 0; }
      else if (r < 75) b_undo();
      else if (r < 98) b_redo();
      else { b_begin(); open = 1; }
    } else if (r < claim_pct) {
      claim_random(tilespace, recent, &nrecent);
    } else {
      int q = rn(100);
      if (q < 55) { b_commit(); open = 0; }
      else if (q < 66) b_undo();
      else if (q < 77) b_redo();
      else if (q < 92) { b_begin(); nrecent = 0; }   /* commit etmeden yeniden basla: onceki yamalar geri verilir */
      else if (q < 93 && ccount > 0) {                /* dev vurus: havuz tasar */
        for (int i = 0; i < PATCH_CAP + 50; i++) b_claim(rn(16384), rn(16), rn(16));
        b_commit(); open = 0;
      } else b_commit(), open = 0;
    }
  }
  if (open) b_commit();
  sweep();
}

/* --- Hedefli senaryolar --- */
static void reset_with(void) {
  histt_begin(H); m_begin();         /* acik vurusu birak */
  m_clear_all();
  hist_free(H);
  H = hist_new();
  g_cap = 256;
  ccount = coverflow = 0;
  memset(mark, 0, STAMP_CAP * sizeof(unsigned));
  mserial = 1;
}
static void reset_all(void) { g_grant = GRANT_ONE; reset_with(); }
static void stroke_of(int first_tile, int nblocks) {
  b_begin();
  for (int i = 0; i < nblocks; i++) b_claim((first_tile + i / 256) % 16384, (i / 16) % 16, i % 16);
}

static void test_boundaries(void) {
  reset_all();
  CHECK(b_undo() == 0, "bos: undo NoEntry");
  CHECK(b_redo() == 0, "bos: redo NoEntry");
  CHECK(b_commit() == 0, "bos: commit CommitNone");
  b_begin();
  CHECK(b_commit() == 0, "sifir claim: CommitNone");
  b_begin(); b_claim(1, 0, 0); b_commit();
  CHECK(histt_len(H) == 1 && histt_cursor(H) == 1, "1 kayit");
  CHECK(b_undo() == 1, "undo 1");
  CHECK(b_undo() == 0, "undo sinirda NoEntry");
  CHECK(b_redo() == 1, "redo 1");
  CHECK(b_redo() == 0, "redo sinirda NoEntry");
  /* aralik disi argumanlar tipli ayristiricida reddedilir */
  CHECK(histt_claim(H, -1, 0, 0) == -1 && histt_claim(H, 16384, 0, 0) == -1, "tile aralik disi");
  CHECK(histt_claim(H, 0, 16, 0) == -1 && histt_claim(H, 0, 0, -1) == -1, "blok aralik disi");
  CHECK(histt_patch(H, PATCH_CAP, 0) == 0 && histt_patch(H, 0, PATCH_CAP) == 0, "patch aralik disi");
  /* ayni blok ayni vurusta ikinci kez: Skip; yeni vurusta yeniden alinir */
  b_begin();
  CHECK(b_claim(5, 3, 4) == 2, "ilk claim");
  CHECK(b_claim(5, 3, 4) == 0, "tekrar claim Skip");
  b_commit();
  b_begin();
  CHECK(b_claim(5, 3, 4) == 2, "yeni vurusta yeniden Slot");
  b_commit();
  /* vurus acikken undo/redo NoEntry */
  b_begin(); b_claim(9, 1, 1);
  CHECK(b_undo() == 0 && b_redo() == 0, "vurus acikken undo/redo NoEntry");
  b_commit();
  CHECK(histt_len(H) == 4 && histt_cursor(H) == 4, "dort kayit");
  sweep();
}

static void test_ring_wrap(void) {
  reset_all();
  for (int i = 0; i < HIST_CAP; i++) { b_begin(); b_claim(i, 0, 0); CHECK(b_commit() == 1, "commit %d", i); }
  CHECK(histt_len(H) == HIST_CAP && histt_cursor(H) == HIST_CAP && histt_pused(H) == HIST_CAP, "tam 1000");
  sweep();
  /* 1001. commit: en eski kayit dusurulur */
  b_begin(); b_claim(5000, 1, 1); CHECK(b_commit() == 1, "1001. commit");
  CHECK(histt_len(H) == HIST_CAP && histt_cursor(H) == HIST_CAP && histt_pused(H) == HIST_CAP, "1001. sonrasi 1000");
  int n = 0;
  int first_tile = -1;
  while (b_undo()) {
    n++;
    if (n == 1) { histt_patch(H, g_range.ps, 0); CHECK(g_patch.tile == 5000, "en yeni kayit 5000"); }
    histt_patch(H, g_range.ps, 0);
    first_tile = g_patch.tile;
  }
  CHECK(n == HIST_CAP, "geri alinabilir 1000, bulunan %d", n);
  CHECK(first_tile == 1, "en eski kalan kayit tile 1 (tile 0 dusti), bulunan %d", first_tile);
  CHECK(histt_undo(H) == 0, "dipte NoEntry");
  /* birkac tur daha: halka cok kez sarar */
  for (int i = 0; i < 2500; i++) { b_begin(); b_claim(100 + i, i % 16, 3); b_commit(); }
  CHECK(histt_len(H) == HIST_CAP, "sarildi");
  sweep();
}

static void test_redo_cut(void) {
  reset_all();
  for (int i = 0; i < 3; i++) { b_begin(); b_claim(10 + i, 0, 0); b_claim(10 + i, 1, 0); b_commit(); }
  b_undo(); b_undo();
  CHECK(histt_len(H) == 3 && histt_cursor(H) == 1, "iki undo sonrasi");
  /* yama almayan vurus yinelemeyi KESMEZ */
  b_begin();
  CHECK(histt_len(H) == 3, "begin kesmez");
  CHECK(b_commit() == 0, "sifir claim CommitNone");
  CHECK(histt_len(H) == 3 && histt_cursor(H) == 1, "yinelenebilir kayitlar duruyor");
  CHECK(b_redo() == 1, "redo hala calisir");
  CHECK(g_range.pc == 2, "redo araligi");
  b_undo();
  /* ilk gercek claim keser */
  b_begin();
  CHECK(histt_len(H) == 3, "begin sonrasi hala 3");
  CHECK(b_claim(99, 2, 2) == 2, "ilk claim");
  CHECK(histt_len(H) == 1 && histt_cursor(H) == 1, "ilk claim yinelemeyi kesti");
  CHECK(histt_pused(H) == 3, "pused = kalan 2 + 1");
  CHECK(b_commit() == 1, "commit");
  CHECK(histt_len(H) == 2 && histt_cursor(H) == 2, "yeni kayit eklendi");
  CHECK(b_redo() == 0, "yinelenecek kalmadi");
  /* Skip olan ilk claim kesme yapmaz: ayni blogu ikinci kez almak ayni vurusta Skip */
  b_undo();
  b_begin();
  b_claim(7, 7, 7);
  CHECK(b_claim(7, 7, 7) == 0, "Skip");
  b_commit();
  sweep();
  /* sifira kesme: tum kayitlar undo edilmis */
  while (b_undo()) {}
  b_begin(); b_claim(3, 3, 3);
  CHECK(histt_len(H) == 0 && histt_pused(H) == 1, "sifira kesildi");
  b_commit();
  CHECK(histt_len(H) == 1 && histt_cursor(H) == 1, "tek kayit");
  sweep();
}

static void test_pool_eviction(void) {
  reset_all();
  /* 4 kayit x 4096 yama = 16384 (havuz tam dolu) */
  for (int s = 0; s < 4; s++) { stroke_of(s * 16, 4096); CHECK(b_commit() == 1, "dolgu %d", s); }
  CHECK(histt_len(H) == 4 && histt_pused(H) == PATCH_CAP, "havuz dolu");
  /* 5. vurus: ilk claim en eski kaydi atar */
  b_begin();
  CHECK(b_claim(200, 0, 0) == 2, "claim havuz dolu iken Slot (en eski atildi)");
  CHECK(histt_len(H) == 3 && histt_cursor(H) == 3 && histt_pused(H) == PATCH_CAP - 4096 + 1, "bir kayit atildi");
  for (int i = 1; i < 4096; i++) b_claim(200 + i / 256, (i / 16) % 16, i % 16);
  CHECK(histt_len(H) == 3 && histt_pused(H) == PATCH_CAP, "tekrar dolu");
  b_claim(300, 0, 0);
  CHECK(histt_len(H) == 2 && histt_cursor(H) == 2, "ikinci en eski atildi");
  CHECK(b_commit() == 1, "commit");
  CHECK(histt_len(H) == 3, "kayit eklendi");
  sweep();
  /* undo edilmis kayitlarin yamalari da eski sirayla atilir: imlec 0'a iner */
  while (b_undo()) {}
  b_begin();
  b_claim(400, 0, 0);
  CHECK(histt_len(H) == 0, "undo sonrasi claim hepsini kesti");
  b_commit();
  sweep();
  /* undo edilmis kayitlar varken havuz dolarsa: imlec en eskiyle birlikte azalir */
  reset_all();
  for (int s = 0; s < 4; s++) { stroke_of(s * 16, 4096); b_commit(); }
  b_undo();                                     /* kayit 4 geri alindi (imlec 3) */
  b_begin();
  b_claim(700, 0, 0);                           /* keser (len 3) ve havuz 12289: yer var */
  CHECK(histt_len(H) == 3 && histt_pused(H) == 3 * 4096 + 1, "kesme + yer var");
  for (int i = 1; i < 4096 + 100; i++) b_claim(700 + i / 256, (i / 16) % 16, i % 16);
  b_commit();
  sweep();
}

static void test_overflow(void) {
  reset_all();
  for (int s = 0; s < 3; s++) { b_begin(); b_claim(s, 0, 0); b_claim(s, 1, 0); b_commit(); }
  b_undo();
  b_begin();
  int slots = 0, ovs = 0;
  for (int i = 0; i < PATCH_CAP + 200; i++) {
    int k = b_claim(i / 256, (i / 16) % 16, i % 16);
    if (k == 2) slots++; else if (k == 1) ovs++;
  }
  CHECK(slots == PATCH_CAP, "tam PATCH_CAP yama alindi: %d", slots);
  CHECK(ovs == 200, "geri kalan ClaimOverflow: %d", ovs);
  CHECK(histt_len(H) == 0 && histt_pused(H) == PATCH_CAP, "tasmada eski kayitlar atilmisti");
  CHECK(b_claim(0, 0, 0) == 0, "zaten alinan blok Skip kalir");
  CHECK(b_undo() == 0 && b_redo() == 0, "tasan vurus acikken NoEntry");
  CHECK(b_commit() == 2, "CommitOverflow");
  CHECK(histt_len(H) == 0 && histt_cursor(H) == 0 && histt_pused(H) == 0, "gecmis temizlendi");
  CHECK(b_undo() == 0 && b_redo() == 0, "temizlik sonrasi NoEntry");
  /* temizlikten sonra normal calisir */
  b_begin(); b_claim(1, 1, 1); CHECK(b_commit() == 1, "tasmadan sonra commit");
  sweep();
  /* tasan vurustan sonra commit'siz begin: yamalar geri verilir */
  b_begin();
  for (int i = 0; i < PATCH_CAP + 5; i++) b_claim(i / 256, (i / 16) % 16, i % 16);
  b_begin();
  CHECK(histt_pused(H) == msum, "begin tasan vurusu geri verdi");
  b_claim(8, 8, 8);
  b_commit();
  sweep();
  /* tam PATCH_CAP yamalik vurus tasmaz */
  reset_all();
  b_begin();
  for (int i = 0; i < PATCH_CAP; i++) b_claim(i / 256, (i / 16) % 16, i % 16);
  CHECK(b_commit() == 1 && histt_pused(H) == PATCH_CAP, "tam doluluk tasma degildir");
  sweep();
}

/* Isaret satiri ve vurus araligi (saf islevler): dogrudan tanimla karsilastirma. */
static void test_marks(void) {
  for (int i = 0; i < 20000; i++) {
    unsigned w = rnd() & 0xffff;
    int b = rn(16), c = rn(16);
    CHECK(mark_row_has(w, b) == (int)(w >> b & 1), "row_has");
    CHECK(mark_row_has(mark_row_add(w, b), c) == (b == c || (w >> c & 1)), "row_add");
  }
  for (int i = 0; i < 20000; i++) {
    int cap = 256 * (1 + rn(4)), first = rn(cap), count = rn(cap + 1), s = rn(cap), in = 0;
    for (int k = 0; k < count; k++) in |= (first + k) % cap == s;
    CHECK(stroke_holds(cap, first, count, s) == in, "stroke_holds");
  }
  /* ayni yuvalar baska tile'larla yeniden kullanilir: eski isaret gorunmez */
  reset_all();
  g_grant = GRANT_LIMIT; g_limit = 1;
  for (int i = 0; i < 300; i++) {
    b_begin();
    for (int k = 0; k < 100; k++) { b_claim((i + k) % 7, k % 16, i % 16); b_claim((i + k) % 7, k % 16, i % 16); }
    b_commit();
  }
  /* bir vurus, her tile'dan bir blok: ev sayisi havuz boyu kadar */
  b_begin();
  for (int t = 0; t < 256; t++) CHECK(b_claim(t * 64, t % 16, 5) == 2, "tile basina bir blok");
  for (int t = 0; t < 256; t++) CHECK(b_claim(t * 64, t % 16, 5) == 0, "hepsi alinmis");
  CHECK(b_commit() == 1, "havuz boyu vurus");
  sweep();
}

/* Bellek ilk parcadan sonra hic gelmezse: halka basa sarar, yeni degisiklik en eskinin yerine yazilir. */
static void test_small_ring(void) {
  g_grant = GRANT_LIMIT; g_limit = 1;
  reset_with();
  for (int i = 0; i < 200; i++) {
    stroke_of(i, 30);
    CHECK(b_commit() == 1, "her vurus kaydedilir");
    CHECK(histt_len(H) == (i < 8 ? i + 1 : 8), "256 / 30 = 8 kayit kalir: %d", histt_len(H));
  }
  CHECK(histt_chunks(H) == 1, "tek parca");
  for (int i = 199; i > 191; i--) {
    CHECK(b_undo() == 1 && histt_patch(H, g_range.ps, 0) == 1 && g_patch.tile == i, "en yeniden geriye: %d", g_patch.tile);
  }
  CHECK(b_undo() == 0, "daha eskiler ezildi");
  /* bellek sonra gelirse halka yeniden buyur */
  g_grant = GRANT_ONE;
  for (int i = 0; i < 100; i++) { stroke_of(i, 30); b_commit(); }
  CHECK(histt_len(H) == 100 && histt_chunks(H) > 1, "bellek gelince buyur: %d", histt_len(H));
  sweep();
}

/* --- Dab blok araligi --- */
static int blk(double v) {
  int k = (int)floor(v);
  if (k < 0) k = 0;
  if (k > 1023) k = 1023;
  return k / 64;
}
/* ref: merkez (lx, ly), yaricap r, etrafindaki bbox [x0,x1]x[y0,y1] disk icin piksel kapsami (kapsama) */
static void check_axis_cover(int lo_blk, int hi_blk, double lo, double hi, const char *what) {
  /* piksel merkezi [lo, hi] icinde olan piksel p: p in [floor(lo) - 1, floor(hi)] ve tile icinde */
  if (hi < 0 || lo >= 1024) return;
  int need_lo = blk(floor(lo) - 1), need_hi = blk(floor(hi));
  CHECK(lo_blk <= need_lo && hi_blk >= need_hi, "%s: kapsama [%d,%d] gerekli [%d,%d]", what, lo_blk, hi_blk, need_lo, need_hi);
}
static int near64(double v) {
  double m = fmod(fabs(v), 64.0);
  return m < 1e-2 || m > 64.0 - 1e-2;
}
static void check_disk(double lx, double ly, double r, const char *what) {
  int any = g_blocks.any;
  double lox = lx - r, hix = lx + r, loy = ly - r, hiy = ly + r;
  int hits = hix >= 0 && lox < 1024 && hiy >= 0 && loy < 1024;
  if (hits) CHECK(any == 1, "%s: disk tile'a deger ama any = 0 (lx %g ly %g r %g)", what, lx, ly, r);
  int far = hix + 2 < -0.01 || lox - 2 > 1024.01 || hiy + 2 < -0.01 || loy - 2 > 1024.01;
  if (far) CHECK(any == 0, "%s: disk uzak ama any = 1", what);
  if (!any) return;
  check_axis_cover(g_blocks.bx0, g_blocks.bx1, lox, hix, what);
  check_axis_cover(g_blocks.by0, g_blocks.by1, loy, hiy, what);
  /* siki: kapsama + kenar payi (2 piksel) + kayan nokta payindan fazlasi yok */
  double eps = 1e-2 + 1e-5 * (fabs(lx) + fabs(ly) + r);
  if (!near64(lox - 2) && !near64(hix + 2) && !near64(loy - 2) && !near64(hiy + 2)) {
    CHECK(g_blocks.bx0 == blk(lox - 2) || (lox - 2 < 0 && g_blocks.bx0 == 0), "%s: bx0 %d beklenen %d", what, g_blocks.bx0, blk(lox - 2));
    CHECK(g_blocks.bx1 == blk(hix + 2) || (hix + 2 >= 1024 && g_blocks.bx1 == 15), "%s: bx1 %d beklenen %d", what, g_blocks.bx1, blk(hix + 2));
    CHECK(g_blocks.by0 == blk(loy - 2) || (loy - 2 < 0 && g_blocks.by0 == 0), "%s: by0 %d beklenen %d", what, g_blocks.by0, blk(loy - 2));
    CHECK(g_blocks.by1 == blk(hiy + 2) || (hiy + 2 >= 1024 && g_blocks.by1 == 15), "%s: by1 %d beklenen %d", what, g_blocks.by1, blk(hiy + 2));
  }
  (void)eps;
  CHECK(g_blocks.bx0 >= 0 && g_blocks.bx1 <= 15 && g_blocks.by0 >= 0 && g_blocks.by1 <= 15, "%s: [0,15] disinda", what);
  CHECK(g_blocks.bx0 <= g_blocks.bx1 && g_blocks.by0 <= g_blocks.by1, "%s: ters aralik", what);
}

static void test_disk(void) {
  static const double R[] = {0.5, 1, 3, 10, 31.5, 64, 100, 400, 1500};
  for (int i = 0; i < 40000; i++) {
    double lx = (double)(rn(2500) - 700) + rn(100) / 100.0;
    double ly = (double)(rn(2500) - 700) + rn(100) / 100.0;
    double r = R[rn(9)] * (0.5 + rn(100) / 100.0);
    histt_disk((float)lx, (float)ly, (float)r);
    check_disk((float)lx, (float)ly, (float)r, "disk");
  }
  /* sinir ornekleri */
  histt_disk(512.0f, 512.0f, 0.5f);
  CHECK(g_blocks.any == 1 && g_blocks.bx0 == 7 && g_blocks.bx1 == 8 && g_blocks.by0 == 7 && g_blocks.by1 == 8, "merkez");
  histt_disk(-10.0f, 500.0f, 5.0f);
  CHECK(g_blocks.any == 0, "tile disinda (sol)");
  histt_disk(-6.0f, 500.0f, 5.0f);
  CHECK(g_blocks.any == 1 && g_blocks.bx0 == 0 && g_blocks.bx1 == 0, "kenar payi dahil degiyor");
  histt_disk(1100.0f, 500.0f, 5.0f);
  CHECK(g_blocks.any == 0, "tile disinda (sag)");
  histt_disk(5000.0f, 5000.0f, 1.0e9f);
  CHECK(g_blocks.any == 1 && g_blocks.bx0 == 0 && g_blocks.bx1 == 15 && g_blocks.by0 == 0 && g_blocks.by1 == 15, "dev disk tum tile");
  histt_disk(NAN, 5.0f, 5.0f);
  CHECK(g_blocks.any == 0, "NaN merkez");
  histt_disk(5.0f, 5.0f, NAN);
  CHECK(g_blocks.any == 0, "NaN yaricap");
  histt_disk(5.0f, 5.0f, INFINITY);
  CHECK(g_blocks.any == 1 && g_blocks.bx1 == 15, "sonsuz yaricap");
}

/* Dab komutu: gercek yelpaze koselerinden (donme + olcek) kapsama; siki sinir reach'e gore. */
static void test_dab(void) {
  const double PI = 3.14159265358979323846;
  for (int i = 0; i < 30000; i++) {
    int erase = rn(4) == 0;
    double base = (rn(3) == 0 ? 1 + rn(40) : 1 + rn(300)) * (0.5 + rn(100) / 200.0);
    double soft = erase ? base * 4.0 : base;
    double h = rn(5) == 0 ? (rn(100) / 100.0) * 1.3 : rn(101) / 100.0;       /* sertlik > 1 sert yelpazeyi buyutur */
    int hard = h > 0.001;
    double hardr = soft * h;
    double aspect = rn(3) == 0 ? 1.0 : (rn(2) ? 1.0 + rn(400) / 100.0 : 0.01 + rn(99) / 100.0);
    int scale = 0;
    double sx = 1, sy = 1;
    if (aspect > 1) { scale = 1; sx = 1; sy = 1 / aspect; }
    else if (aspect > 0.001 && aspect < 1) { scale = 1; sx = aspect; sy = 1; }
    double ang = (rn(3600) / 3600.0) * 2 * PI;
    int tx = rn(10), ty = rn(10);
    double x = tx * 1024.0 + rn(2600) - 800 + rn(100) / 100.0;
    double y = ty * 1024.0 + rn(2600) - 800 + rn(100) / 100.0;
    float fx = (float)x, fy = (float)y;
    histt_dab(fx, fy, (float)soft, (float)hardr, hard, scale, (float)sx, (float)sy, tx, ty);
    /* referans: yaricap ust siniri ve gercek koseler */
    double reach = (hard && hardr > soft ? hardr : soft) * (scale ? fmax(1.0, fmax(sx, sy)) : 1.0);
    double lx = (double)fx - tx * 1024.0, ly = ty * 1024.0 + 1024.0 - (double)fy;
    if (!g_blocks.any) {
      /* any = 0 ise gercek koseler tile (+1 piksel) disinda olmali */
      double ex = 1e300, ax = -1e300, ey = 1e300, ay = -1e300;
      for (int f = 0; f < 2; f++) {
        if (f == 1 && !hard) continue;
        double rr = f == 0 ? soft : hardr;
        for (int v = 0; v <= 16; v++) {
          double th = 2 * PI * v / 16;
          double ux = rr * cos(th) * sx, uy = rr * sin(th) * sy;
          double wx = ux * cos(ang) - uy * sin(ang), wy = ux * sin(ang) + uy * cos(ang);
          double px = lx + wx, py = ly - wy;
          ex = fmin(ex, px); ax = fmax(ax, px); ey = fmin(ey, py); ay = fmax(ay, py);
        }
      }
      int miss = ax < -1 || ex > 1025 || ay < -1 || ey > 1025;
      CHECK(miss, "dab: any = 0 ama yelpaze tile'a degiyor (x %g y %g r %g)", x, y, soft);
      continue;
    }
    int bx0 = g_blocks.bx0, bx1 = g_blocks.bx1, by0 = g_blocks.by0, by1 = g_blocks.by1;
    /* kapsama: tum yelpaze koseleri */
    double ex = 1e300, ax = -1e300, ey = 1e300, ay = -1e300;
    for (int f = 0; f < 2; f++) {
      if (f == 1 && !hard) continue;
      double rr = f == 0 ? soft : hardr;
      for (int v = 0; v <= 16; v++) {
        double th = 2 * PI * v / 16;
        double ux = rr * cos(th) * sx, uy = rr * sin(th) * sy;
        double wx = ux * cos(ang) - uy * sin(ang), wy = ux * sin(ang) + uy * cos(ang);
        double px = lx + wx, py = ly - wy;
        ex = fmin(ex, px); ax = fmax(ax, px); ey = fmin(ey, py); ay = fmax(ay, py);
      }
    }
    check_axis_cover(bx0, bx1, ex, ax, "dab x");
    check_axis_cover(by0, by1, ey, ay, "dab y");
    /* siki: ayni dab'in disk karari reach ile ayni olmali */
    histt_disk((float)lx, (float)ly, (float)reach);
    CHECK(g_blocks.any == 1 && g_blocks.bx0 == bx0 && g_blocks.bx1 == bx1 && g_blocks.by0 == by0 && g_blocks.by1 == by1,
          "dab: disk_blocks ile ayni degil");
    check_disk(lx, ly, reach, "dab reach");
  }
}

/* Parca parca buyuyen havuz: istek hep, bazen ya da bir sinira kadar karsilanir; sonuc her adimda modelle aynidir. */
static void test_growth(void) {
  g_grant = GRANT_ONE; reset_with();
  random_run(60000);
  CHECK(g_cap == PATCH_CAP, "buyuyen havuz tavana ulasir: %d", g_cap);
  histt_begin(H); m_begin();
  histt_grow(H);
  CHECK(histt_chunks(H) == 64, "tavanda buyume yok");
  check_state("tavan");
  g_grant = GRANT_SOME; reset_with();
  random_run(60000);
  for (g_limit = 1; g_limit < 5; g_limit++) {
    g_grant = GRANT_LIMIT; reset_with();
    histt_grow(H); /* bolge sonda degil: etkisiz */
    CHECK(histt_chunks(H) == 1, "istenmeyen parca alinmaz");
    random_run(20000);
    CHECK(g_cap == g_limit * 256, "sinirli havuz %d parcada kalir: %d", g_limit, g_cap / 256);
  }
}

int main(void) {
  m_init();
  H = hist_new();
  g_cap = 256;
  CHECK(H != NULL, "hist_new");
  test_boundaries();
  test_ring_wrap();
  test_redo_cut();
  test_pool_eviction();
  test_overflow();
  test_marks();
  test_small_ring();
  reset_all();
  random_run(200000);
  test_growth();
  test_disk();
  test_dab();
  m_clear_all();
  hist_free(H);
  free(mark);
  free(cur);
  fprintf(stderr, "history_tests: total=%ld fail=%ld\n", g_total, g_fail);
  return g_fail == 0 ? 0 : 1;
}
