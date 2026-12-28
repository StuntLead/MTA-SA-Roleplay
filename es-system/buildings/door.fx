// Puts one picture over a whole garage door, whatever the door had on it before.
texture picture;
float4x4 gWorldViewProjection : WORLDVIEWPROJECTION;
float2 corner = float2(-2.828, 2.804); // the top of the door on its left side, in metres
float2 size = float2(5.663, 5.592);
float light = 0.9;

sampler PictureSampler = sampler_state
{
	Texture = <picture>;
	MinFilter = Linear;
	MagFilter = Linear;
	MipFilter = Linear;
	AddressU = Clamp;
	AddressV = Clamp;
};

struct Vertex
{
	float4 position : POSITION0;
	float2 place : TEXCOORD0;
};

Vertex VertexMain(float3 position : POSITION0)
{
	Vertex output;
	output.position = mul(float4(position, 1), gWorldViewProjection);
	output.place = float2((position.y - corner.x) / size.x, (corner.y - position.z) / size.y);
	return output;
}

float4 PixelMain(Vertex input) : COLOR0
{
	return float4(tex2D(PictureSampler, input.place).rgb * light, 1);
}

technique door
{
	pass P0
	{
		VertexShader = compile vs_2_0 VertexMain();
		PixelShader = compile ps_2_0 PixelMain();
	}
}

technique fallback
{
	pass P0
	{
		Texture[0] = picture;
	}
}
