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

/* Doku dortgeni gunlugu (dikis denetimi): glBegin(GL_QUADS) .. glEnd arasindaki 4 kose (glVertex2f) ve her koseden
   onceki son glTexCoord2f, cagri aninda bagli doku ve karisim durumuyla (glBlendFunc sfactor/dfactor, GL_BLEND acik mi).
   Izi DEGISTIRMEZ; ilk GL_QUAD_LOG_CAP dortgen yazilir. */
#define GL_QUAD_LOG_CAP 8192 /* > MAX_TILES (4096) */
typedef struct { unsigned tex, blend_s, blend_d; int blend_on; float x[4], y[4], s[4], t[4]; } gl_quad_t;
extern gl_quad_t gl_quad_log[GL_QUAD_LOG_CAP];
extern long gl_quad_n;
void gl_quad_reset(void);
#endif
