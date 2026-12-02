// src/gl/glctx_box.sats
// GLX baglami sahipli C tutamacidir: glXCreateContext uretir (`[l:agez]`), glXDestroyContext tuketir (`{l:agz}`);
// NULL tutamac glctx_drop_null ile dusurulur (gl/glx.sats). `assume` YOKTUR; kullanicilar `!GlCtx` odunc alir.
absvtype GlCtxAt(l:addr) = ptr(l)
vtypedef GlCtx = [l:agz] GlCtxAt(l)
