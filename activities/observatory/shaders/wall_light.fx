// Lamps on the ground that shine up the walls of the observatory. It's drawn on top of the wall of the game, as light.
texture gTexture0 < string textureState = "0,Texture"; >;
float3 color = float3(1, 0.8, 0.5);
float strength = 0;
float ground = 68; // where the lamps are
float reach = 7; // metres
float gap = 5; // between two lamps
float isEven = 0; // 1: the same everywhere, for the domes
float4 area = float4(0, 0, 0, 0); // of the building: lowest x and y, highest x and y

float4x4 gWorld : WORLD;
float4x4 gWorldViewProjection : WORLDVIEWPROJECTION;

sampler WallSampler = sampler_state { Texture = (gTexture0); };

struct Corner
{
	float4 position : POSITION0;
	float2 uv : TEXCOORD0;
	float3 spot : TEXCOORD1;
};

Corner VertexMain(float3 position : POSITION0, float2 uv : TEXCOORD0)
{
	Corner corner;
	corner.position = mul(float4(position, 1), gWorldViewProjection);
	corner.uv = uv;
	corner.spot = mul(float4(position, 1), gWorld).xyz;
	return corner;
}

float4 PixelMain(float2 uv : TEXCOORD0, float3 spot : TEXCOORD1) : COLOR0
{
	float3 wall = tex2D(WallSampler, uv).rgb;
	float high = saturate((spot.z - ground) / reach);
	float wave = abs(frac((spot.x + spot.y) / gap) * 2 - 1); // 1 straight above a lamp
	float cone = saturate(1.15 - (1 - wave) * (1.6 - high * 1.1));
	float light = lerp((1 - high) * (1 - high) * (0.35 + 0.9 * cone) + 0.10, 0.55, isEven);
	float isInside = step(area.x, spot.x) * step(spot.x, area.z) * step(area.y, spot.y) * step(spot.y, area.w) * step(ground - 0.05, spot.z);
	return float4(wall * color * light * strength * isInside, 1);
}

technique wall_light
{
	pass P0
	{
		AlphaBlendEnable = TRUE;
		SrcBlend = One;
		DestBlend = One;
		ZWriteEnable = FALSE;
		DepthBias = -0.0002; // or it flickers with the wall below
		VertexShader = compile vs_2_0 VertexMain();
		PixelShader = compile ps_2_0 PixelMain();
	}
}
