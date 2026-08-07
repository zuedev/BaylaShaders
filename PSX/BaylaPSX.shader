Shader "bayla/PlayStation"
{
    Properties
    {
        _MainTex ("Texture", 2D) = "white" {}
        _Color ("Tint", Color) = (1,1,1,1)
        [Toggle] _EnableVertexColor ("Use Vertex Colors", Float) = 0

        [Toggle] _EnableVertexSnap ("Enable Vertex Snap", Float) = 1
        _SnapResolution ("Snap Resolution", Vector) = (320, 240, 0, 0)

        [Toggle] _EnableAffine ("Enable Affine Texture Warp", Float) = 1

        [Toggle] _EnableCustomFiltering ("Enable Custom Texture Filtering", Float) = 1
        [Enum(Point,0,Bilinear,1)] _FilterMode ("Texture Filter Mode", Float) = 0

        [Toggle] _EnablePixelation ("Enable Texture Pixelation", Float) = 1
        _PixelDensity ("Texture Pixelation (texels)", Range(8, 256)) = 64

        [Toggle] _EnablePosterize ("Enable Posterization", Float) = 1
        _ColorLevels ("Posterize Color Levels", Range(4, 64)) = 32
        [Toggle] _EnableDither ("Enable PS1 Dithering", Float) = 1

        [Toggle] _EnableScanlines ("Enable Scanlines", Float) = 1
        _ScanlineCount ("Scanline Count", Range(50, 1000)) = 240
        _ScanlineIntensity ("Scanline Intensity", Range(0, 1)) = 0.5

        [Toggle] _EnableGouraud ("Per-Vertex (Gouraud) Lighting", Float) = 1
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry" }
        LOD 100

        Pass
        {
            Tags { "LightMode"="ForwardBase" }

            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 3.0
            #pragma multi_compile_fwdbase
            #pragma multi_compile_fog
            #include "UnityCG.cginc"
            #include "AutoLight.cginc"
            #include "Lighting.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;
            float4 _MainTex_TexelSize;
            fixed4 _Color;
            float _EnableVertexColor;

            float _EnableVertexSnap;
            float4 _SnapResolution;

            float _EnableAffine;

            float _EnableCustomFiltering;
            float _FilterMode;

            float _EnablePixelation;
            float _PixelDensity;

            float _EnablePosterize;
            float _ColorLevels;
            float _EnableDither;

            float _EnableScanlines;
            float _ScanlineCount;
            float _ScanlineIntensity;

            float _EnableGouraud;

            struct appdata
            {
                float4 vertex : POSITION;
                float3 normal : NORMAL;
                float2 uv : TEXCOORD0;
                fixed4 color : COLOR;
            };

            struct v2f
            {
                float2 uv : TEXCOORD0;
                float3 worldNormal : TEXCOORD1;
                float3 worldPos : TEXCOORD2;
                LIGHTING_COORDS(3,4)
                UNITY_FOG_COORDS(5)
                float3 uvAffine : TEXCOORD6;   // xy = uv * w, z = w; dividing post-interpolation yields screen-linear (affine) UVs
                fixed3 gouraudDiffuse : TEXCOORD7;
                fixed3 gouraudAmbient : TEXCOORD8;
                fixed4 vertColor : COLOR0;
                float4 pos : SV_POSITION;
            };

            // --- PS1 helper functions ---
            float4 PSXSnap(float4 vertex, float2 resolution)
            {
                float4 snapped = vertex;
                snapped.xyz = vertex.xyz / vertex.w;
                // NDC spans [-1,1], so half the virtual resolution gives whole-pixel steps
                snapped.xy = floor(snapped.xy * resolution * 0.5) / (resolution * 0.5);
                snapped.xyz *= vertex.w;
                return snapped;
            }

            // Nearest-neighbor sample, computed manually so it works regardless of the texture's import Filter Mode
            float2 PSXPointSample(float2 uv, float4 texelSize)
            {
                float2 texel = floor(uv * texelSize.zw) + 0.5;
                return texel * texelSize.xy;
            }

            // Manual bilinear reconstruction, also independent of the texture's import Filter Mode.
            // Sampled at mip 0 - the PS1 had no mipmaps, which causes the authentic distance shimmer.
            fixed4 PSXBilinearSample(sampler2D tex, float2 uv, float4 texelSize)
            {
                float2 texel = uv * texelSize.zw - 0.5;
                float2 texelFloor = floor(texel);
                float2 fracPart = texel - texelFloor;

                float2 uv00 = (texelFloor + 0.5) * texelSize.xy;
                float2 uv10 = (texelFloor + float2(1, 0) + 0.5) * texelSize.xy;
                float2 uv01 = (texelFloor + float2(0, 1) + 0.5) * texelSize.xy;
                float2 uv11 = (texelFloor + float2(1, 1) + 0.5) * texelSize.xy;

                fixed4 c00 = tex2Dlod(tex, float4(uv00, 0, 0));
                fixed4 c10 = tex2Dlod(tex, float4(uv10, 0, 0));
                fixed4 c01 = tex2Dlod(tex, float4(uv01, 0, 0));
                fixed4 c11 = tex2Dlod(tex, float4(uv11, 0, 0));

                return lerp(lerp(c00, c10, fracPart.x), lerp(c01, c11, fracPart.x), fracPart.y);
            }

            float2 PSXPixelate(float2 uv, float density)
            {
                return floor(uv * density) / density;
            }

            float3 PSXQuantize(float3 color, float levels)
            {
                return floor(saturate(color) * (levels - 1.0) + 0.5) / (levels - 1.0);
            }

            // The PS1 GPU's hardware 4x4 dither matrix, applied before truncating to 15-bit color.
            // Offsets are scaled to one quantization step so the pattern tracks _ColorLevels.
            float3 PSXDither(float3 color, float2 pixelPos, float levels)
            {
                static const float ditherTable[16] =
                {
                    -4,  0, -3,  1,
                    2, -2,  3, -1,
                    -3,  1, -4,  0,
                    3, -1,  2, -2
                };
                uint2 p = (uint2)pixelPos % 4;
                return color + ditherTable[p.y * 4 + p.x] / 8.0 / (levels - 1.0);
            }

            // Screen-space CRT scanlines, independent of surface UVs so lines stay fixed on screen
            float PSXScanline(float screenY, float count, float intensity)
            {
                float wave = sin(screenY / _ScreenParams.y * count * 6.28318530718) * 0.5 + 0.5;
                return lerp(1.0, wave, intensity);
            }

            v2f vert (appdata v)
            {
                v2f o;
                o.worldPos = mul(unity_ObjectToWorld, v.vertex).xyz;
                o.worldNormal = UnityObjectToWorldNormal(v.normal);

                float4 clipPos = UnityObjectToClipPos(v.vertex);

                if (_EnableVertexSnap > 0.5)
                clipPos = PSXSnap(clipPos, _SnapResolution.xy);

                o.pos = clipPos;
                float2 uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.uv = uv;
                o.uvAffine = float3(uv * clipPos.w, clipPos.w);
                // Meshes without a color attribute read as (0,0,0,0) on some APIs - treat that as white
                o.vertColor = dot(v.color, fixed4(1,1,1,1)) == 0 ? fixed4(1,1,1,1) : v.color;

                // PS1 lighting was computed per vertex only (Gouraud), never per pixel
                float3 n = normalize(o.worldNormal);
                o.gouraudDiffuse = _LightColor0.rgb * max(0, dot(n, normalize(_WorldSpaceLightPos0.xyz)));
                o.gouraudAmbient = ShadeSH9(float4(n, 1));

                TRANSFER_VERTEX_TO_FRAGMENT(o);
                UNITY_TRANSFER_FOG(o, o.pos);
                return o;
            }

            fixed4 frag (v2f i) : SV_Target
            {
                float2 uv = i.uv;
                if (_EnableAffine > 0.5)
                uv = i.uvAffine.xy / max(i.uvAffine.z, 1e-5);

                if (_EnablePixelation > 0.5)
                uv = PSXPixelate(uv, _PixelDensity);

                fixed4 col;
                if (_EnableCustomFiltering > 0.5)
                {
                    if (_FilterMode > 0.5)
                    col = PSXBilinearSample(_MainTex, uv, _MainTex_TexelSize);
                    else
                    col = tex2Dlod(_MainTex, float4(PSXPointSample(uv, _MainTex_TexelSize), 0, 0));
                }
                else
                {
                    col = tex2D(_MainTex, uv);
                }
                col *= _Color;

                if (_EnableVertexColor > 0.5)
                col.rgb *= i.vertColor.rgb;

                float atten = LIGHT_ATTENUATION(i);
                fixed3 lighting;
                if (_EnableGouraud > 0.5)
                {
                    lighting = i.gouraudDiffuse * atten + i.gouraudAmbient;
                }
                else
                {
                    float3 normal = normalize(i.worldNormal);
                    float3 lightDir = normalize(_WorldSpaceLightPos0.xyz);
                    float ndotl = max(0, dot(normal, lightDir));
                    lighting = _LightColor0.rgb * ndotl * atten + ShadeSH9(float4(normal,1));
                }

                col.rgb *= lighting;

                UNITY_APPLY_FOG(i.fogCoord, col);

                if (_EnablePosterize > 0.5)
                {
                    float3 c = col.rgb;
                    if (_EnableDither > 0.5)
                    c = PSXDither(c, i.pos.xy, _ColorLevels);
                    col.rgb = PSXQuantize(c, _ColorLevels);
                }

                if (_EnableScanlines > 0.5)
                col.rgb *= PSXScanline(i.pos.y, _ScanlineCount, _ScanlineIntensity);

                return col;
            }
            ENDCG
        }

        // Optional: cast/receive shadows properly
        Pass
        {
            Tags { "LightMode"="ShadowCaster" }
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_shadowcaster
            #include "UnityCG.cginc"

            struct v2f {
                V2F_SHADOW_CASTER;
            };

            v2f vert(appdata_base v)
            {
                v2f o;
                TRANSFER_SHADOW_CASTER_NORMALOFFSET(o)
                return o;
            }

            fixed4 frag(v2f i) : SV_Target
            {
                SHADOW_CASTER_FRAGMENT(i)
            }
            ENDCG
        }
    }
    FallBack "Diffuse"
}