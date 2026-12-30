using System;
using System.Collections.Generic;
using Godot;
using Ungilded.Autoload;
using Ungilded.UI;

namespace Ungilded.Freeplay;

/// <summary>The floor map on the whole screen, and the key hint for it on the field. Open, it pauses the tree and holds the modal stack.</summary>
public partial class DungeonMapScreen : Node
{
    /// <summary>The hint on the field was clicked.</summary>
    public event Action? Asked;

    private CanvasLayer _screen = null!, _hint = null!;
    private Control _backdrop = null!, _panel = null!;
    private Label _place = null!, _floor = null!;
    private DungeonMap _map = null!;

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
        _place = GetNode<Label>("%Place");
        _floor = GetNode<Label>("%Floor");
        _map = GetNode<DungeonMap>("%Map");
        GetNode<KeyButton>("%Open").Clicked += _ => Asked?.Invoke();
        GetNode<KeyButton>("%Back").Clicked += _ => Close();
        _screen.Hide();
        _hint.Hide();
    }

    public override void _ExitTree()
    {
        if (IsOpen) Release();
    }

    public void Open(string place, DungeonRun run, DungeonRooms rooms, Func<int, IReadOnlyList<string>> harvest)
    {
        if (IsOpen) return;
        ModalStack.Instance?.Push(this);
        GetTree().Paused = true;
        HintShown = false;
        _place.Text = place;
        _floor.Text = $"Floor {run.Floor + 1} / {run.Layout.Floors.Length}";
        _screen.Show();
        _map.Show(run, rooms, harvest);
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
