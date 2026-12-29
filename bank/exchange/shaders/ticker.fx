// The running line of prices. The picture has the line in four rows below each other, each one is 32 times as long as high.
// The texture of the model is 16 times as long as high, so the whole line is eight of them.
texture picture;
float speed = 0.009; // lines per second
float gTime : TIME;
sampler PictureSampler = sampler_state { Texture = (picture); MinFilter = Linear; MagFilter = Linear; MipFilter = None; AddressU = Clamp; AddressV = Clamp; };

float4 PixelMain(float2 uv : TEXCOORD0) : COLOR0
{
	float place = frac(uv.x / 8 + gTime * speed) * 4;
	float row = floor(place);
	float2 spot = float2(frac(place), (row + clamp(uv.y, 0.02, 0.98)) / 4);
	return float4(tex2D(PictureSampler, spot).rgb, 1);
}

technique ticker
{
	pass P0
	{
		PixelShader = compile ps_2_0 PixelMain();
	}
}
