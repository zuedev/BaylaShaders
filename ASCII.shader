Shader "bayla/ASCII"
{
    Properties
    {
        _MainTex ("Texture", 2D) = "white" {}
        _GridSize ("GridResolution", Vector) = (128, 128, 0, 0)
        _Brightness ("Sensitivity / Brightness", Range(0, 5)) = 1.0
        _Contrast ("Contrast Multiplier", Range(0, 5)) = 1.0
        _BackgroundDim ("Background Dim", Range(0, 1)) = 0.15
        [Toggle] _UseTint ("Use Solid Ink Color", Float) = 0
        _TintColor ("Ink Color", Color) = (0, 1, 0, 1)
        [Toggle] _Invert ("Invert Luminance Mapping", Float) = 0
        _GlyphResolution ("Glyph Pixel Resolution", Vector) = (4, 6, 0, 0)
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
                float2 uv : TEXCOORD0;
                float4 vertex : SV_POSITION;
                UNITY_VERTEX_OUTPUT_STEREO
            };

            sampler2D _MainTex;
            float4 _MainTex_TexelSize;
            float4 _GridSize;
            float _Brightness;
            float _Contrast;
            float _BackgroundDim;
            float _Invert;
            float _UseTint;
            float4 _TintColor;
            float4 _GlyphResolution;

            #define NUM_GLYPHS 7
            #define GLYPH_ROW_WIDTH 3

            v2f vert (appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                o.vertex = UnityObjectToClipPos(v.vertex);
                o.uv = v.uv;
                return o;
            }

            static const uint MASKS[7] = {
                0u, //space
                (1u << 1), //.
                (1u << 1) | (1u << 7), //:
                (1u << 6) | (1u << 7) | (1u << 8), //-
                (1u << 1) | (1u << 4) | (1u << 6) | (1u << 7) | (1u << 8) | (1u << 10) | (1u << 13), //+
                23402u, //#
                0x7FFF //block
            };

            float SampleProceduralGlyph(float2 cellUV, int charIndex)
            {
                int2 pixelCoord = int2(cellUV * _GlyphResolution.xy);
                if (pixelCoord.x >= GLYPH_ROW_WIDTH || pixelCoord.y >= (_GlyphResolution.y - 1)) return 0.0;
                uint mask = MASKS[charIndex];
                int bitIndex = pixelCoord.y * GLYPH_ROW_WIDTH + pixelCoord.x;
                return float((mask >> bitIndex) & 1u);
            }

            half4 frag (v2f i) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(i);

                float texAspect = _MainTex_TexelSize.z / _MainTex_TexelSize.w;
                float2 spacing = (_GridSize.z > 0.0 && _GridSize.w > 0.0) ? _GridSize.zw : float2(1.0, 1.0);
                float2 aspectGrid = _GridSize.xy * float2(1.0, texAspect * 0.6667) * spacing;
                float2 cellUV = frac(i.uv * aspectGrid);
                float2 centerUV = (floor(i.uv * aspectGrid) + 0.5) / aspectGrid;

                half4 baseCol = tex2Dlod(_MainTex, float4(centerUV, 0, 0));
                float luminance = saturate(dot(baseCol.rgb, float3(0.2126, 0.7152, 0.0722)) * _Brightness);
                luminance = (luminance - 0.5) * _Contrast + 0.5;
                luminance = saturate(luminance);
                luminance = lerp(luminance, 1.0 - luminance, _Invert);

                int charIndex = clamp(int(luminance * (NUM_GLYPHS - 0.001)), 0, NUM_GLYPHS - 1);

                float glyphAlpha = SampleProceduralGlyph(cellUV, charIndex);

                half3 glyphColor = lerp(baseCol.rgb, _TintColor.rgb, _UseTint);
                half3 finalColor = lerp(baseCol.rgb * _BackgroundDim, glyphColor, glyphAlpha);

                return half4(finalColor, baseCol.a);
            }
            ENDCG
        }
    }
}
