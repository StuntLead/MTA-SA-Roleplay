// The dome of the big telescope: metal plates, and an open slit that turns with the telescope and shows the sky.
float2 way = float2(0, 1); // where the slit is: east, north
float3 sky = float3(0.02, 0.03, 0.08);
float stars = 1; // how bright they are
float light = 0.5;
texture map;
sampler MapSampler = sampler_state { Texture = (map); MinFilter = Linear; MagFilter = Linear; MipFilter = None; AddressU = Wrap; AddressV = Wrap; };

float4 PixelMain(float2 uv : TEXCOORD0) : COLOR0
{
	float2 place = 1 - uv * 2; // east, north
	float away = length(place);
	float along = dot(place, way);
	float aside = abs(place.x * way.y - place.y * way.x);
	float rib = frac(atan2(place.y, place.x) * 3.8197);
	float ring = frac(away * 5);
	float metal = light * (0.82 + 0.18 * away) * (rib < 0.05 / max(away, 0.1) || ring < 0.04 ? 0.6 : 1);
	float3 open = sky * (1.25 - 0.5 * along) + tex2D(MapSampler, uv * 1.5).rgb * stars;
	float3 color = aside < 0.17 ? metal * 0.45 : metal;
	color = aside < 0.15 && along > -0.12 && along < 0.97 ? open : color;
	return float4(color, 1);
}

technique slit
{
	pass P0
	{
		PixelShader = compile ps_2_b PixelMain();
	}
}
