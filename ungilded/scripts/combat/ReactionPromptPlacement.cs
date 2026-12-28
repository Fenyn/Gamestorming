using System.Collections.Generic;
using Ungilded.UI;
using Godot;

namespace Ungilded.Combat;

/// <summary>Keeps the reaction prompt beside the creature that set it off, every frame, with the
/// pointer at it. The box never covers the reactor and keeps off the HUD panels and the
/// roll banner where it can. With the creature off screen the box sits beside the reactor;
/// with neither on screen it docks at the bottom centre.</summary>
public partial class ReactionPromptPlacement : Node
{
    [Export] public ReactionPromptPanel Prompt { get; set; } = null!;
    [Export] public HudRoot Hud { get; set; } = null!;
    [Export] public HeroFaceStrip HeroFaces { get; set; } = null!;
    [Export] public DiceRollPanel Dice { get; set; } = null!;
    [Export] public OrbitCameraRig CameraRig { get; set; } = null!;
    [Export] public HudGeometry Geometry { get; set; } = null!;
    [Export] public HudSelection Selection { get; set; } = null!;
    [Export] public CombatBoard Board { get; set; } = null!;

    /// <summary>Pixels under a docked prompt, from the bottom of the screen.</summary>
    [Export] public float DockRise { get; set; } = 160f;

    private readonly List<Rect2> _panels = new();
    private readonly List<Rect2> _keepOff = new();

    /// <summary>The rect the prompt sits beside (the triggering creature and its plate, or the
    /// reactor when the creature is off screen), or null while it is docked.</summary>
    public Rect2? TriggerRect { get; private set; }

    /// <summary>The reactor and its plate, which the prompt keeps off, or null when it is the
    /// trigger rect or off screen.</summary>
    public Rect2? ReactorRect { get; private set; }

    public void Layout()
    {
        if (!Prompt.Visible) return;
        var screen = Hud.GetGlobalRect();
        var source = OnScreen(UnitWithPlate(Selection.ReactionSourceId), screen);
        var reactor = OnScreen(UnitWithPlate(Selection.ReactorId), screen);
        var trigger = source ?? reactor;
        TriggerRect = trigger;
        ReactorRect = source != null ? reactor : null;
        if (trigger is not { } bounds)
        {
            Prompt.DockBottom(new Rect2(screen.Position.X, screen.End.Y - DockRise, screen.Size.X, DockRise));
            return;
        }
        Geometry.HudPanels(_panels, boardCard: false);
        if (HeroFaces.IsVisibleInTree()) _panels.Add(HeroFaces.GetGlobalRect());
        if (Dice.IsVisibleInTree()) _panels.Add(Dice.GetGlobalRect());
        _keepOff.Clear();
        if (ReactorRect is { } reactorRect) _keepOff.Add(reactorRect);
        Prompt.Place(bounds, bounds.GetCenter(), _panels, _keepOff);
    }

    /// <summary>The unit's screen rect merged with its name plate when the plate shows.</summary>
    private Rect2? UnitWithPlate(int? id)
    {
        if (id is not { } uid || !Board.Units.TryGetValue(uid, out var visual)
            || Geometry.UnitScreenRect(visual.Character) is not { } rect) return null;
        return visual.Plate.PlateVisible ? rect.Merge(visual.Plate.PlateRect(CameraRig.Camera)) : rect;
    }

    private static Rect2? OnScreen(Rect2? rect, Rect2 screen)
        => rect is { } r && r.Intersects(screen) ? r.Intersection(screen) : null;
}
