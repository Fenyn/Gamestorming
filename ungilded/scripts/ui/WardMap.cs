using System;
using Godot;
using Ungilded.Autoload;
using Ungilded.Story;
using Ungilded.World;

namespace Ungilded.UI;

/// <summary>The large map of the lower ward and the key hint for it on the field. The whole ward shows from the start, since the
/// Player grew up there. Open, it pauses the tree and holds the modal stack.</summary>
public partial class WardMap : Node
{
    /// <summary>The hint on the field was clicked.</summary>
    public event Action? Asked;

    /// <summary>The line under the title, by story step.</summary>
    [Export] public StoryGoals? Goals { get; set; }

    private CanvasLayer _screen = null!, _hint = null!;
    private Control _backdrop = null!, _panel = null!;
    private Label _goal = null!;
    private WardMapView _view = null!;

    public bool IsOpen => _screen.Visible;

    public bool HintShown
    {
        get => _hint.Visible;
        set => _hint.Visible = value;
    }

    /// <summary>False in a release build, where the F1 reporter frees itself.</summary>
    private bool ReporterOpen => GetNodeOrNull("/root/BugReporter")?.Call("is_open").AsBool() == true;

    public override void _Ready()
    {
        _screen = GetNode<CanvasLayer>("%Screen");
        _hint = GetNode<CanvasLayer>("%Hint");
        _backdrop = GetNode<Control>("%Backdrop");
        _panel = GetNode<Control>("%Panel");
        _goal = GetNode<Label>("%Goal");
        _view = GetNode<WardMapView>("%View");
        GetNode<KeyButton>("%Open").Clicked += _ => Asked?.Invoke();
        GetNode<KeyButton>("%Back").Clicked += _ => Close();
        _screen.Hide();
        _hint.Hide();
    }

    public override void _ExitTree()
    {
        if (IsOpen) Release();
    }

    /// <summary>True in the ward's street and in its houses.</summary>
    public bool Covers(FieldSegment field) => _view.Covers(field);

    public void Open(FieldSegment field)
    {
        if (IsOpen || field.Walker is not { } walker) return;
        ModalStack.Instance?.Push(this);
        GetTree().Paused = true;
        HintShown = false;
        _screen.Show();
        _view.Show(field, walker);
        _goal.Text = Goals?.Now(field.State.Steps) ?? "";
        MenuMotion.FadeIn(_backdrop);
        MenuMotion.FadeIn(_panel);
    }

    public void Close()
    {
        if (!IsOpen) return;
        _screen.Hide();
        Release();
    }

    private void Release()
    {
        GetTree().Paused = false;
        ModalStack.Instance?.Pop(this);
    }

    public override void _Input(InputEvent e)
    {
        if (!IsOpen || ReporterOpen) return;
        if (!e.IsActionPressed(InputNames.UiCancel) && !e.IsActionPressed(InputNames.Map)) return;
        GetViewport().SetInputAsHandled();
        Close();
    }
}
