// The water of the waterfall runs down.
float gTime : TIME;
float3 color = 1;
texture gTexture0 < string textureState = "0,Texture"; >;
sampler Sampler0 = sampler_state { Texture = (gTexture0); AddressU = Wrap; AddressV = Wrap; };

float4 PixelMain(float4 diffuse : COLOR0, float2 uv : TEXCOORD0) : COLOR0
{
	float4 near = tex2D(Sampler0, float2(uv.x, uv.y - frac(gTime * 0.8)));
	float4 back = tex2D(Sampler0, float2(uv.x * 2 + 0.3, uv.y - frac(gTime * 0.55)));
	float4 water = near * 0.6 + back * 0.5;
	return float4(water.rgb * diffuse.rgb * color, saturate(water.a));
}

technique fall
{
	pass P0
	{
		PixelShader = compile ps_2_0 PixelMain();
	}
}
