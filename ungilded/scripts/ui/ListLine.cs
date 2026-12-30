using Godot;

namespace Ungilded.UI;

/// <summary>One line of a list whose details stand beside it: a picture, a name and a count.</summary>
public partial class ListLine : Button
{
    /// <param name="look">Theme variation of the name.</param>
    public void Present(string name, StringName look, Texture2D? icon = null, string count = "")
    {
        var label = GetNode<Label>("%Name");
        (label.Text, label.ThemeTypeVariation) = (name, look);
        var picture = GetNode<TextureRect>("%Icon");
        (picture.Texture, picture.Visible) = (icon, icon != null);
        var number = GetNode<Label>("%Count");
        (number.Text, number.Visible) = (count, count.Length > 0);
    }
}
