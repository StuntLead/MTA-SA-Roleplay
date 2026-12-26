// The glow of a light. The colour and brightness come from the colour passed to dxDrawMaterialLine3D.
//
// The shape follows the glow the game uses for its own lights: one solid colour that fades out to the
// edge, with a very faint star in the middle.

float4 GlowPS(float4 diffuse : COLOR0, float2 uv : TEXCOORD0) : COLOR0
{
	float2 position = uv * 2 - 1;
	float distance = length(position);
	float glow = 1.08 * pow(saturate(1 - distance), 2.5);

	// The star: a level line and a slightly tilted upright one, fading out halfway to the edge.
	float level = saturate(1 - abs(position.y) * 32);
	float upright = saturate(1 - abs(position.x + position.y * 0.16) * 32);
	float star = 0.05 * max(level, upright) * saturate(2 - distance * 4);

	return float4(diffuse.rgb, saturate(glow + star) * diffuse.a);
}

technique glow
{
	pass P0
	{
		// Add the light to what is behind it instead of covering it.
		AlphaBlendEnable = TRUE;
		SrcBlend = SRCALPHA;
		DestBlend = ONE;
		ZWriteEnable = FALSE;
		FogEnable = FALSE;
		PixelShader = compile ps_2_0 GlowPS();
	}
}
