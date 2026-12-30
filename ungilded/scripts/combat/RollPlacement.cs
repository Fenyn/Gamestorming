using System.Collections.Generic;
using System.Threading;
using System.Threading.Tasks;
using Godot;
using PF2e.Core;
using Ungilded.UI;

namespace Ungilded.Combat;

/// <summary>Finds the place of a roll: in the middle of the screen across, and as near mid height as the fighters it is
/// about and the open panels allow. The camera stays where it is.</summary>
public partial class RollPlacement : Node
{
    [Export] public CenterRoll Dice { get; set; } = null!;
    [Export] public HudGeometry Geometry { get; set; } = null!;
    [Export] public HeroFaceStrip HeroFaces { get; set; } = null!;

    /// <summary>The highest and lowest middle of a roll, as parts of the screen's height.</summary>
    [Export] public float Highest { get; set; } = 0.18f;
    [Export] public float Lowest { get; set; } = 0.72f;
    /// <summary>The top of the screen belongs to big moments, so a roll goes above this only when it must.</summary>
    [Export] public float KeepUnder { get; set; } = 0.34f;
    [Export] public float Step { get; set; } = 6;

    /// <summary>A roll waits this long at most for the camera to come to rest.</summary>
    [Export] public float CameraWait { get; set; } = 0.6f;
    /// <summary>Metres a second under which the camera counts as resting.</summary>
    [Export] public float RestSpeed { get; set; } = 0.4f;

    /// <summary>What it costs to cover a pixel of a panel, of the target and of the others.</summary>
    private const float PanelCost = 100, TargetCost = 20, OtherCost = 1;

    private readonly List<Rect2> _panels = new();

    /// <summary>Wait for a camera that still follows a walk or turns to an action, so the roll is placed on the view it will be seen in.</summary>
    public async Task CameraRests(CancellationToken token)
    {
        var tree = GetTree();
        for (double waited = 0; waited < CameraWait;)
        {
            if (GetViewport().GetCamera3D() is not { } camera) return;
            var from = camera.GlobalPosition;
            await ToSignal(tree, SceneTree.SignalName.ProcessFrame);
            token.ThrowIfCancellationRequested();
            if (!IsInstanceValid(this) || !IsInsideTree()) return;
            double delta = GetProcessDeltaTime();
            waited += delta;
            if (!IsInstanceValid(camera) || camera.GlobalPosition.DistanceTo(from) <= RestSpeed * delta) return;
        }
    }

    /// <param name="target">Kept clear first when nothing clears them all.</param>
    public void Place(ICharacter? target, IEnumerable<ICharacter> others)
    {
        var screen = Geometry.Hud.GetGlobalRect();
        Geometry.HudPanels(_panels, boardCard: false);
        if (HeroFaces.IsVisibleInTree()) _panels.Add(HeroFaces.GetGlobalRect());
        var keep = new List<(Rect2 Rect, float Cost)>();
        foreach (var panel in _panels) keep.Add((panel, PanelCost));
        if (target != null && Geometry.UnitWithPlate(target) is { } struck) keep.Add((struck, TargetCost));
        foreach (var other in others)
            if (other != target && Geometry.UnitWithPlate(other) is { } body) keep.Add((body, OtherCost));

        float middle = screen.GetCenter().Y, best = middle, least = float.MaxValue;
        for (float y = screen.Size.Y * Highest; y <= screen.Size.Y * Lowest; y += Step)
        {
            var roll = new Rect2(new Vector2(screen.GetCenter().X, screen.Position.Y + y) - Dice.RollSize / 2, Dice.RollSize);
            float cost = Mathf.Abs(roll.GetCenter().Y - middle);
            if (y < screen.Size.Y * KeepUnder) cost += screen.Size.Y;
            foreach (var (rect, weight) in keep) if (rect.Intersects(roll)) cost += rect.Intersection(roll).Area * weight + screen.Size.Y * weight;
            if (cost >= least) continue;
            (least, best) = (cost, roll.GetCenter().Y);
        }
        Dice.Middle = new Vector2(screen.GetCenter().X, best);
    }
}
