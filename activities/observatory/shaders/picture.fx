// Shows one picture on the front of a flat box, such as a sign, a wall screen or a view of the city.
texture picture;
float3 first = float3(0, 0, 0); // the corner at the left and top of the picture, in the world
float3 second = float3(1, 0, 0); // the way from there to the right corner
float height = 1;
float3 front = float3(0, 1, 0); // the way the picture looks
float4 area = float4(0, 0, 1, 1); // the part of the picture: left, top, width, height
float light = 1;

float4x4 gWorld : WORLD;
float4x4 gWorldViewProjection : WORLDVIEWPROJECTION;
float3 gCameraPosition : CAMERAPOSITION;

sampler PictureSampler = sampler_state { Texture = (picture); MinFilter = Linear; MagFilter = Linear; MipFilter = Linear; AddressU = Clamp; AddressV = Clamp; };

struct Corner
{
	float4 position : POSITION0;
	float3 spot : TEXCOORD0;
};

Corner VertexMain(float3 position : POSITION0)
{
	Corner corner;
	corner.position = mul(float4(position, 1), gWorldViewProjection);
	corner.spot = mul(float4(position, 1), gWorld).xyz - first;
	return corner;
}

float4 PixelMain(float3 spot : TEXCOORD0) : COLOR0
{
	float2 place = float2(dot(spot, second) / dot(second, second), -spot.z / height);
	float3 side = cross(ddx(spot), ddy(spot));
	side = normalize(side * (dot(side, gCameraPosition - first - spot) < 0 ? -1 : 1));
	float3 color = tex2D(PictureSampler, area.xy + saturate(place) * area.zw).rgb * light;
	return float4(dot(side, front) > 0.7 ? color : float3(0.05, 0.05, 0.06), 1);
}

technique show
{
	pass P0
	{
		AlphaBlendEnable = FALSE;
		VertexShader = compile vs_3_0 VertexMain();
		PixelShader = compile ps_3_0 PixelMain();
	}
}
