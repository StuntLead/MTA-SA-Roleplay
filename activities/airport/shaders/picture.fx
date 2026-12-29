// Shows another picture in place of a texture of the airport, as bright as a screen.
texture picture;
sampler PictureSampler = sampler_state { Texture = (picture); MinFilter = Linear; MagFilter = Linear; MipFilter = Linear; };

float4 PixelMain(float2 uv : TEXCOORD0) : COLOR0
{
	return float4(tex2D(PictureSampler, uv).rgb, 1);
}

technique picture_
{
	pass P0
	{
		PixelShader = compile ps_2_0 PixelMain();
	}
}
