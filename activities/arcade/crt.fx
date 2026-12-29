// The look of an old screen: hard pixels, lines between the rows, darker corners. For the machine that the player plays on.
texture gPicture;

sampler2D Picture = sampler_state
{
	Texture = <gPicture>;
	MinFilter = Point;
	MagFilter = Point;
	MipFilter = None;
	AddressU = Clamp;
	AddressV = Clamp;
};

float4 Screen(float4 color : COLOR0, float2 place : TEXCOORD0) : COLOR0
{
	float3 result = tex2D(Picture, place).rgb;
	float row = frac(place.y * 256.0);
	float lines = 0.80 + 0.32 * saturate(1.0 - abs(row - 0.5) * 2.2);
	float2 middle = place - 0.5;
	float corner = saturate(1.12 - dot(middle, middle) * 0.95);
	return float4(result * lines * corner + 0.012, 1.0);
}

technique Arcade
{
	pass P0
	{
		PixelShader = compile ps_2_0 Screen();
	}
}
