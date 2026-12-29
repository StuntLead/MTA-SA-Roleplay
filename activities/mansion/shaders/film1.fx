// Neon Drive: a road into the sunset.
float gTime : TIME;

float4 PixelMain(float2 uv : TEXCOORD0) : COLOR0
{
	float below = uv.y - 0.55;
	float depth = 0.12 / max(below, 0.004);
	float2 ground = float2((uv.x - 0.5) * depth * 7, depth * 2.5 + frac(gTime * 0.5) * 2);
	float2 lines = abs(frac(ground) - 0.5) * 2;
	float grid = saturate((max(lines.x, lines.y) - 0.88) * 10) * saturate(below * 9);
	float3 road = float3(0.05, 0.01, 0.12) + float3(1.0, 0.2, 0.85) * grid;
	float2 way = (uv - float2(0.5, 0.42)) * float2(2.2, 1);
	float sun = saturate((0.27 - length(way)) * 60) * step(frac(uv.y * 22), saturate(1.35 - uv.y * 1.6));
	float3 sky = lerp(float3(0.06, 0.02, 0.22), float3(0.75, 0.15, 0.5), saturate(uv.y * 1.7));
	sky = lerp(sky, lerp(float3(1, 0.9, 0.3), float3(1, 0.25, 0.5), saturate(uv.y * 2.4 - 0.4)), sun);
	return float4(below > 0 ? road : sky, 1);
}

technique film
{
	pass P0
	{
		PixelShader = compile ps_2_a PixelMain();
	}
}
