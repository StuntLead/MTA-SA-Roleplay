// Shows another picture in place of a texture of the command truck, as bright as a screen.
texture picture;
bool isTurned = false; // the map lies on the table, and people stand on its long side
sampler PictureSampler = sampler_state { Texture = (picture); MinFilter = Linear; MagFilter = Linear; MipFilter = Linear; };

float4 PixelMain(float2 uv : TEXCOORD0) : COLOR0
{
	if (isTurned)
		uv = float2(1 - uv.y, uv.x);
	return float4(tex2D(PictureSampler, uv).rgb, 1);
}

technique picture_
{
	pass P0
	{
		PixelShader = compile ps_2_0 PixelMain();
	}
}
