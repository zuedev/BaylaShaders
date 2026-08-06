Shader "bayla/PlayStation"
{
    Properties
    {
        _MainTex ("Texture", 2D) = "white" {}
        _Color ("Tint", Color) = (1,1,1,1)
        _JitterPrecision ("Vertex Jitter Precision", Range(16, 512)) = 120
        _PixelDensity ("Texture Pixelation (texels)", Range(8, 256)) = 64
        _ColorLevels ("Color Quantization Levels", Range(4, 64)) = 32
        [Toggle] _EnableJitter ("Enable Vertex Jitter", Float) = 1
        [Toggle] _EnablePixelation ("Enable Texture Pixelation", Float) = 1
        [Toggle] _EnableQuantize ("Enable Color Quantization", Float) = 1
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
            #pragma multi_compile_fwdbase
            #include "UnityCG.cginc"
            #include "AutoLight.cginc"
            #include "Lighting.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;
            fixed4 _Color;
            float _JitterPrecision;
            float _PixelDensity;
            float _ColorLevels;
            float _EnableJitter;
            float _EnablePixelation;
            float _EnableQuantize;

            struct appdata
            {
                float4 vertex : POSITION;
                float3 normal : NORMAL;
                float2 uv : TEXCOORD0;
            };

            struct v2f
            {
                float2 uv : TEXCOORD0;
                float3 worldNormal : TEXCOORD1;
                float3 worldPos : TEXCOORD2;
                LIGHTING_COORDS(3,4)
                float4 pos : SV_POSITION;
            };

            // --- PS1 helper functions ---
            float4 PSXSnap(float4 vertex, float precision)
            {
                float4 snapped = vertex;
                snapped.xyz = vertex.xyz / vertex.w;
                snapped.x = floor(precision * snapped.x) / precision;
                snapped.y = floor(precision * snapped.y) / precision;
                snapped.xyz *= vertex.w;
                return snapped;
            }

            float2 PSXPixelate(float2 uv, float density)
            {
                return floor(uv * density) / density;
            }

            float3 PSXQuantize(float3 color, float levels)
            {
                return floor(color * levels + 0.5) / levels;
            }

            v2f vert (appdata v)
            {
                v2f o;
                o.worldPos = mul(unity_ObjectToWorld, v.vertex).xyz;
                o.worldNormal = UnityObjectToWorldNormal(v.normal);

                float4 clipPos = UnityObjectToClipPos(v.vertex);

                if (_EnableJitter > 0.5)
                clipPos = PSXSnap(clipPos, _JitterPrecision);

                o.pos = clipPos;
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);

                TRANSFER_VERTEX_TO_FRAGMENT(o);
                return o;
            }

            fixed4 frag (v2f i) : SV_Target
            {
                float2 uv = i.uv;
                if (_EnablePixelation > 0.5)
                uv = PSXPixelate(uv, _PixelDensity);

                fixed4 col = tex2D(_MainTex, uv) * _Color;

                // Simple per-vertex-ish flat lighting (PS1 had no smooth specular)
                float3 normal = normalize(i.worldNormal);
                float3 lightDir = normalize(_WorldSpaceLightPos0.xyz);
                float atten = LIGHT_ATTENUATION(i);
                float ndotl = max(0, dot(normal, lightDir));
                fixed3 lighting = _LightColor0.rgb * ndotl * atten + ShadeSH9(float4(normal,1));

                col.rgb *= lighting;

                if (_EnableQuantize > 0.5)
                col.rgb = PSXQuantize(col.rgb, _ColorLevels);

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