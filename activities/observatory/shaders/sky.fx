// The night sky behind the stars: the Milky Way, the light of the city at the horizon, and the dark ground.
texture map;
float3 front = float3(1, 0, 0); // where the telescope looks, in the sky
float3 right = float3(0, 1, 0); // both as long as half of the picture is wide
float3 up = float3(0, 0, 1);
float3 zenith = float3(0, 0, 1);
float strength = 1; // of the Milky Way

sampler MapSampler = sampler_state { Texture = (map); MinFilter = Linear; MagFilter = Linear; MipFilter = None; AddressU = Wrap; AddressV = Clamp; };

float4 PixelMain(float2 uv : TEXCOORD0) : COLOR0
{
	float2 place = uv * 2 - 1;
	float3 ray = normalize(front + place.x * right - place.y * up);
	float3 color = tex2D(MapSampler, float2(atan2(ray.y, ray.x) * 0.159155, 0.5 - ray.z * 0.5)).rgb * strength;
	float height = dot(ray, zenith);
	float low = saturate(1 - height * 2.4);
	color += float3(0.010, 0.016, 0.040) + low * low * low * float3(0.20, 0.12, 0.07);
	color = lerp(float3(0.012, 0.012, 0.018), color, saturate(height * 90 + 0.5));
	return float4(color, 1);
}

technique sky
{
	pass P0
	{
		PixelShader = compile ps_2_0 PixelMain();
	}
}
