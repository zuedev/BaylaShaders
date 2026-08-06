// Renders _MainTex as ASCII art: the image is divided into a grid of cells, each cell is reduced to a single luminance value, and that luminance picks one of 7 procedurally generated glyphs (ordered darkest to brightest). No font texture is required.
Shader "bayla/ASCII"
{
    Properties
    {
        [HideInInspector] _BASCII_Version ("Version", Vector) = (2, 0, 0, 0) // versioning for future upgrades; not used by the shader itself; formatted as (major, minor, patch, variant)

        _MainTex ("Texture", 2D) = "white" {}

        [Header(Grid)]
        _BASCII_GridSize ("Grid Resolution", Vector) = (100, 100, 0, 0)      // .xy = columns, rows; clamped to >= 1 to avoid a divide by zero
        _BASCII_Spacing ("Cell Spacing Multiplier", Vector) = (1, 1, 0, 0)   // .xy multiplies grid density; either component <= 0 falls back to (1, 1)
        [Toggle] _BASCII_HighRes ("High Resolution Glyphs", Float) = 0

        [Header(Tone)]
        _BASCII_Brightness ("Brightness Multiplier", Range(0, 5)) = 1.0
        _BASCII_Contrast ("Contrast Multiplier", Range(0, 5)) = 1.0
        [Toggle] _BASCII_Invert ("Invert Luminance Mapping", Float) = 0
        _BASCII_Saturation ("Saturation", Range(-1, 5)) = 1.0          // 0 = grayscale, 1 = unchanged, <0 flips saturated colors to their complement
        _BASCII_HueShift ("Hue Shift", Range(0, 360)) = 0.0

        [Header(Color)]
        [Toggle] _BASCII_UseTint ("Use Solid Ink Color", Float) = 1
        _BASCII_TintColor ("Ink Color", Color) = (1, 1, 1, 1)   // alpha fades the tint back to the sampled texture color, even when Use Solid Ink Color is on
        _BASCII_BackgroundColor ("Background Color", Color) = (0, 0, 0, 1)
        _BASCII_BackgroundDim ("Background Dim", Range(0, 1)) = 0.5   // 0 = Background Color, 1 = full sampled texture color
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry" }

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 3.5
            #pragma multi_compile_instancing

            #include "UnityCG.cginc"

            struct appdata
            {
                float4 vertex : POSITION;
                float2 uv : TEXCOORD0;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct v2f
            {
                float4 vertex : SV_POSITION;
                float2 gridUV : TEXCOORD0;   // uv scaled so that 1 unit == 1 grid cell
                float3 gridInfo : TEXCOORD1; // xy = 1 / grid, z = mip level covering one cell
                UNITY_VERTEX_OUTPUT_STEREO
            };

            sampler2D _MainTex;
            // TODO: _MainTex_ST is never applied, so the inspector's Tiling/Offset fields do nothing. Decide whether TRANSFORM_TEX should also scale the grid density before wiring it up.
            float4 _MainTex_TexelSize;
            float4 _BASCII_GridSize;
            float4 _BASCII_Spacing;
            float _BASCII_Brightness;
            float _BASCII_Contrast;
            float _BASCII_BackgroundDim;
            float _BASCII_Invert;
            float _BASCII_Saturation;
            float _BASCII_HueShift;
            float _BASCII_UseTint;
            float4 _BASCII_TintColor;
            float4 _BASCII_BackgroundColor;
            float _BASCII_HighRes;

            #define NUM_GLYPHS 7
            #define GLYPH_ROW_WIDTH_LO 3
            #define GLYPH_ROW_HEIGHT_LO 5
            #define GLYPH_ROW_WIDTH_HI 5
            #define GLYPH_ROW_HEIGHT_HI 7

            // Glyph bitmaps are packed row-major with row 0 at the BOTTOM of the cell, so that row order matches cellUV.y increasing upwards:
            //
            //     bitIndex = row * glyphWidth + column
            //
            //     3x5 (LO)          5x7 (HI)
            //     row 4: 12 13 14   row 6: 30 31 32 33 34
            //     row 3:  9 10 11   row 5: 25 26 27 28 29
            //     row 2:  6  7  8   ...
            //     row 1:  3  4  5   row 1:  5  6  7  8  9
            //     row 0:  0  1  2   row 0:  0  1  2  3  4
            //
            // Entries are ordered darkest to brightest so a luminance value indexes them directly.

            // 3x5 bitmap per glyph (15 bits)
            static const uint MASKS_LO[NUM_GLYPHS] = {
                0u, //space
                (1u << 1), //. (bottom-middle dot)
                (1u << 4) | (1u << 10), //: (upper and lower-middle dots)
                (1u << 6) | (1u << 7) | (1u << 8), //-
                (1u << 1) | (1u << 4) | (1u << 6) | (1u << 7) | (1u << 8) | (1u << 10) | (1u << 13), //+
                (1u << 0) | (1u << 2) | (1u << 3) | (1u << 4) | (1u << 5) | (1u << 6) | (1u << 8) | (1u << 9) | (1u << 10) | (1u << 11) | (1u << 12) | (1u << 14), //# (two verticals crossed by two horizontals)
                0x7FFFu //block
            };

            // 5x7 bitmap per glyph (35 bits): .x holds bits 0-31, .y holds bits 32-34
            static const uint2 MASKS_HI[NUM_GLYPHS] = {
                uint2(0u, 0u), //space
                uint2(1u << 2, 0u), //. (bottom-middle dot)
                uint2((1u << 7) | (1u << 22), 0u), //: (upper and lower-middle dots)
                uint2((1u << 16) | (1u << 17) | (1u << 18), 0u), //-
                uint2((1u << 7) | (1u << 12) | (1u << 16) | (1u << 17) | (1u << 18) | (1u << 22) | (1u << 27), 0u), //+
                uint2((1u << 1) | (1u << 3) | (1u << 6) | (1u << 8) | (1u << 10) | (1u << 11) | (1u << 12) | (1u << 13) | (1u << 14) | (1u << 16) | (1u << 18) | (1u << 20) | (1u << 21) | (1u << 22) | (1u << 23) | (1u << 24) | (1u << 26) | (1u << 28) | (1u << 31), 1u << 1), //# (two verticals crossed by two horizontals)
                uint2(0xFFFFFFFFu, 0x7u) //block
            };

            int2 GetGlyphDim(bool highRes)
            {
                return highRes ? int2(GLYPH_ROW_WIDTH_HI, GLYPH_ROW_HEIGHT_HI)
                : int2(GLYPH_ROW_WIDTH_LO, GLYPH_ROW_HEIGHT_LO);
            }

            // Returns 1 where the selected glyph covers this point inside the cell, 0 elsewhere.
            float SampleProceduralGlyph(float2 cellUV, int charIndex, bool highRes, int2 glyphDim)
            {
                // min() guards against cellUV rounding up to exactly 1.0, which would shift by 32 or more bits - undefined behaviour in HLSL.
                int2 pixelCoord = min((int2)(cellUV * glyphDim), glyphDim - 1);
                int bitIndex = pixelCoord.y * glyphDim.x + pixelCoord.x;

                [branch]
                if (highRes)
                {
                    uint2 mask = MASKS_HI[charIndex];
                    uint word = bitIndex < 32 ? mask.x : mask.y;
                    return float((word >> (bitIndex & 31)) & 1u);
                }

                return float((MASKS_LO[charIndex] >> bitIndex) & 1u);
            }

            // Standard RGB<->HSV conversion (Sam Hocevar's branchless form).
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

            // Rotates hue by _BASCII_HueShift degrees, then scales distance from gray by _BASCII_Saturation
            // (extrapolating past [0,1] for negative or >1 values, same as Unity's color grading).
            half3 ApplyColorGrade(half3 color)
            {
                half3 hsv = RgbToHsv(color);
                hsv.x = frac(hsv.x + _BASCII_HueShift / 360.0);
                half3 shifted = HsvToRgb(hsv);

                half3 gray = dot(shifted, float3(0.2126, 0.7152, 0.0722)).xxx;
                return gray + (shifted - gray) * _BASCII_Saturation;
            }

            v2f vert (appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);

                o.vertex = UnityObjectToClipPos(v.vertex);

                // Grid layout depends only on uniforms, so resolve it here rather than per pixel.
                int2 glyphDim = GetGlyphDim(_BASCII_HighRes > 0.5);
                float texAspect = _MainTex_TexelSize.z / _MainTex_TexelSize.w;
                float glyphAspect = (float)glyphDim.x / (float)glyphDim.y;

                float2 spacing = (_BASCII_Spacing.x > 0.0 && _BASCII_Spacing.y > 0.0) ? _BASCII_Spacing.xy : float2(1.0, 1.0);
                // Row count is scaled by texture and glyph aspect so cells stay square on screen.
                float2 grid = max(_BASCII_GridSize.xy, 1.0) * float2(1.0, texAspect * glyphAspect) * spacing;
                float2 invGrid = 1.0 / grid;

                o.gridUV = v.uv * grid;
                o.gridInfo.xy = invGrid;
                // One cell spans texWidth/grid.x texels; sampling the matching mip averages that footprint instead of point-sampling it, which would shimmer on detailed textures.
                o.gridInfo.z = max(log2(_MainTex_TexelSize.z * invGrid.x), 0.0);
                return o;
            }

            half4 frag (v2f i) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(i);

                bool highRes = _BASCII_HighRes > 0.5;
                int2 glyphDim = GetGlyphDim(highRes);

                float2 cell = floor(i.gridUV);
                float2 cellUV = i.gridUV - cell;
                float2 centerUV = (cell + 0.5) * i.gridInfo.xy;

                half4 baseCol = tex2Dlod(_MainTex, float4(centerUV, 0.0, i.gridInfo.z));
                baseCol.rgb = ApplyColorGrade(baseCol.rgb);

                float luminance = saturate(dot(baseCol.rgb, float3(0.2126, 0.7152, 0.0722)) * _BASCII_Brightness);
                luminance = saturate((luminance - 0.5) * _BASCII_Contrast + 0.5);
                luminance = lerp(luminance, 1.0 - luminance, _BASCII_Invert);

                int charIndex = min((int)(luminance * NUM_GLYPHS), NUM_GLYPHS - 1);
                float ink = SampleProceduralGlyph(cellUV, charIndex, highRes, glyphDim);

                half3 inkColor = lerp(baseCol.rgb, _BASCII_TintColor.rgb, _BASCII_UseTint * _BASCII_TintColor.a);
                half3 background = lerp(_BASCII_BackgroundColor.rgb, baseCol.rgb, _BASCII_BackgroundDim);
                half3 finalColor = lerp(background, inkColor, ink);

                return half4(finalColor, baseCol.a);
            }
            ENDCG
        }
    }
}