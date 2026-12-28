// A sign, a screen or a poster of the mall: as bright at night as at day. fade goes from 0 to 1 when the next picture comes.
texture gPicture;
texture gNext;
float fade = 0;
float brightness = 0.76;

sampler PictureSampler = sampler_state { Texture = (gPicture); MinFilter = Anisotropic; MagFilter = Linear; MipFilter = Linear; MaxAnisotropy = 4; AddressU = Clamp; AddressV = Clamp; };
sampler NextSampler = sampler_state { Texture = (gNext); MinFilter = Linear; MagFilter = Linear; MipFilter = Linear; AddressU = Clamp; AddressV = Clamp; };

float4 PixelMain(float2 uv : TEXCOORD0) : COLOR0
{
	float3 color = lerp(tex2D(PictureSampler, uv).rgb, tex2D(NextSampler, uv).rgb, fade);
	return float4(color * brightness, 1);
}

technique picture
{
	pass P0
	{
		PixelShader = compile ps_2_0 PixelMain();
	}
}
