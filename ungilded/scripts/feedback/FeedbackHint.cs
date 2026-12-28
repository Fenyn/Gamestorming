using System.Linq;
using Godot;

namespace Ungilded.Feedback;

/// <summary>The tester build's line in the upper left. It moves below the game's own text there.</summary>
public partial class FeedbackHint : Label
{
    /// <summary>Text of the game that sits in the upper left (the ward map's title and goal).</summary>
    [Export] public StringName GameTextGroup { get; set; } = "upper_left_text";
    [Export] public float Gap { get; set; } = 6f;

    private float _top;

    public override void _Ready() => _top = Position.Y;

    public void ShowKey(Key key)
    {
        Text = $"Press {OS.GetKeycodeString(key)} to leave feedback or report a bug!";
        Show();
    }

    public override void _Process(double delta)
    {
        if (!Visible) return;
        var texts = GetTree().GetNodesInGroup(GameTextGroup).OfType<Control>().Where(c => c.IsVisibleInTree());
        float top = texts.Select(c => c.GetGlobalRect().End.Y + Gap).Append(_top).Max();
        if (!Mathf.IsEqualApprox(Position.Y, top)) Position = Position with { Y = top };
    }
}
