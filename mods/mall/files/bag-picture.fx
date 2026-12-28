// The logo on a bag, or a paper bag and a box of a boutique: a picture that gets dark at night like the things around it.
texture gPicture;
float4 part = float4(0, 0, 1, 1); // left, top, right, bottom
float3 ink = float3(1, 1, 1);
float isInk = 0;
float brightness = 0.74;

sampler PictureSampler = sampler_state { Texture = (gPicture); MinFilter = Anisotropic; MagFilter = Linear; MipFilter = Linear; MaxAnisotropy = 4; AddressU = Clamp; AddressV = Clamp; };

float4 PixelMain(float2 uv : TEXCOORD0, float4 diffuse : COLOR0) : COLOR0
{
	float4 color = tex2D(PictureSampler, lerp(part.xy, part.zw, uv));
	color.rgb = lerp(color.rgb, ink, isInk) * diffuse.rgb * brightness;
	return color;
}

technique picture
{
	pass P0
	{
		AlphaBlendEnable = true;
		SrcBlend = SrcAlpha;
		DestBlend = InvSrcAlpha;
		PixelShader = compile ps_2_0 PixelMain();
	}
}
