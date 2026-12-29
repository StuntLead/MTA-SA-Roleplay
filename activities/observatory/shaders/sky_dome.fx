// The Milky Way on the whole dome, and the light of the Sun below the horizon.
texture map;
float3 east = float3(0, 1, 0); // in the sky
float3 north = float3(0, 0, 1);
float3 zenith = float3(1, 0, 0);
float strength = 1;
float4 dusk = float4(0, 0, 0, 0); // colour, and how high it reaches
float2 dusk_way = float2(-1, 0); // where the Sun is: east, north
sampler MapSampler = sampler_state { Texture = (map); MinFilter = Linear; MagFilter = Linear; MipFilter = None; AddressU = Wrap; AddressV = Clamp; };

float4 PixelMain(float2 uv : TEXCOORD0) : COLOR0
{
	float2 place = 1 - uv * 2;
	float away = length(place);
	float2 aside = place / max(away, 0.001);
	float angle = away * 1.5708;
	float3 way = sin(angle) * (aside.x * east + aside.y * north) + cos(angle) * zenith;
	float3 color = tex2D(MapSampler, float2(atan2(way.y, way.x) * 0.159155, 0.5 - way.z * 0.5)).rgb * strength + float3(0.012, 0.018, 0.045);
	float low = saturate((away - 1 + dusk.w) / max(dusk.w, 0.01)) * (0.55 + 0.45 * dot(aside, dusk_way));
	color += dusk.rgb * low * low;
	return float4(color, away < 1.01 ? 1 : 0);
}

technique sky
{
	pass P0
	{
		PixelShader = compile ps_2_b PixelMain();
	}
}
