// A surface with one colour, such as the ceiling around a dome.
float3 color = float3(0.5, 0.5, 0.5);

float4 PixelMain() : COLOR0
{
	return float4(color, 1);
}

technique plate
{
	pass P0
	{
		PixelShader = compile ps_2_0 PixelMain();
	}
}
