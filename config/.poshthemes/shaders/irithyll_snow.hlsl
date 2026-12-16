Texture2D shaderTexture : register(t0);
SamplerState samplerState : register(s0);

cbuffer PixelShaderSettings : register(b0) {
    float  Time;
    float  Scale;
    float2 Resolution;
    float4 Background;
};

float hash(float2 p) {
    return frac(sin(dot(p, float2(127.1, 311.7))) * 43758.5453123);
}

float4 main(float4 pos : SV_POSITION, float2 tex : TEXCOORD) : SV_TARGET {
    float4 color = shaderTexture.Sample(samplerState, tex);

    // 1. Subtle Icy Moonlight Bloom around bright terminal text
    float2 px = 1.5 / Resolution;
    float4 glow = (
        shaderTexture.Sample(samplerState, tex + float2(px.x, 0)) +
        shaderTexture.Sample(samplerState, tex - float2(px.x, 0)) +
        shaderTexture.Sample(samplerState, tex + float2(0, px.y)) +
        shaderTexture.Sample(samplerState, tex - float2(0, px.y))
    ) * 0.25;
    color.rgb += glow.rgb * float3(0.12, 0.20, 0.32);

    // 2. Gentle Drifting Boreal Snowfall (3 parallax depth layers)
    float2 aspect = float2(Resolution.x / Resolution.y, 1.0);
    float snowAccum = 0.0;

    for (int i = 1; i <= 3; i++) {
        float layer = (float)i;
        float scale = 14.0 + layer * 8.0;
        float speed = 0.04 + layer * 0.025;
        float wind = sin(Time * 0.4 + layer * 1.7) * 0.03;

        float2 uv = tex * aspect * scale;
        uv.y -= Time * speed * scale;
        uv.x += wind * scale + sin(uv.y * 0.5 + Time) * 0.15;

        float2 id = floor(uv);
        float2 f = frac(uv) - 0.5;
        float rnd = hash(id + layer * 19.3);

        if (rnd > 0.72) {
            float2 offset = (float2(hash(id + 1.1), hash(id + 2.2)) - 0.5) * 0.55;
            float dist = length(f - offset);
            float radius = (0.09 - layer * 0.015) * (0.6 + 0.4 * rnd);
            float flake = smoothstep(radius, radius * 0.1, dist);
            snowAccum += flake * (0.22 / layer);
        }
    }

    // Tint snowflakes with cold moonlight blue-white
    color.rgb += snowAccum * float3(0.75, 0.88, 1.0);

    return color;
}
