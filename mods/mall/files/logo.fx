// A logo drawn on the screen or in a picture: only a part of it, and in another color if it's only a dark shape.
texture gPicture;
float4 part = float4(0, 0, 1, 1); // left, top, right, bottom
float3 ink = float3(1, 1, 1);
float isInk = 0;

sampler PictureSampler = sampler_state { Texture = (gPicture); MinFilter = Linear; MagFilter = Linear; MipFilter = Linear; AddressU = Clamp; AddressV = Clamp; };

float4 PixelMain(float2 uv : TEXCOORD0, float4 diffuse : COLOR0) : COLOR0
{
	float4 color = tex2D(PictureSampler, lerp(part.xy, part.zw, uv));
	color.rgb = lerp(color.rgb, ink, isInk);
	return color * diffuse;
}

technique logo
{
	pass P0
	{
		PixelShader = compile ps_2_0 PixelMain();
	}
}
