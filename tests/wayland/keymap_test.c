/* tests/wayland/keymap_test.c: tus haritasi ayristiricisinin (src/win_wl/keymap_pure.dats) olcumu.
 * (a) xkeyboard-config'teki HER duzen ve cesit libxkbcommon ile derlenir, bilesimcinin gonderecegi metin
 *     (xkb_keymap_get_as_string) uygulamanin ayristiricisina verilir ve her tus kodu, grup ve iki seviye icin tus sinifi
 *     libxkbcommon'un kendi cozumuyle karsilastirilir. (b) iki ve dort duzenli haritalar. (c) her uzunlukta kesilmis ve
 *     rastgele bozulmus metin: ASan/UBSan altinda taniyla cikmaz, sonuc tanimlidir (ispat: tests/proofs wl.scan, wl.key_hit).
 * libxkbcommon yalniz burada kullanilir; uygulama baglamaz. */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <xkbcommon/xkbcommon.h>

/* GERCEK ATS girisleri. KeyEnt = {int c0, c1}; KeyHit = {kurucu isaretcisi, int}; KeymapFate 0 = KeymapUsed. */
typedef struct { int c0, c1; } Ent;
typedef struct { void *name; int ch; } Hit;
extern void *wl_keymap_parse(void *b, int n, void *names, void *tab);
extern Hit wl_key_hit(void *tab, unsigned key, unsigned mods, unsigned group);
extern void wl_keymap_us(void *tab);

static unsigned names[256];
static Ent tab[1024];

static int class_of(xkb_keysym_t s) {
  if ((s >= '0' && s <= '9') || (s >= 'a' && s <= 'f') || s == 'z') return (int)s;
  if ((s >= 'A' && s <= 'F') || s == 'Z') return (int)s + 32;
  switch (s) {
    case XKB_KEY_Escape: return 27;
    case XKB_KEY_space: return 32;
    case XKB_KEY_BackSpace: return 8;
    case XKB_KEY_Return: case XKB_KEY_KP_Enter: return 13;
    default: return 0;
  }
}

static long g_keys, g_bad, g_maps, g_fallback;

static int level_class(struct xkb_keymap *km, unsigned code, unsigned grp, unsigned lv) {
  const xkb_keysym_t *syms;
  if (grp >= xkb_keymap_num_layouts_for_key(km, code) || lv >= xkb_keymap_num_levels_for_key(km, code, grp)) return 0;
  int n = xkb_keymap_key_get_syms_by_level(km, code, grp, lv, &syms);
  return n == 1 ? class_of(syms[0]) : 0;
}

static char *check_map(struct xkb_context *ctx, const char *layout, const char *variant) {
  struct xkb_rule_names r = {.rules = "evdev", .model = "pc105", .layout = layout, .variant = variant, .options = ""};
  struct xkb_keymap *km = xkb_keymap_new_from_names(ctx, &r, XKB_KEYMAP_COMPILE_NO_FLAGS);
  if (!km) return NULL;
  /* Iki yazim da: keysym kodla (varsayilan, >= 1.13) ve adla (PRETTY; eski surumler). */
  char *txt = g_maps % 2 ? xkb_keymap_get_as_string(km, XKB_KEYMAP_FORMAT_TEXT_V1)
                         : xkb_keymap_get_as_string2(km, XKB_KEYMAP_FORMAT_TEXT_V1, XKB_KEYMAP_SERIALIZE_PRETTY | XKB_KEYMAP_SERIALIZE_KEEP_UNUSED);
  void *fate = wl_keymap_parse(txt, (int)strlen(txt) + 1, names, tab);
  long bad0 = g_bad;
  g_maps++;
  /* Yedek ancak ve ancak hicbir tusun Shift'siz seviyesi Escape ya da bosluk vermiyorsa (bt, kh duzenleri). */
  int esc = 0, spc = 0;
  for (unsigned c = xkb_keymap_min_keycode(km); c <= 255; c++)
    for (unsigned g = 0; g < 4; g++) { int k = level_class(km, c, g, 0); esc |= k == 27; spc |= k == 32; }
  if (fate != 0) g_fallback++;
  if ((fate == 0) != (esc && spc)) { printf("FAIL %s(%s): yedek karari yanlis\n", layout, variant); g_bad++; }
  for (unsigned c = xkb_keymap_min_keycode(km); c <= 255 && fate == 0; c++)
    for (unsigned g = 0; g < 4; g++) {
      int w0 = level_class(km, c, g, 0), w1 = level_class(km, c, g, 1);
      g_keys++;
      if (tab[c * 4 + g].c0 != w0 || tab[c * 4 + g].c1 != w1) {
        if (g_bad - bad0 < 4) printf("FAIL %s(%s) kod %u grup %u: %d/%d, beklenen %d/%d\n", layout, variant, c, g, tab[c * 4 + g].c0, tab[c * 4 + g].c1, w0, w1);
        g_bad++;
      }
    }
  xkb_keymap_unref(km);
  return txt;
}

