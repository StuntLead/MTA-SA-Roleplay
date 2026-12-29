// A round planet on a flat square: the picture of its surface is laid around a ball, and the Sun lights one side.
//
// The rows of the picture are the sine of the latitude, so no arc sine is needed here.
texture map;
float3 right = float3(1, 0, 0); // the directions of the square, seen from the planet: its pole is z
float3 up = float3(0, 0, 1);
float3 front = float3(0, -1, 0);
float3 sun = float3(0, -1, 0);
float spin = 0; // 0 to 1, a turn
float dark = 0.04; // light on the night side
float glow = 0; // 1: it shines by itself
float softness = 0.02; // of the edge
float4 rim = float4(0, 0, 0, 0); // the air around it, w is how thick it looks

sampler MapSampler = sampler_state { Texture = (map); MinFilter = Linear; MagFilter = Linear; MipFilter = None; AddressU = Wrap; AddressV = Clamp; };

float4 PixelMain(float2 uv : TEXCOORD0, float4 tint : COLOR0) : COLOR0
{
	float2 place = uv * 2 - 1;
	float away = dot(place, place);
	float height = sqrt(saturate(1 - away));
	float3 normal = place.x * right - place.y * up + height * front;
	float3 color = tex2D(MapSampler, float2(atan2(normal.y, normal.x) * 0.159155 + spin, 0.5 - normal.z * 0.5)).rgb;
	float light = saturate(dot(normal, sun) * 1.25 + 0.06) + dark;
	float air = (1 - height) * (1 - height) * rim.w;
	color = color * lerp(light, 0.75 + 0.35 * height, glow) + rim.rgb * air * light;
	return float4(color, saturate((1 - away) / softness)) * tint;
}

technique planet
{
	pass P0
	{
		PixelShader = compile ps_2_0 PixelMain();
	}
}
