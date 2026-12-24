/* Fikstur basligi (com_vtbl.c): Direct3D basliginin satir ici sarmalayici kalibi ve ona benzeyen ama uymayan iki islev. */
typedef struct Dev Dev;
typedef struct DevVtbl { int (*Draw)(Dev *, int); } DevVtbl;
struct Dev { const DevVtbl *lpVtbl; int (*raw)(Dev *, int); };
static inline int Dev_Draw(Dev *This, int n) { return This->lpVtbl->Draw(This, n); }  /* COM yontemi: dis kenar */
static inline int Dev_Other(Dev *This, int n) { return This->lpVtbl->Draw(This, n); } /* ad yontemle uyusmaz: dolayli */
static inline int Dev_raw(Dev *This, int n) { return This->raw(This, n); }            /* tablo degil: dolayli */
