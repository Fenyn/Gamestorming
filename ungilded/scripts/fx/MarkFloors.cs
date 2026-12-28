using Godot;
using PF2e.MapGen;
using Ungilded.Terrain;

namespace Ungilded.Fx;

/// <summary>What the board's floor is made of, one texel a square, so a mark breaks paving and tears mud within one drawing.
/// Red is ground the terrain paints out over the paving beside it, green is the square's own floor, blue is sand.</summary>
public static class MarkFloors
{
    /// <summary>Green: soft ground, planks, paving that soft ground creeps over, and ice or lava, which it does not. The shader reads the same numbers.</summary>
    private const float Soft = 1, Planks = 0.8f, Paving = 0.5f, Other = 0;

    public static ImageTexture Of(MapLayout layout)
    {
        var map = Image.CreateEmpty(layout.Width, layout.Height, false, Image.Format.Rgb8);
        for (int y = 0; y < layout.Height; y++)
            for (int x = 0; x < layout.Width; x++)
                map.SetPixel(x, y, Texel(layout, x, y));
        return ImageTexture.CreateFromImage(map);
    }

    private static Color Texel(MapLayout layout, int x, int y)
    {
        // Ground creeps only over floor it lies level with, never off a wall or a bridge.
        float creeps = LayoutQueries.IsGroundish(layout, (x, y)) ? 1 : 0;
        return layout.GetSurface(x, y) switch
        {
            SurfaceType.Sand => new Color(creeps, Soft, creeps),
            SurfaceType.Grass or SurfaceType.Dirt or SurfaceType.Mud => new Color(creeps, Soft, 0),
            SurfaceType.Snow => new Color(0, Soft, 0),
            SurfaceType.Wood => new Color(0, Planks, 0),
            SurfaceType.Stone => new Color(0, Paving, 0),
            _ => new Color(0, Other, 0),
        };
    }
}
