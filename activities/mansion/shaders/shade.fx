// The whole house in a colour: dark while the lights are off, in the colours of the party.
float3 color = 1;
texture gTexture0 < string textureState = "0,Texture"; >;
sampler Sampler0 = sampler_state { Texture = (gTexture0); };

float4 PixelMain(float4 diffuse : COLOR0, float2 uv : TEXCOORD0) : COLOR0
{
	float4 result = tex2D(Sampler0, uv) * diffuse;
	result.rgb *= color;
	return result;
}

technique shade
{
	pass P0
	{
		PixelShader = compile ps_2_0 PixelMain();
	}
}
