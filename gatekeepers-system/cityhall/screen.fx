// Shows a picture that the client draws in place of a texture, as bright as a screen.
texture picture;
sampler PictureSampler = sampler_state { Texture = (picture); MinFilter = Linear; MagFilter = Linear; MipFilter = None; AddressU = Clamp; AddressV = Clamp; };

float4 PixelMain(float2 uv : TEXCOORD0) : COLOR0
{
	return float4(tex2D(PictureSampler, uv).rgb, 1);
}

technique screen_
{
	pass P0
	{
		PixelShader = compile ps_2_0 PixelMain();
	}
}
