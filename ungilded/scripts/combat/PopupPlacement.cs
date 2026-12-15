using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Combat;

/// <summary>Where a floating number sits on screen, and the lift that keeps it clear of every other
/// unit's numbered plate, so "+19" never reads as "+191" beside a neighbour's "1".</summary>
public static class PopupPlacement
{
    /// <summary>Metres a number rises per try, and the most tries.</summary>
    public const float LiftMetres = 0.25f;
    public const int LiftTries = 6;

    /// <summary>The number's screen rect at full size, centred on <paramref name="at"/>.</summary>
    public static Rect2 ScreenRect(Label3D popup, Vector3 at, Camera3D camera)
    {
        var font = popup.Font ?? ThemeDB.FallbackFont;
        var metres = (font.GetStringSize(popup.Text, HorizontalAlignment.Left, -1, popup.FontSize)
            + Vector2.One * popup.OutlineSize) * popup.PixelSize;
        var centre = camera.UnprojectPosition(at);
        float halfWidth = (camera.UnprojectPosition(at + camera.GlobalBasis.X * metres.X / 2f) - centre).Length();
        float halfHeight = (camera.UnprojectPosition(at + camera.GlobalBasis.Y * metres.Y / 2f) - centre).Length();
        return new Rect2(centre.X - halfWidth, centre.Y - halfHeight, halfWidth * 2f, halfHeight * 2f);
    }

    /// <summary>The shown numbered plates of every unit but <paramref name="own"/>.</summary>
    public static List<Rect2> OtherPlates(IEnumerable<UnitVisual3D> units, UnitVisual3D own, Camera3D camera)
        => units.Where(u => u != own && GodotObject.IsInstanceValid(u) && u.HpPlate.IsVisibleInTree())
            .Select(u => u.HpPlate.ScreenRect(camera, u.HpPlate.Nudge)).ToList();

    /// <summary>Raise <paramref name="popup"/> (its position in <paramref name="parent"/>'s space) by
    /// <see cref="LiftMetres"/> until it overlaps none of <paramref name="plates"/>.</summary>
    public static void LiftClear(Label3D popup, Node3D parent, IReadOnlyList<Rect2> plates, Camera3D camera)
    {
        for (int i = 0; i < LiftTries; i++)
        {
            var rect = ScreenRect(popup, parent.GlobalTransform * popup.Position, camera);
            if (!plates.Any(p => p.Intersects(rect))) return;
            popup.Position += Vector3.Up * LiftMetres;
        }
    }
}
