using Godot;
using Ungilded.Combat;

namespace Ungilded.UI;

/// <summary>One kind in the encounter intro's foe list (scenes/ui/intro_foe.tscn): its name and
/// count, the New tag (gold text, no pill) for a kind the party has not met, and the comma before
/// the next kind.</summary>
public partial class IntroFoeView : HBoxContainer
{
    public void Show(IntroFoe foe, bool last)
    {
        GetNode<Label>("%Name").Text = foe.Label;
        GetNode<Control>("%New").Visible = foe.IsNew;
        GetNode<Control>("%Comma").Visible = !last;
    }

    /// <summary>The entry as drawn: the name, then the tag's text when the tag shows.</summary>
    public string Shown => GetNode<Control>("%New").Visible
        ? $"{GetNode<Label>("%Name").Text} {GetNode<Label>("%NewText").Text}"
        : GetNode<Label>("%Name").Text;
}
