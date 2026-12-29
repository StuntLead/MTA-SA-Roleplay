// The tiles of the pool with coloured lamps under water. amount: 0 by day, 1 at night.
float gTime : TIME;
float3 color = 1;
float amount = 0;
texture gTexture0 < string textureState = "0,Texture"; >;
sampler Sampler0 = sampler_state { Texture = (gTexture0); };

float4 PixelMain(float4 diffuse : COLOR0, float2 uv : TEXCOORD0) : COLOR0
{
	float4 tile = tex2D(Sampler0, uv) * diffuse;
	float light = dot(tile.rgb, 0.3333);
	float wave = sin(uv.x * 5 + gTime * 1.3 + sin(uv.y * 4 + gTime)) * sin(uv.y * 6 - gTime * 1.1);
	wave = wave * wave;
	float3 lit = color * (light * 1.5 + 0.12 + wave * wave * 0.25);
	return float4(lerp(tile.rgb * (1 + wave * 0.15), lit, amount), tile.a);
}

technique pool
{
	pass P0
	{
		PixelShader = compile ps_2_0 PixelMain();
	}
}
