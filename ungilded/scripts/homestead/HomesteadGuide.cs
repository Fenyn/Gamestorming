using System;
using Godot;
using Ungilded.Fishing;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <summary>The maps of the homestead: the small one in the corner while the party is free to walk, and the large one on the map key.
/// It runs while the game is paused, so the small one goes when a menu opens.</summary>
public partial class HomesteadGuide : Node
{
    [Export] public HomesteadMode Mode { get; set; } = null!;
    [Export] public Minimap Minimap { get; set; } = null!;
    [Export] public HomesteadMapScreen Map { get; set; } = null!;
    [Export] public Angler Angler { get; set; } = null!;

    private bool Free => Mode.IsFree && !Angler.Out;

    public override void _Ready() => Mode.Hud.MapKey.Clicked += _ => Open();

    public override void _Process(double delta) => Minimap.Track(Free ? Mode.Field : null, delta);

    public override void _UnhandledInput(InputEvent e)
    {
        if (!Free || !e.IsActionPressed(InputNames.Map)) return;
        GetViewport().SetInputAsHandled();
        Open();
    }

    private void Open()
    {
        if (Free) Map.Open(Mode.Field, Mode.State);
    }
}
