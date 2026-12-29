// The inside of a dome. The picture shows the sky as somebody sees it who lies on their back, the edge is the horizon.
texture picture;
float light = 1;
sampler PictureSampler = sampler_state { Texture = (picture); MinFilter = Linear; MagFilter = Linear; MipFilter = None; AddressU = Clamp; AddressV = Clamp; };

float4 PixelMain(float2 uv : TEXCOORD0) : COLOR0
{
	return float4(tex2D(PictureSampler, uv).rgb * light, 1);
}

technique dome
{
	pass P0
	{
		PixelShader = compile ps_2_0 PixelMain();
	}
}
