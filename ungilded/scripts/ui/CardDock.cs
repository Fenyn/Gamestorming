using Godot;

namespace Ungilded.UI;

/// <summary>Placement of a small panel above a unit card.</summary>
public static class CardDock
{
    /// <summary>Global position that puts a panel of <paramref name="size"/> above
    /// <paramref name="card"/>, right edges flush, on whole pixels so the pixel font stays crisp.</summary>
    public static Vector2 Above(Control card, Vector2 size, float gap)
    {
        var rect = card.GetGlobalRect();
        return new Vector2(rect.End.X - size.X, rect.Position.Y - gap - size.Y).Round();
    }
}
