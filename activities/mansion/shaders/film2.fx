// Deep Sea: light from above, and bubbles that rise.
float gTime : TIME;

float4 PixelMain(float2 uv : TEXCOORD0) : COLOR0
{
	float2 place = float2(uv.x * 2.2, uv.y);
	float ray = sin(place.x * 7 + place.y * 2 + gTime * 0.5) * sin(place.x * 13 - place.y * 3 - gTime * 0.35);
	ray = saturate(ray + 0.2) * saturate(1 - uv.y * 1.1);
	float3 color = lerp(float3(0.05, 0.55, 0.75), float3(0.0, 0.05, 0.18), saturate(uv.y * 1.2)) + ray * float3(0.25, 0.5, 0.5);
	float2 cell = float2(place.x * 5 + sin(gTime + uv.y * 9) * 0.12, uv.y * 4 + gTime * 0.45);
	float2 id = floor(cell);
	float chance = frac(sin(dot(id, float2(12.99, 78.23))) * 437.5);
	float2 middle = frac(cell) - 0.5 - (chance - 0.5) * 0.5;
	float size = 0.05 + chance * 0.10;
	float far = length(middle);
	float bubble = saturate(1 - abs(far - size) * 45) * step(0.45, chance);
	return float4(color + bubble * float3(0.5, 0.8, 0.9), 1);
}

technique film
{
	pass P0
	{
		PixelShader = compile ps_2_a PixelMain();
	}
}
