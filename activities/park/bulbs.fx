// Rows of light bulbs, 8 on the picture: every second one is on, then the others.
texture gTexture0 < string textureState="0,Texture"; >;
float gTime : TIME;

sampler BulbSampler = sampler_state
{
	Texture = <gTexture0>;
	MinFilter = Linear;
	MagFilter = Linear;
	MipFilter = Linear;
	AddressU = Wrap;
	AddressV = Wrap;
};

float4 PixelMain(float2 uv : TEXCOORD0) : COLOR0
{
	float number = floor(uv.x * 8) + floor(gTime * 2.5);
	float isOn = step(0.5, frac(number * 0.5 + 0.25));
	return float4(tex2D(BulbSampler, uv).rgb * (0.35 + 0.75 * isOn), 1);
}

technique bulbs
{
	pass P0
	{
		PixelShader = compile ps_2_0 PixelMain();
	}
}
