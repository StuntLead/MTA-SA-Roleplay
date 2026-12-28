// The neon tubes of the park: colours and a bright spot run along them. u is the length in units of 4 metres.
float gTime : TIME;
float brightness = 1;

float4 PixelMain(float2 uv : TEXCOORD0) : COLOR0
{
	float wave = abs(frac(uv.x - gTime * 0.3) * 2 - 1);
	float slow = 0.5 + 0.5 * sin(gTime * 0.4);
	float3 cold = lerp(float3(0.10, 0.90, 1.0), float3(0.30, 1.0, 0.62), slow);
	float3 color = lerp(float3(1.0, 0.18, 0.72), cold, smoothstep(0.15, 0.85, wave));
	float spot = saturate(1 - abs(frac(uv.x - gTime * 1.1) - 0.5) * 6);
	float middle = saturate(1.1 - abs(uv.y - 0.5) * 3.2);
	color = lerp(color, 1, saturate(middle * 0.55 + spot * 0.5));
	return float4(color * brightness, 1);
}

technique neon
{
	pass P0
	{
		PixelShader = compile ps_2_0 PixelMain();
	}
}
