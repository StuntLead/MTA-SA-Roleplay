// Paints a stretched box of the game: a picture that repeats every few metres, or a plain colour.
//
// The picture is laid over the world and not over the box, so it keeps its size and goes on from one box to the next.
texture picture;
float2 tile = float2(1, 1); // metres
float3 tint = float3(1, 1, 1);
float3 origin = float3(0, 0, 0); // of the floor. The pictures start there, and small numbers are more exact
float light = 1;
bool isShaded = true;

float4x4 gWorld : WORLD;
float4x4 gWorldViewProjection : WORLDVIEWPROJECTION;
float3 gCameraPosition : CAMERAPOSITION;
int gFogEnable < string renderState = "FOGENABLE"; >;
float4 gFogColor < string renderState = "FOGCOLOR"; >;
float gFogStart < string renderState = "FOGSTART"; >;
float gFogEnd < string renderState = "FOGEND"; >;

sampler PictureSampler = sampler_state { Texture = (picture); MinFilter = Linear; MagFilter = Linear; MipFilter = Linear; AddressU = Wrap; AddressV = Wrap; };

struct Corner
{
	float4 position : POSITION0;
	float3 spot : TEXCOORD0;
};

Corner VertexMain(float3 position : POSITION0)
{
	Corner corner;
	corner.position = mul(float4(position, 1), gWorldViewProjection);
	corner.spot = mul(float4(position, 1), gWorld).xyz - origin;
	return corner;
}

float4 PixelMain(float3 spot : TEXCOORD0) : COLOR0
{
	float3 toCamera = gCameraPosition - origin - spot;
	float3 side = normalize(cross(ddx(spot), ddy(spot)));
	side *= dot(side, toCamera) < 0 ? -1 : 1;

	float2 place = float2(spot.x, -spot.y);
	float shade = side.z > 0 ? 1 : 0.8;
	if (abs(side.x) > 0.7)
	{
		place = float2(spot.y * sign(side.x), -spot.z);
		shade = 0.88;
	}
	else if (abs(side.y) > 0.7)
	{
		place = float2(-spot.x * sign(side.y), -spot.z);
		shade = 0.94;
	}

	float3 color = tex2D(PictureSampler, place / tile).rgb * tint * light * (isShaded ? shade : 1);
	if (gFogEnable)
	{
		color = lerp(color, gFogColor.rgb, saturate((length(toCamera) - gFogStart) / (gFogEnd - gFogStart)));
	}
	return float4(color, 1);
}

technique paint
{
	pass P0
	{
		AlphaBlendEnable = FALSE;
		VertexShader = compile vs_3_0 VertexMain();
		PixelShader = compile ps_3_0 PixelMain();
	}
}
