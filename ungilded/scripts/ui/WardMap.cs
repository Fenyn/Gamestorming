using System;
using Godot;
using Ungilded.Story;
using Ungilded.World;

namespace Ungilded.UI;

/// <summary>The large map of the lower ward and the key hint for it on the field. The whole ward shows from the start, since the
/// Player grew up there.</summary>
public partial class WardMap : MapScreen
{
    /// <summary>The hint on the field was clicked.</summary>
    public event Action? Asked;

    /// <summary>The line under the title, by story step.</summary>
    [Export] public StoryGoals? Goals { get; set; }

    private CanvasLayer _hint = null!;
    private Label _goal = null!;
    private WardMapView _view = null!;

    public bool HintShown
    {
        get => _hint.Visible;
        set => _hint.Visible = value;
    }

    public override void _Ready()
    {
        base._Ready();
        _hint = GetNode<CanvasLayer>("%Hint");
        _goal = GetNode<Label>("%Goal");
        _view = GetNode<WardMapView>("%View");
        GetNode<KeyButton>("%Open").Clicked += _ => Asked?.Invoke();
        _hint.Hide();
    }

    /// <summary>True in the ward's street and in its houses.</summary>
    public bool Covers(FieldSegment field) => _view.Covers(field);

    public void Open(FieldSegment field)
    {
        if (IsOpen || field.Party.Walker is not { } walker) return;
        HintShown = false;
        _view.Show(field, walker);
        _goal.Text = Goals?.Now(field.State.Steps) ?? "";
        Reveal();
    }
}
