/* tests/canvas/gl_record.h: kaydedici GL'in (gl_record.c) sayaci. */
#ifndef MINEPAINT_GL_RECORD_H
#define MINEPAINT_GL_RECORD_H
extern long gl_record_calls, gl_record_translates, gl_record_bad_translates;
extern int gl_record_mute;

/* glCopyTexSubImage2D gunlugu (geri al denetimleri): cagri aninda bagli okuma FBO'su ve hedef doku ile birlikte. Izi
   DEGISTIRMEZ. gl_copy_n sifirlamadan beri toplam kopya sayisidir; gunluge ilk GL_COPY_LOG_CAP kopya yazilir. */
#define GL_COPY_LOG_CAP 49152 /* 3 x PATCH_CAP (16384): en buyuk takas */
typedef struct { unsigned fbo, tex; int xo, yo, x, y, w, h; } gl_copy_t;
extern gl_copy_t gl_copy_log[GL_COPY_LOG_CAP];
extern long gl_copy_n;
void gl_copy_reset(void);
#endif
