using System;
using System.Collections.Generic;
using Godot;

namespace Ungilded.UI;

/// <summary>One hero row on the Control panel.</summary>
public sealed record ControlRowView(int Id, string Name, bool AiTurns, bool AutoReactions);

/// <summary>
/// The Control panel behind the Control button: AI turns and automatic reactions for each hero the
/// player commands, Plan orders, and Overview. Renders from <see cref="ControlRowView"/> rows and
/// raises intent events only.
/// </summary>
public partial class ControlPanel : PanelContainer
{
    /// <summary>Raised with (hero id, on) when a hero's AI turns box changes.</summary>
    public event Action<int, bool>? AiToggled;
    /// <summary>Raised with (hero id, on) when a hero's automatic reactions box changes.</summary>
    public event Action<int, bool>? AutoReactToggled;
    public event Action? StagingChanged;
    public event Action? OverviewPressed;

    /// <summary>Pixels between the button and the panel below it.</summary>
    [Export] public float AnchorGap { get; set; } = 8f;

    private GridContainer _rows = null!;
    private CheckBox _stageOrders = null!;
    private int _headerCells;

    public bool StageOrders => _stageOrders.ButtonPressed;

    public override void _Ready()
    {
        _rows = GetNode<GridContainer>("%HeroRows");
        _stageOrders = GetNode<CheckBox>("%StageOrders");
        _headerCells = _rows.GetChildCount();
        _stageOrders.Toggled += _ => StagingChanged?.Invoke();
        GetNode<Button>("%Overview").Pressed += () => OverviewPressed?.Invoke();
    }

    public void Render(IReadOnlyList<ControlRowView> heroes)
    {
        while (_rows.GetChildCount() > _headerCells)
        {
            var cell = _rows.GetChild(_rows.GetChildCount() - 1);
            _rows.RemoveChild(cell);
            cell.QueueFree();
        }
        foreach (var hero in heroes)
        {
            _rows.AddChild(new Label { Text = hero.Name, MouseFilter = MouseFilterEnum.Ignore });
            _rows.AddChild(Box(hero.AiTurns, on => AiToggled?.Invoke(hero.Id, on)));
            _rows.AddChild(Box(hero.AutoReactions, on => AutoReactToggled?.Invoke(hero.Id, on)));
        }
    }

    private static CheckBox Box(bool on, Action<bool> toggled)
    {
        var box = new CheckBox { ButtonPressed = on, FocusMode = FocusModeEnum.None, SizeFlagsHorizontal = SizeFlags.ShrinkCenter };
        box.Toggled += toggled.Invoke;
        return box;
    }

    /// <summary>Open under <paramref name="anchor"/> (a global rect), right edges aligned.</summary>
    public void Open(Rect2 anchor)
    {
        Visible = true;
        ResetSize();
        GlobalPosition = new Vector2(anchor.End.X - Size.X, anchor.End.Y + AnchorGap).Round();
    }

    public void Close() => Visible = false;
}
