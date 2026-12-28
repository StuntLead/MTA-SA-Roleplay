// The floor and the wall of the dark room: a soft light below the vehicle that fades out. It doesn't depend on the time of
// the day in the game.

float3 center;

float4x4 gWorld : WORLD;
float4x4 gWorldViewProjection : WORLDVIEWPROJECTION;

struct Vertex
{
    float4 Position : POSITION0;
    float3 Place : TEXCOORD0;
};

Vertex Place(float3 position : POSITION0)
{
    Vertex output;
    output.Position = mul(float4(position, 1), gWorldViewProjection);
    output.Place = mul(float4(position, 1), gWorld).xyz - center;
    return output;
}

float4 Shade(float3 place : TEXCOORD0) : COLOR0
{
    float radius = length(place.xy);
    float height = saturate(place.z / 30);
    float near = pow(saturate(1 - radius / 13), 1.6);
    float far = pow(saturate(1 - radius / 75), 2);
    float3 color = float3(0.050, 0.055, 0.066) + float3(0.27, 0.28, 0.30) * near + float3(0.055, 0.062, 0.075) * far;
    color *= 1 - 0.45 * height;
    // A little noise, otherwise one sees rings in the dark colors
    color += (frac(sin(dot(place.xy, float2(12.9898, 78.233))) * 43758.5453) - 0.5) / 190;
    return float4(color, 1);
}

technique Studio
{
    pass P0
    {
        CullMode = None;
        AlphaBlendEnable = false;
        VertexShader = compile vs_2_0 Place();
        PixelShader = compile ps_2_0 Shade();
    }
}

technique Fallback
{
    pass P0
    {
    }
}
