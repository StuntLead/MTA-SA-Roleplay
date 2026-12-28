// A part of a bag, whose texture has no color of its own.
texture gTexture0 < string textureState = "0,Texture"; >;
float3 tint = float3(1, 1, 1);
float brightness = 0.74;

sampler TextureSampler = sampler_state { Texture = (gTexture0); MinFilter = Anisotropic; MagFilter = Linear; MipFilter = Linear; MaxAnisotropy = 4; AddressU = Wrap; AddressV = Wrap; };

float4 PixelMain(float2 uv : TEXCOORD0, float4 diffuse : COLOR0) : COLOR0
{
	return float4(tex2D(TextureSampler, uv).rgb * tint * diffuse.rgb * brightness, 1);
}

technique bag
{
	pass P0
	{
		PixelShader = compile ps_2_0 PixelMain();
	}
}
