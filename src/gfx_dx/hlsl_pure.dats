// src/gfx_dx/hlsl_pure.dats
// SAF: golgelendirici metinleri (hlsl_pure.sats). Koselerin sirasi vert_pure.sats Vert'tedir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gfx_dx/hlsl_pure.sats"

implement hlsl_vertex() =
    "struct P { float4 pos : SV_Position; float2 uv : TEXCOORD0; float4 col : COLOR0; }; P main(float2 pos : POSITION, float2 uv : TEXCOORD0, float4 col : COLOR0) { P o; o.pos = float4(pos, 0.0, 1.0); o.uv = uv; o.col = col; return o; }"

implement hlsl_flat() =
    "float4 main(float4 pos : SV_Position, float2 uv : TEXCOORD0, float4 col : COLOR0) : SV_Target { return col; }"

implement hlsl_textured() =
    "Texture2D tex : register(t0); SamplerState smp : register(s0); float4 main(float4 pos : SV_Position, float2 uv : TEXCOORD0, float4 col : COLOR0) : SV_Target { return tex.Sample(smp, uv) * col; }"
