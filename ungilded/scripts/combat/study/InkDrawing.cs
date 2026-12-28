using Godot;

namespace Ungilded.Combat;

/// <summary>An ink drawing of a unit, taken from the picture its sprite shows at one moment.</summary>
public partial class InkDrawing : Control
{
    [Export] public ShaderMaterial Look { get; set; } = null!;

    /// <param name="origin">The page's corner on screen.</param>
    public void Copy(StudySprite sprite, Vector2 origin)
    {
        Clear();
        foreach (var part in sprite.Pictures)
        {
            var ink = (ShaderMaterial)Look.Duplicate();
            ink.SetShaderParameter("page", part.Page);
            ink.SetShaderParameter("sheet", part.Sheet);
            ink.SetShaderParameter("pixels", part.Pixels);
            ink.SetShaderParameter("flip", part.Flip);
            AddChild(new ColorRect
            {
                Material = ink, Position = part.Screen.Position - origin, Size = part.Screen.Size, MouseFilter = MouseFilterEnum.Ignore,
            });
        }
    }

    public void Clear()
    {
        foreach (var child in GetChildren())
        {
            RemoveChild(child);
            child.QueueFree();
        }
    }
}
