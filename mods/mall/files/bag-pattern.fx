// The canvas of a bag or a trunk, or crocodile leather: the picture says how much of the second color is where.
texture gPicture;
float3 tint = float3(0, 0, 0);
float3 ink = float3(1, 1, 1);
float scale = 1;
float brightness = 0.74;

sampler PictureSampler = sampler_state { Texture = (gPicture); MinFilter = Anisotropic; MagFilter = Linear; MipFilter = Linear; MaxAnisotropy = 4; AddressU = Wrap; AddressV = Wrap; };

float4 PixelMain(float2 uv : TEXCOORD0, float4 diffuse : COLOR0) : COLOR0
{
	return float4(lerp(tint, ink, tex2D(PictureSampler, uv * scale).r) * diffuse.rgb * brightness, 1);
}

technique pattern
{
	pass P0
	{
		PixelShader = compile ps_2_0 PixelMain();
	}
}
