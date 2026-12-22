/* tests/canvas/gl_record.c
 * Kaydedici GL: canvas GL iz testinin (tests/canvas/run.sh) libGL yerine gecen sahte kutuphanesi.
 *
 * Projenin bagladigi her GL islevi (src/gfx_gl/gl_io.sats: `mac#gl*`; uretilen C bunlari <GL/gl.h> / <GL/glext.h>
 * bildirimleriyle cagirir) burada ayni C imzasiyla tanimlidir (baglama zamani ikamesi; -lGL BAGLANMAZ, yani canvas
 * listede olmayan bir GL simgesi isteseydi baglama basarisiz olurdu). Her cagri stdout'a tek satir yazar: islev adi
 * ve argumanlar TAM BITLERIYLE (float/double `%a`, tamsayi/GLenum ondalik, isaretsiz `%u`). Doku ve FBO adlari
 * deterministiktir (1'den artan iki ayri sayac); GL nesneleri silinmez (baglamla gider). Isaretci argumanlari yalniz
 * NULL olup olmadiklariyla yazilir (adres bitleri calistirmadan calistirmaya degisir).
 * gl_record_mute != 0 iken hicbir sey yazilmaz, yalniz sayilir (dab tavani surucusu: milyonlarca cagri);
 * gl_record_translates / gl_record_bad_translates dab otelemelerini (glTranslatef) ve sonlu olmayanlari sayar.
 */
#include <math.h>
#include <stdio.h>
#ifndef GL_GLEXT_PROTOTYPES
#define GL_GLEXT_PROTOTYPES
#endif
#include <GL/gl.h>
#include <GL/glext.h>

#include "gl_record.h"

static unsigned g_next_tex = 1, g_next_fbo = 1;
long gl_record_calls, gl_record_translates, gl_record_bad_translates;
int gl_record_mute;
gl_copy_t gl_copy_log[GL_COPY_LOG_CAP];
long gl_copy_n;
static GLuint g_bound_fbo, g_bound_tex;
void gl_copy_reset(void) { gl_copy_n = 0; }
gl_quad_t gl_quad_log[GL_QUAD_LOG_CAP];
long gl_quad_n;
static GLenum g_mode;
static int g_quad_k; /* glBegin(GL_QUADS)'tan beri kose sayisi */
static gl_quad_t g_quad;
static GLenum g_blend_s = GL_ONE, g_blend_d = GL_ZERO; /* GL baslangic degerleri */
static int g_blend_on;
static GLfloat g_s, g_t;
void gl_quad_reset(void) { gl_quad_n = 0; }

#define REC(...) (gl_record_calls++, gl_record_mute ? (void)0 : (void)printf(__VA_ARGS__))
#define OUT(...) (gl_record_mute ? (void)0 : (void)printf(__VA_ARGS__))