static uint64_t rs = 0x9e3779b97f4a7c15ull;
static unsigned rnd(void) { rs ^= rs << 13; rs ^= rs >> 7; rs ^= rs << 17; return (unsigned)(rs >> 32); }

int main(int argc, char **argv) {
  if (argc < 2) return 2;
  struct xkb_context *ctx = xkb_context_new(XKB_CONTEXT_NO_FLAGS);
  if (!ctx) return 2;
  xkb_context_set_log_level(ctx, XKB_LOG_LEVEL_CRITICAL);
  /* evdev.lst: "! layout" ve "! variant" bolumleri */
  FILE *f = fopen(argv[1], "r");
  if (!f) { perror(argv[1]); return 2; }
  char line[512]; int sec = 0;
  while (fgets(line, sizeof line, f)) {
    char a[64], b[64];
    if (line[0] == '!') { sec = strstr(line, "layout") ? 1 : strstr(line, "variant") ? 2 : 0; continue; }
    if (sec == 1 && sscanf(line, " %63s", a) == 1) free(check_map(ctx, a, ""));
    if (sec == 2 && sscanf(line, " %63s %63[^:]:", a, b) == 2) free(check_map(ctx, b, a));
  }
  fclose(f);
  free(check_map(ctx, "us,tr", ","));
  char *four = check_map(ctx, "fr,de,tr,ru", ",,f,");
  /* Kiril tek duzen: z harfi yok; us,ru haritasinda grup 1'de Ctrl+Z oteki duzenden bulunur (KeyUndo = 2). */
  free(check_map(ctx, "us,ru", ","));
  Hit h = wl_key_hit(tab, 44, 4, 1);
  if ((uintptr_t)h.name != 2) { printf("FAIL us,ru grup 1 Ctrl+Z: %p\n", h.name); g_bad++; }
  /* AZERTY: Shift'siz rakam yok, Shift'li rakam yazilir. */
  free(check_map(ctx, "fr", ""));
  if (wl_key_hit(tab, 2, 0, 0).ch != 0 || wl_key_hit(tab, 2, 1, 0).ch != '1') { printf("FAIL fr rakam\n"); g_bad++; }
  /* ABD yedegi gercek us duzeniyle ayni siniflari verir (Shift'siz seviye). */
  free(check_map(ctx, "us", ""));
  Ent us[1024]; memcpy(us, tab, sizeof us); wl_keymap_us(tab);
  for (int c = 0; c < 256; c++) if (tab[c * 4].c0 != us[c * 4].c0) { printf("FAIL us yedegi kod %d: %d, beklenen %d\n", c, tab[c * 4].c0, us[c * 4].c0); g_bad++; }
  printf("keymap: %ld harita (%ld yedek), %ld tus/grup karsilastirildi, %ld fark\n", g_maps, g_fallback, g_keys, g_bad);
  /* (c) bozuk metin: tam boyda ayri tahsis (tasma ASan'e gorunur) */
  int n = (int)strlen(four); long runs = 0;
  for (int k = 0; k < 400; k++, runs++) {
    int m = k < 64 ? k : (int)(rnd() % (unsigned)n);
    char *p = malloc((size_t)m + 1); memcpy(p, four, (size_t)m);
    if (k >= 200) for (int j = 0; j < 40 && m > 0; j++) p[rnd() % (unsigned)m] = (char)rnd();
    wl_keymap_parse(p, m, names, tab);
    for (int i = 0; i < 1024; i++) if (tab[i].c0 < 0 || tab[i].c0 > 127 || tab[i].c1 < 0 || tab[i].c1 > 127) { printf("FAIL bozuk metin sinifi\n"); g_bad++; break; }
    free(p);
  }
  printf("keymap: %ld kesik/bozuk metin islendi\n", runs);
  free(four); xkb_context_unref(ctx);
  printf("keymap_test: fail=%ld\n", g_bad);
  return g_bad != 0;
}
