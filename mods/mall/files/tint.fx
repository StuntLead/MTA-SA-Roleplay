// Draws the windows of a car once more, so they get darker. The same as the resource "tintedwindows" does.
technique tint
{
    pass P0
    {
        DepthBias = 0;
        AlphaBlendEnable = TRUE;
        SrcBlend = SRCALPHA;
        DestBlend = INVSRCALPHA;
    }
}

technique fallback
{
    pass P0
    {
    }
}