void glBegin(GLenum mode) {
  g_mode = mode;
  g_quad_k = 0;
  g_quad.tex = g_bound_tex;
  g_quad.blend_s = g_blend_s;
  g_quad.blend_d = g_blend_d;
  g_quad.blend_on = g_blend_on;
  REC("glBegin %u\n", mode);
}
void glBindFramebuffer(GLenum target, GLuint fb) {
  g_bound_fbo = fb;
  REC("glBindFramebuffer %u %u\n", target, fb);
}
void glBindTexture(GLenum target, GLuint tex) {
  g_bound_tex = tex;
  REC("glBindTexture %u %u\n", target, tex);
}
void glBlendFunc(GLenum s, GLenum d) {
  g_blend_s = s;
  g_blend_d = d;
  REC("glBlendFunc %u %u\n", s, d);
}
void glClear(GLbitfield mask) { REC("glClear %u\n", mask); }
void glClearColor(GLfloat r, GLfloat g, GLfloat b, GLfloat a) { REC("glClearColor %a %a %a %a\n", r, g, b, a); }
void glColor3f(GLfloat r, GLfloat g, GLfloat b) { REC("glColor3f %a %a %a\n", r, g, b); }
void glColor4f(GLfloat r, GLfloat g, GLfloat b, GLfloat a) { REC("glColor4f %a %a %a %a\n", r, g, b, a); }
void glCopyTexSubImage2D(GLenum target, GLint level, GLint xoffset, GLint yoffset, GLint x, GLint y, GLsizei w,
                         GLsizei h) {
  if (gl_copy_n < GL_COPY_LOG_CAP) {
    gl_copy_t *c = &gl_copy_log[gl_copy_n];
    c->fbo = g_bound_fbo; c->tex = g_bound_tex; c->xo = xoffset; c->yo = yoffset; c->x = x; c->y = y; c->w = w; c->h = h;
  }
  gl_copy_n++;
  REC("glCopyTexSubImage2D %u %d %d %d %d %d %d %d\n", target, level, xoffset, yoffset, x, y, w, h);
}
void glDisable(GLenum cap) {
  if (cap == GL_BLEND) g_blend_on = 0;
  REC("glDisable %u\n", cap);
}
void glEnable(GLenum cap) {
  if (cap == GL_BLEND) g_blend_on = 1;
  REC("glEnable %u\n", cap);
}
void glEnd(void) {
  if (g_mode == GL_QUADS && g_quad_k == 4) {
    if (gl_quad_n < GL_QUAD_LOG_CAP) gl_quad_log[gl_quad_n] = g_quad;
    gl_quad_n++;
  }
  REC("glEnd\n");
}
void glFramebufferTexture2D(GLenum target, GLenum att, GLenum textarget, GLuint tex, GLint level) {
  REC("glFramebufferTexture2D %u %u %u %u %d\n", target, att, textarget, tex, level);
}
void glGenFramebuffers(GLsizei n, GLuint *ids) {
  GLsizei i;
  REC("glGenFramebuffers %d ->", n);
  for (i = 0; i < n; i++) {
    ids[i] = g_next_fbo++;
    OUT(" %u", ids[i]);
  }
  OUT("\n");
}
void glGenTextures(GLsizei n, GLuint *ids) {
  GLsizei i;
  REC("glGenTextures %d ->", n);
  for (i = 0; i < n; i++) {
    ids[i] = g_next_tex++;
    OUT(" %u", ids[i]);
  }
  OUT("\n");
}
void glLoadIdentity(void) { REC("glLoadIdentity\n"); }
void glMatrixMode(GLenum m) { REC("glMatrixMode %u\n", m); }
void glOrtho(GLdouble l, GLdouble r, GLdouble b, GLdouble t, GLdouble n, GLdouble f) {
  REC("glOrtho %a %a %a %a %a %a\n", l, r, b, t, n, f);
}
void glPointSize(GLfloat sz) { REC("glPointSize %a\n", sz); }
void glPopMatrix(void) { REC("glPopMatrix\n"); }
void glPushMatrix(void) { REC("glPushMatrix\n"); }
void glRotatef(GLfloat a, GLfloat x, GLfloat y, GLfloat z) { REC("glRotatef %a %a %a %a\n", a, x, y, z); }
void glScalef(GLfloat x, GLfloat y, GLfloat z) { REC("glScalef %a %a %a\n", x, y, z); }
void glTexCoord2f(GLfloat s, GLfloat t) {
  g_s = s;
  g_t = t;
  REC("glTexCoord2f %a %a\n", s, t);
}
void glTexImage2D(GLenum target, GLint level, GLint ifmt, GLsizei w, GLsizei h, GLint border, GLenum fmt,
                  GLenum type, const void *pixels) {
  REC("glTexImage2D %u %d %d %d %d %d %u %u %s\n", target, level, ifmt, w, h, border, fmt, type,
      pixels ? "data" : "null");
}
void glTexParameteri(GLenum target, GLenum pname, GLint param) {
  REC("glTexParameteri %u %u %d\n", target, pname, param);
}
void glTranslatef(GLfloat x, GLfloat y, GLfloat z) {
  gl_record_translates++;
  if (!isfinite(x) || !isfinite(y) || !isfinite(z)) gl_record_bad_translates++;
  REC("glTranslatef %a %a %a\n", x, y, z);
}
void glVertex2f(GLfloat x, GLfloat y) {
  if (g_mode == GL_QUADS && g_quad_k < 4) {
    g_quad.x[g_quad_k] = x; g_quad.y[g_quad_k] = y; g_quad.s[g_quad_k] = g_s; g_quad.t[g_quad_k] = g_t;
  }
  if (g_mode == GL_QUADS) g_quad_k++;
  REC("glVertex2f %a %a\n", x, y);
}
void glViewport(GLint x, GLint y, GLsizei w, GLsizei h) { REC("glViewport %d %d %d %d\n", x, y, w, h); }
