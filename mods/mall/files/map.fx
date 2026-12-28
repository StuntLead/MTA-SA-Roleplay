// The map of the mall, with a red dot that beats where the stand is.
float gTime : TIME;
texture gPicture;
float2 here = float2(-1, -1);
float brightness = 0.76;

sampler PictureSampler = sampler_state { Texture = (gPicture); MinFilter = Anisotropic; MagFilter = Linear; MipFilter = Linear; MaxAnisotropy = 4; AddressU = Clamp; AddressV = Clamp; };

float4 PixelMain(float2 uv : TEXCOORD0) : COLOR0
{
	float3 color = tex2D(PictureSampler, uv).rgb;
	float d = distance(uv, here);
	float beat = frac(gTime * 0.7);
	float ring = saturate(1 - abs(d - 0.008 - beat * 0.022) * 420) * (1 - beat);
	color = lerp(color, float3(1, 0.22, 0.2), ring);
	color = lerp(color, 1, saturate((0.0125 - d) * 700));
	color = lerp(color, float3(1, 0.16, 0.14), saturate((0.0095 - d) * 700));
	return float4(color * brightness, 1);
}

technique map
{
	pass P0
	{
		PixelShader = compile ps_2_0 PixelMain();
	}
}
