// The view of someone who is about to black out from hunger: blurred, with less colour, and dark from the edges inward.

texture ScreenTexture;
float2 ScreenSize = float2(1920, 1080);
float Blur = 0; // 0 to 1
float Darkness = 0; // 0 to 1

sampler ScreenSampler = sampler_state
{
	Texture = <ScreenTexture>;
	MinFilter = Linear;
	MagFilter = Linear;
	MipFilter = None;
	AddressU = Mirror;
	AddressV = Mirror;
};

static const float2 DIRECTIONS[8] =
{
	float2(1, 0), float2(-1, 0), float2(0, 1), float2(0, -1),
	float2(0.5, 0.5), float2(-0.5, 0.5), float2(0.5, -0.5), float2(-0.5, -0.5),
};

float4 VisionPS(float2 uv : TEXCOORD0) : COLOR0
{
	// Sized by the height of the screen, so that it looks the same on every resolution.
	float2 radius = Blur * 0.009 * float2(ScreenSize.y / ScreenSize.x, 1);
	float3 color = tex2D(ScreenSampler, uv).rgb;
	for (int i = 0; i < 8; i++)
	{
		color += tex2D(ScreenSampler, uv + DIRECTIONS[i] * radius).rgb;
	}
	color /= 9;

	float grey = dot(color, float3(0.3, 0.59, 0.11));
	color = lerp(color, grey, Blur * 0.6);

	// The edges get dark first, the middle last.
	float edge = length(uv - 0.5) * 2;
	float dark = saturate(Darkness + Darkness * (1 - Darkness) * edge * 1.5);
	return float4(color * (1 - dark), 1);
}

technique vision
{
	pass P0
	{
		PixelShader = compile ps_2_0 VisionPS();
	}
}
