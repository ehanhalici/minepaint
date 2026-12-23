/* tests/os/fake/fake_fs.h: sahte isletim sisteminin test yuzu (fake_fs.c). */
#ifndef FAKE_FS_H
#define FAKE_FS_H
enum { FK_MKDIR, FK_OPEN_R, FK_OPEN_W, FK_PUT, FK_GETS, FK_SYNC, FK_CLOSE, FK_REMOVE, FK_REPLACE, FK_KINDS };
#define FK_CAP 8192
typedef struct { int there, len; char s[FK_CAP]; } fk_text;
extern const char *fk_root;            /* ayar dizini; "" = bilinmiyor */
extern int fk_calls, fk_kind[1024];    /* yapilan dosya cagrilari, sirasiyla */
extern int fk_fail_a, fk_fail_b;       /* basarisiz olacak cagrilarin sirasi (0'dan; -1 = yok) */
extern int fk_capacity;                /* disk: tutulabilecek bayt */
extern int fk_opened;                  /* acik tutamac sayisi */
extern void (*fk_after)(void);         /* her cagridan sonra (guc kesintisi denetimi) */
extern char fk_logged[4096];
void fk_start(void);                   /* sayaclari ve gunlugu sifirlar; dosyalar kalir */
void fk_wipe(void);
void fk_store(const char *path, const char *s);   /* diske inmis dosya koyar */
fk_text fk_live(const char *path);     /* programin gordugu icerik */
fk_text fk_durable(const char *path);  /* guc su an kesilse kalacak icerik */
#endif
