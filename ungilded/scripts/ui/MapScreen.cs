using Godot;
using Ungilded.Autoload;

namespace Ungilded.UI;

/// <summary>The window of a large map. Open, it pauses the tree and holds the modal stack. The map key and the cancel key close it.</summary>
public abstract partial class MapScreen : Node
{
    private CanvasLayer _screen = null!;
    private Control _backdrop = null!, _panel = null!;

    public bool IsOpen => _screen.Visible;

    /// <summary>False in a release build, where the F1 reporter frees itself.</summary>
    private bool ReporterOpen => GetNodeOrNull("/root/BugReporter")?.Call("is_open").AsBool() == true;

    public override void _Ready()
    {
        _screen = GetNode<CanvasLayer>("%Screen");
        _backdrop = GetNode<Control>("%Backdrop");
        _panel = GetNode<Control>("%Panel");
        GetNode<KeyButton>("%Back").Clicked += _ => Close();
        _screen.Hide();
    }

    public override void _ExitTree()
    {
        if (IsOpen) Release();
    }

    /// <summary>Show the window. The map itself is drawn before this.</summary>
    protected void Reveal()
    {
        ModalStack.Instance?.Push(this);
        GetTree().Paused = true;
        _screen.Show();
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
