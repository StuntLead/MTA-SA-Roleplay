// Star Flight: through the stars, past a coloured cloud.
float gTime : TIME;

float3 layer(float2 way, float move)
{
	float zoom = frac(move);
	float2 cell = way * (1.2 - zoom) * 14 + floor(move) * 7.3;
	float2 id = floor(cell);
	float chance = frac(sin(dot(id, float2(12.99, 78.23))) * 437.5);
	float far = length(frac(cell) - 0.5 - (chance - 0.5) * 0.6);
	return saturate(0.10 - far) * 11 * step(0.6, chance) * zoom * saturate((1 - zoom) * 6);
}

float4 PixelMain(float2 uv : TEXCOORD0) : COLOR0
{
	float2 way = (uv - 0.5) * float2(2.2, 1);
	float3 stars = layer(way, gTime * 0.22) + layer(way.yx, gTime * 0.22 + 0.33) + layer(-way, gTime * 0.22 + 0.67);
	float cloud = sin(way.x * 3 + gTime * 0.1) * sin(way.y * 4 + way.x * 2 - gTime * 0.13);
	float3 color = float3(0.02, 0.02, 0.08) + saturate(cloud) * float3(0.35, 0.08, 0.45) + saturate(-cloud) * float3(0.03, 0.18, 0.35);
	return float4(color * (1 - length(way) * 0.5) + stars, 1);
}

technique film
{
	pass P0
	{
		PixelShader = compile ps_2_a PixelMain();
	}
}
