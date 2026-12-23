// src/gfx_dx/hlsl_pure.sats
// SAF: golgelendiricilerin kaynak metni (acilista D3DCompile ile derlenir). Kose golgelendiricisi koseyi oldugu gibi gecirir:
// donusumler vert_pure'dadir. Renk dokuyla carpilir (GL_MODULATE); dokusuz cizimde yalniz renktir.
typedef Hlsl = [n:nat] string(n)
fun hlsl_vertex():<> Hlsl
fun hlsl_flat():<> Hlsl
fun hlsl_textured():<> Hlsl
