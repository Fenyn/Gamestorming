using Godot;

namespace Ungilded.UI;

internal static class ForecastNodes
{
    /// <summary>Free every child of <paramref name="parent"/> at once, so a re-render lays out only the new ones.</summary>
    public static void Clear(Node parent)
    {
        foreach (var child in parent.GetChildren())
        {
            parent.RemoveChild(child);
            child.QueueFree();
        }
    }
}
