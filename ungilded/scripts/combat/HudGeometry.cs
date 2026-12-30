using System.Collections.Generic;
using System.Linq;
using Ungilded.Terrain;
using Ungilded.UI;
using Godot;
using PF2e.Core;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// Screen geometry of the fight in HUD pixels: the drawn HUD panels a tip box or a prompt keeps off
/// (the unit cards, the combat log, the timeline with its heading, the open command menu, the mode pill), the board
/// tiles that show outside them, and a unit's rect from its feet to its HP bar.
/// </summary>
public partial class HudGeometry : Node
{
    [Export] public HudRoot Hud { get; set; } = null!;
    [Export] public UnitInspectPanel HeroCard { get; set; } = null!;
    [Export] public UnitInspectPanel ActorCard { get; set; } = null!;
    [Export] public UnitInspectPanel TargetCard { get; set; } = null!;
    [Export] public CombatLogPanel Log { get; set; } = null!;
    [Export] public TurnOrderBar TurnBar { get; set; } = null!;
    [Export] public ActionBar ActionBar { get; set; } = null!;
    [Export] public CommandPromptView CommandPrompt { get; set; } = null!;
    [Export] public OrbitCameraRig CameraRig { get; set; } = null!;
    [Export] public EncounterOwner Encounter { get; set; } = null!;
    [Export] public CombatBoard Board { get; set; } = null!;

    /// <summary>Pixels a unit's rect reaches past its sprite.</summary>
    [Export] public float UnitPadding { get; set; } = 6f;

    private readonly List<Rect2> _panelScratch = new();

    /// <summary>Fill <paramref name="panels"/> with the drawn HUD panels, in HUD pixels.</summary>
    /// <param name="boardCard">Count the target's card, which gives way to the others.</param>
    public void HudPanels(List<Rect2> panels, bool boardCard = true)
    {
        panels.Clear();
        if (Encounter.Session == null) return;
        foreach (var card in new[] { HeroCard, ActorCard })
            if (card.IsVisibleInTree()) panels.Add(card.GetGlobalRect());
        if (boardCard && TargetCard.IsVisibleInTree() && TargetCard.Modulate.A > 0) panels.Add(TargetCard.GetGlobalRect());
        if (Log.IsVisibleInTree() && Log.ShownRect.HasArea()) panels.Add(Log.ShownRect);
        if (TurnBar.IsVisibleInTree()) panels.Add(TurnBar.ContentRect);
        if (ActionBar.MenuRect.HasArea()) panels.Add(ActionBar.MenuRect);
        if (CommandPrompt.Pill.IsVisibleInTree()) panels.Add(CommandPrompt.Pill.GetGlobalRect());
    }

    /// <summary>The tiles whose centre shows on screen outside every HUD panel.</summary>
    public List<PF2eVec> TilesInView(IReadOnlyCollection<PF2eVec> tiles)
    {
        var shown = new List<PF2eVec>(tiles.Count);
        var camera = CameraRig.Camera;
        var screen = Hud.GetGlobalRect();
        var heights = Board.Heights;
        HudPanels(_panelScratch);
        foreach (var tile in tiles)
        {
            var world = GridSpace.GridToWorld(tile, heights);
            if (camera.IsPositionBehind(world)) continue;
            var point = camera.UnprojectPosition(world);
            if (!screen.HasPoint(point) || UnderPanel(point)) continue;
            shown.Add(tile);
        }
        return shown;
    }

    private bool UnderPanel(Vector2 point)
    {
        foreach (var panel in _panelScratch)
            if (panel.HasPoint(point)) return true;
        return false;
    }

    /// <summary>The unit's padded screen rect from its feet to its HP bar, one footprint wide, or
    /// null when it has no visible token or part of it is behind the camera.</summary>
    public Rect2? UnitScreenRect(ICharacter unit)
    {
        if (Board.Units.Shown(unit.UniqueId) is not { } visual || !visual.IsVisibleInTree()) return null;
        var camera = CameraRig.Camera;
        var right = camera.GlobalBasis.X * (TeamRing.RadiusPerTile * unit.TileWidth);
        var feet = visual.GlobalPosition;
        var head = feet + Vector3.Up * visual.HpBarHeight;
        var points = new[] { feet - right, feet + right, head - right, head + right };
        if (points.Any(camera.IsPositionBehind)) return null;
        var screen = points.Select(camera.UnprojectPosition).ToArray();
        var rect = new Rect2(screen[0], Vector2.Zero);
        foreach (var p in screen) rect = rect.Expand(p);
        return rect.Grow(UnitPadding);
    }

    /// <summary>The unit's screen rect merged with its name plate and its HP bar when they show.</summary>
    public Rect2? UnitWithPlate(ICharacter unit)
    {
        if (Board.Units.Shown(unit.UniqueId) is not { } visual || UnitScreenRect(unit) is not { } rect) return null;
        if (visual.HpPlate.IsVisibleInTree()) rect = rect.Merge(visual.HpPlate.ScreenRect(CameraRig.Camera, visual.HpPlate.Nudge));
        return visual.Plate.PlateVisible ? rect.Merge(visual.Plate.PlateRect(CameraRig.Camera)) : rect;
    }

    /// <summary>The largest part of <paramref name="rect"/> outside <paramref name="cover"/>, or null
    /// when the cover hides all of it.</summary>
    public static Rect2? OutsideOf(Rect2 rect, Rect2 cover)
    {
        if (!rect.Intersects(cover)) return rect;
        var parts = new[]
        {
            new Rect2(rect.Position, new Vector2(cover.Position.X - rect.Position.X, rect.Size.Y)),
            new Rect2(new Vector2(cover.End.X, rect.Position.Y), new Vector2(rect.End.X - cover.End.X, rect.Size.Y)),
            new Rect2(rect.Position, new Vector2(rect.Size.X, cover.Position.Y - rect.Position.Y)),
            new Rect2(new Vector2(rect.Position.X, cover.End.Y), new Vector2(rect.Size.X, rect.End.Y - cover.End.Y)),
        };
        Rect2? best = null;
        foreach (var part in parts)
            if (part.Size.X > 0 && part.Size.Y > 0 && (best == null || part.Area > best.Value.Area)) best = part;
        return best;
    }

    public static Rect2 QuadBounds(Vector2[] quad)
    {
        var rect = new Rect2(quad[0], Vector2.Zero);
        foreach (var corner in quad) rect = rect.Expand(corner);
        return rect;
    }

    /// <summary>The corners in the order the spotlight shader expects: positive shoelace area on screen.</summary>
    public static Vector2[] Clockwise(Vector2[] corners)
    {
        float area = 0;
        for (int i = 0; i < corners.Length; i++)
        {
            var a = corners[i];
            var b = corners[(i + 1) % corners.Length];
            area += a.X * b.Y - b.X * a.Y;
        }
        if (area < 0) System.Array.Reverse(corners);
        return corners;
    }
}
