// The light strips in the colour of the tablet.
float3 color = 1;
texture gTexture0 < string textureState = "0,Texture"; >;
sampler Sampler0 = sampler_state { Texture = (gTexture0); };

float4 PixelMain(float2 uv : TEXCOORD0) : COLOR0
{
	float light = dot(tex2D(Sampler0, uv).rgb, 0.3333);
	return float4(color * (0.35 + light * 0.65), 1);
}

technique led
{
	pass P0
	{
		PixelShader = compile ps_2_0 PixelMain();
	}
}
