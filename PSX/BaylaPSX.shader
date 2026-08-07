// Recreates the PlayStation 1 look: vertex snap, affine texture warp, per-vertex Gouraud lighting, PS1 dither/posterize, and CRT scanlines, each independently toggleable. Lighting is ForwardBase only (one directional light + SH ambient; no ForwardAdd pass).
Shader "bayla/PlayStation"
{
    Properties
    {
        [HideInInspector] _BPSX_Version ("Version", Vector) = (1, 0, 0, 0) // versioning for future upgrades; not used by the shader itself; formatted as (major, minor, patch, variant)

        [Header(Base)]
        _MainTex ("Texture", 2D) = "white" {}
        _BPSX_Color ("Tint", Color) = (1,1,1,1)
        [Toggle] _BPSX_EnableVertexColor ("Use Vertex Colors", Float) = 0

        [Header(Color Grade)]
        _BPSX_Saturation ("Saturation", Range(-1, 5)) = 1.0 // 0 = grayscale, 1 = unchanged, <0 flips saturated colors to their complement
        _BPSX_Contrast ("Contrast", Range(-1, 5)) = 1.0
        _BPSX_HueShift ("Hue Shift", Range(0, 360)) = 0.0
        [Toggle] _BPSX_ColorGradeTint ("Apply To Tint", Float) = 0 // off = grade only the sampled texture, then multiply by Tint; on = grade the tinted result

        [Header(Geometry)]
        [Toggle] _BPSX_EnableVertexSnap ("Enable Vertex Snap", Float) = 1
        _BPSX_SnapResolution ("Snap Resolution", Vector) = (320, 240, 0, 0) // .xy = virtual screen size in pixels; 320x240 was the PS1's most common video mode
        [Toggle] _BPSX_EnableAffine ("Enable Affine Texture Warp", Float) = 1

        [Header(Texture Sampling)]
        [Toggle] _BPSX_EnableCustomFiltering ("Enable Custom Texture Filtering", Float) = 1 // overrides the texture's import Filter Mode with the mode below
        [Enum(Point,0,Bilinear,1)] _BPSX_FilterMode ("Texture Filter Mode", Float) = 0 // Point is the authentic PS1 mode
        [Toggle] _BPSX_EnablePixelation ("Enable Texture Pixelation", Float) = 1
        _BPSX_PixelDensity ("Texture Pixelation (texels)", Range(8, 256)) = 64

        [Header(Color Reduction)]
        [Toggle] _BPSX_EnablePosterize ("Enable Posterization", Float) = 1
        _BPSX_ColorLevels ("Posterize Color Levels", Range(4, 64)) = 32 // 32 matches the PS1's 15-bit output (32 levels per channel)
        [Toggle] _BPSX_EnableDither ("Enable PS1 Dithering", Float) = 1 // only takes effect while posterization is on

        [Header(CRT Screen)]
        [Toggle] _BPSX_EnableScanlines ("Enable Scanlines", Float) = 1
        _BPSX_ScanlineCount ("Scanline Count", Range(50, 1000)) = 240
        _BPSX_ScanlineIntensity ("Scanline Intensity", Range(0, 1)) = 0.5

        [Header(Lighting)]
        [Toggle] _BPSX_EnableGouraud ("Per-Vertex (Gouraud) Lighting", Float) = 1 // off = per-pixel lighting; smoother, but not PS1-accurate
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
            #pragma target 3.5
            #pragma multi_compile_fwdbase
            #pragma multi_compile_fog
            #pragma multi_compile_instancing

            #include "UnityCG.cginc"
            #include "AutoLight.cginc"
            #include "Lighting.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;
            float4 _MainTex_TexelSize;
            half4 _BPSX_Color;
            float _BPSX_EnableVertexColor;

            float _BPSX_Saturation;
            float _BPSX_Contrast;
            float _BPSX_HueShift;
            float _BPSX_ColorGradeTint;

            float _BPSX_EnableVertexSnap;
            float4 _BPSX_SnapResolution;

            float _BPSX_EnableAffine;

            float _BPSX_EnableCustomFiltering;
            float _BPSX_FilterMode;

            float _BPSX_EnablePixelation;
            float _BPSX_PixelDensity;

            float _BPSX_EnablePosterize;
            float _BPSX_ColorLevels;
            float _BPSX_EnableDither;

            float _BPSX_EnableScanlines;
            float _BPSX_ScanlineCount;
            float _BPSX_ScanlineIntensity;

            float _BPSX_EnableGouraud;

            struct appdata
            {
                float4 vertex : POSITION;
                float3 normal : NORMAL;
                float2 uv : TEXCOORD0;
                half4 color : COLOR;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct v2f
            {
                float2 uv : TEXCOORD0;             // perspective-correct UVs, used when affine warp is off
                float3 worldNormal : TEXCOORD1;    // only read by the per-pixel lighting path
                LIGHTING_COORDS(2,3)               // shadow + light cookie coords for LIGHT_ATTENUATION
                UNITY_FOG_COORDS(4)
                float3 uvAffine : TEXCOORD5;       // xy = uv * w, z = w; dividing post-interpolation yields screen-linear (affine) UVs
                half3 gouraudDiffuse : TEXCOORD6;  // directional term, kept separate so shadow attenuation can apply per pixel
                half3 gouraudAmbient : TEXCOORD7;  // SH ambient/light-probe term
                half4 vertColor : COLOR0;
                float4 pos : SV_POSITION;          // must be named "pos" for TRANSFER_VERTEX_TO_FRAGMENT
                UNITY_VERTEX_OUTPUT_STEREO
            };

            // Snaps NDC positions to a virtual screen grid, recreating the jitter of the PS1's integer-only vertex coordinates; w is divided out and reapplied so the snap happens in screen space without breaking perspective.
            float4 PSXSnap(float4 clipPos, float2 resolution)
            {
                float4 snapped = clipPos;
                snapped.xyz = clipPos.xyz / clipPos.w;
                // NDC spans [-1,1], so half the virtual resolution gives whole-pixel steps
                snapped.xy = floor(snapped.xy * resolution * 0.5) / (resolution * 0.5);
                snapped.xyz *= clipPos.w;
                return snapped;
            }

            // Nearest-neighbor sample, computed manually so it works regardless of the texture's import Filter Mode
            float2 PSXPointSample(float2 uv, float4 texelSize)
            {
                float2 texel = floor(uv * texelSize.zw) + 0.5;
                return texel * texelSize.xy;
            }

            // Manual bilinear reconstruction, also independent of the texture's import Filter Mode; sampled at mip 0 - the PS1 had no mipmaps, which causes the authentic distance shimmer.
            half4 PSXBilinearSample(sampler2D tex, float2 uv, float4 texelSize)
            {
                float2 texel = uv * texelSize.zw - 0.5;
                float2 texelFloor = floor(texel);
                float2 fracPart = texel - texelFloor;

                float2 uv00 = (texelFloor + 0.5) * texelSize.xy;
                float2 uv10 = (texelFloor + float2(1, 0) + 0.5) * texelSize.xy;
                float2 uv01 = (texelFloor + float2(0, 1) + 0.5) * texelSize.xy;
                float2 uv11 = (texelFloor + float2(1, 1) + 0.5) * texelSize.xy;

                half4 c00 = tex2Dlod(tex, float4(uv00, 0, 0));
                half4 c10 = tex2Dlod(tex, float4(uv10, 0, 0));
                half4 c01 = tex2Dlod(tex, float4(uv01, 0, 0));
                half4 c11 = tex2Dlod(tex, float4(uv11, 0, 0));

                return lerp(lerp(c00, c10, fracPart.x), lerp(c01, c11, fracPart.x), fracPart.y);
            }

            // Quantizes UVs so any texture reads as chunky low-res texels
            float2 PSXPixelate(float2 uv, float density)
            {
                return floor(uv * density) / density;
            }

            // Standard RGB<->HSV conversion (Sam Hocevar's branchless form)
            half3 RgbToHsv(half3 c)
            {
                half4 K = half4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
                half4 p = lerp(half4(c.bg, K.wz), half4(c.gb, K.xy), step(c.b, c.g));
                half4 q = lerp(half4(p.xyw, c.r), half4(c.r, p.yzx), step(p.x, c.r));
                half d = q.x - min(q.w, q.y);
                half e = 1.0e-10;
                return half3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
            }

            half3 HsvToRgb(half3 c)
            {
                half4 K = half4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
                half3 p = abs(frac(c.xxx + K.xyz) * 6.0 - K.www);
                return c.z * lerp(K.xxx, saturate(p - K.xxx), c.y);
            }

            // Rotates hue by hueShift degrees, scales distance from gray by saturation (extrapolating past [0,1] for negative or >1 values), then pivots around mid-gray by contrast
            half3 PSXColorGrade(half3 color, float hueShift, float saturation, float contrast)
            {
                half3 hsv = RgbToHsv(color);
                hsv.x = frac(hsv.x + hueShift / 360.0);
                half3 shifted = HsvToRgb(hsv);

                half3 gray = dot(shifted, half3(0.2126, 0.7152, 0.0722)).xxx;
                half3 saturated = gray + (shifted - gray) * saturation;
                return (saturated - 0.5) * contrast + 0.5;
            }

            // Rounds each channel to one of `levels` evenly spaced values
            half3 PSXQuantize(half3 color, float levels)
            {
                return floor(saturate(color) * (levels - 1.0) + 0.5) / (levels - 1.0);
            }

            // The PS1 GPU's hardware 4x4 dither matrix, applied before truncating to 15-bit color; offsets are scaled to one quantization step so the pattern tracks _BPSX_ColorLevels.
            half3 PSXDither(half3 color, float2 pixelPos, float levels)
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
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_INITIALIZE_OUTPUT(v2f, o);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);

                o.worldNormal = UnityObjectToWorldNormal(v.normal);

                float4 clipPos = UnityObjectToClipPos(v.vertex);
                if (_BPSX_EnableVertexSnap > 0.5)
                clipPos = PSXSnap(clipPos, max(_BPSX_SnapResolution.xy, 1.0)); // max() guards PSXSnap's divide; animations can zero the property
                o.pos = clipPos;

                float2 uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.uv = uv;
                o.uvAffine = float3(uv * clipPos.w, clipPos.w);

                // Meshes without a color attribute read as (0,0,0,0) on some APIs - treat that as white
                o.vertColor = dot(v.color, half4(1,1,1,1)) == 0 ? half4(1,1,1,1) : v.color;

                // PS1 lighting was computed per vertex only (Gouraud), never per pixel
                float3 n = normalize(o.worldNormal);
                o.gouraudDiffuse = _LightColor0.rgb * max(0, dot(n, normalize(_WorldSpaceLightPos0.xyz)));
                o.gouraudAmbient = ShadeSH9(float4(n, 1));

                TRANSFER_VERTEX_TO_FRAGMENT(o); // fills LIGHTING_COORDS; reads v.vertex and o.pos
                UNITY_TRANSFER_FOG(o, o.pos);
                return o;
            }

            half4 frag (v2f i) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(i);

                float2 uv = i.uv;
                if (_BPSX_EnableAffine > 0.5)
                uv = i.uvAffine.xy / max(i.uvAffine.z, 1e-5); // epsilon guards w approaching 0 at the near plane

                if (_BPSX_EnablePixelation > 0.5)
                uv = PSXPixelate(uv, max(_BPSX_PixelDensity, 1.0));

                half4 col;
                if (_BPSX_EnableCustomFiltering > 0.5)
                {
                    if (_BPSX_FilterMode > 0.5)
                    col = PSXBilinearSample(_MainTex, uv, _MainTex_TexelSize);
                    else
                    col = tex2Dlod(_MainTex, float4(PSXPointSample(uv, _MainTex_TexelSize), 0, 0));
                }
                else
                {
                    col = tex2D(_MainTex, uv);
                }
                if (_BPSX_ColorGradeTint > 0.5)
                {
                    col *= _BPSX_Color;
                    col.rgb = PSXColorGrade(col.rgb, _BPSX_HueShift, _BPSX_Saturation, _BPSX_Contrast);
                }
                else
                {
                    col.rgb = PSXColorGrade(col.rgb, _BPSX_HueShift, _BPSX_Saturation, _BPSX_Contrast);
                    col *= _BPSX_Color;
                }

                if (_BPSX_EnableVertexColor > 0.5)
                col.rgb *= i.vertColor.rgb;

                half atten = LIGHT_ATTENUATION(i);
                half3 lighting;
                if (_BPSX_EnableGouraud > 0.5)
                {
                    lighting = i.gouraudDiffuse * atten + i.gouraudAmbient;
                }
                else
                {
                    float3 normal = normalize(i.worldNormal);
                    float3 lightDir = normalize(_WorldSpaceLightPos0.xyz);
                    half ndotl = max(0, dot(normal, lightDir));
                    lighting = _LightColor0.rgb * ndotl * atten + ShadeSH9(float4(normal, 1));
                }
                col.rgb *= lighting;

                UNITY_APPLY_FOG(i.fogCoord, col);

                if (_BPSX_EnablePosterize > 0.5)
                {
                    float levels = max(_BPSX_ColorLevels, 2.0); // guards PSXQuantize's divide by (levels - 1)
                    half3 c = col.rgb;
                    if (_BPSX_EnableDither > 0.5)
                    c = PSXDither(c, i.pos.xy, levels);
                    col.rgb = PSXQuantize(c, levels);
                }

                if (_BPSX_EnableScanlines > 0.5)
                col.rgb *= PSXScanline(i.pos.y, _BPSX_ScanlineCount, _BPSX_ScanlineIntensity);

                return col;
            }
            ENDCG
        }

        // Vertex snap is deliberately not applied here: a jittering silhouette would make shadows swim.
        Pass
        {
            Tags { "LightMode"="ShadowCaster" }

            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_shadowcaster
            #pragma multi_compile_instancing

            #include "UnityCG.cginc"

            struct appdata
            {
                float4 vertex : POSITION;
                float3 normal : NORMAL; // required by TRANSFER_SHADOW_CASTER_NORMALOFFSET for normal-offset bias
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct v2f
            {
                V2F_SHADOW_CASTER;
                UNITY_VERTEX_OUTPUT_STEREO
            };

            v2f vert(appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                TRANSFER_SHADOW_CASTER_NORMALOFFSET(o)
                return o;
            }

            half4 frag(v2f i) : SV_Target
            {
                SHADOW_CASTER_FRAGMENT(i)
            }
            ENDCG
        }
    }
    FallBack "Diffuse" // supplies passes this shader doesn't define (e.g. Meta) as a safety net
}