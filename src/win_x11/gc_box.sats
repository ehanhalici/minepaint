// src/win_x11/gc_box.sats
// Pencerenin X grafik baglami (`GC`): sahipli C tutamaci (win_x11/visual_box.sats VisAt ile ayni desen; `assume` yok).
absvtype GcAt(l:addr) = ptr(l)
vtypedef GcBox = [l:agz] GcAt(l)
