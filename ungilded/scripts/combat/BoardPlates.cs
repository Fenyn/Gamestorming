using System.Collections.Generic;
using Godot;

namespace Ungilded.Combat;

/// <summary>
/// A name plate for the reactor; a letter
/// badge on every living enemy, so the board matches the log ("Goblin B") while the timeline numbers
/// change each turn. Each frame, plates and HP plates step aside so none covers another.
/// </summary>
public partial class BoardPlates : Node
{
    [Export] public OrbitCameraRig CameraRig { get; set; } = null!;
    [Export] public HudSelection Selection { get; set; } = null!;
    [Export] public EncounterOwner Encounter { get; set; } = null!;
    [Export] public CombatBoard Board { get; set; } = null!;

    /// <summary>The most plate heights one plate moves to clear the plates before it.</summary>
    [Export] public int NudgeSteps { get; set; } = 6;

    /// <summary>Screen pixels between the near corner of a swarm's space and its HP plate, while others stand in it.</summary>
    [Export] public float SwarmPlateDrop { get; set; } = 16f;

    private readonly Dictionary<WorldHpBar, float> _dropped = new();
    private readonly Dictionary<WorldHpBar, WorldHpBar> _carrying = new();
    private readonly HashSet<UnitVisual3D> _inSwarm = new();
    private readonly List<Vector4> _crowd = new();
    private readonly List<Rect2> _taken = new();
    private readonly List<NamePlate3D> _visiblePlates = new();
    private readonly List<(float Depth, WorldHpBar Bar)> _hpPlates = new();

    private static readonly System.Comparison<NamePlate3D> ByLane = (a, b) => ((int)a.Lane).CompareTo((int)b.Lane);

    private static readonly System.Comparison<(float Depth, WorldHpBar Bar)> NearestFirst =
        (a, b) => a.Depth.CompareTo(b.Depth);

    public void Refresh()
    {
        // A fight that closes while the player picks a target ends the pick after the board has left the tree.
        if (!IsInsideTree() || Encounter.Session is not { } session) return;
        int? actor = session.CurrentActor?.UniqueId;
        foreach (var (id, visual) in Board.Units)
        {
            bool target = id == Selection.PlayerTargetId || id == Selection.ActionTargetId;
            // FFT style: the crystal, the card and the timeline mark the actor, and the board card or tag
            // names a target or the trigger of a reaction prompt, so only a reactor carries its name over the board.
            bool plate = id == Selection.ReactorId;
            // The enemy letter rides with the timeline number beside the HP bar ("3C"); the separate
            // badge shows only when the unit has no number (off the timeline).
            bool badge = visual.Character.TeamId != 1 && visual.Character.Health?.IsAlive == true
                && visual.TimelineNumberText.Length == 0;
            var lane = id == actor ? PlateLane.Head : id == Selection.ReactorId && !target ? PlateLane.Crown : PlateLane.Foot;
            visual.Plate.SetMode(plate && !Selection.Finished, badge && !Selection.Finished, lane);
        }
        Layout();
    }

    /// <summary>Each visible plate keeps its lane; one that would cover an earlier plate or a Dying
    /// badge moves further along its lane until it is clear.</summary>
    public void Layout()
    {
        var camera = CameraRig.Camera;
        _taken.Clear();
        _visiblePlates.Clear();
        _hpPlates.Clear();
        _carrying.Clear();
        foreach (var visual in Board.Units.Values)
        {
            var bar = visual.HpPlate;
            if (!visual.Ridden && !bar.Muted && bar.IsVisibleInTree() && !camera.IsPositionBehind(bar.GlobalPosition))
                _hpPlates.Add((ZoomScale.Depth(camera, bar.GlobalPosition), bar));
            if (visual.Carrier is { } mount) _carrying[bar] = mount.HpPlate;
            if (visual.Plate.PlateVisible) _visiblePlates.Add(visual.Plate);
        }
        ShareSpaces(camera);
        LayoutHpPlates(camera);
        foreach (var visual in Board.Units.Values)
            if (visual.Dying.ScreenRect(camera) is { } badge) _taken.Add(badge);
        if (_visiblePlates.Count == 0) return;
        _visiblePlates.Sort(ByLane);
        foreach (var plate in _visiblePlates)
        {
            // Measure each candidate nudge without moving the plate; move it once, only on change.
            float nudge = 0;
            var rect = plate.PlateRect(camera, nudge);
            for (int step = 1; step <= NudgeSteps && Overlaps(rect); step++)
            {
                nudge = step * rect.Size.Y;
                rect = plate.PlateRect(camera, nudge);
            }
            if (!Mathf.IsEqualApprox(plate.Nudge, nudge)) plate.SetNudge(nudge);
            _taken.Add(rect);
        }
    }

    /// <summary>In a pack the numbered HP plates land on each other's bars. The plate nearest the
    /// camera keeps its place; each one behind steps up the screen until it is clear.</summary>
    private void LayoutHpPlates(Camera3D camera)
    {
        _hpPlates.Sort(NearestFirst);
        foreach (var (_, bar) in _hpPlates)
        {
            bool dropped = _dropped.TryGetValue(bar, out float start);
            if (_carrying.ContainsKey(bar)) start = bar.ScreenRect(camera, 0).Size.Y;
            float nudge = start;
            var rect = bar.ScreenRect(camera, nudge);
            for (int step = 1; step <= NudgeSteps && Overlaps(rect); step++)
            {
                nudge = start + step * rect.Size.Y * (dropped ? -1 : 1);
                rect = bar.ScreenRect(camera, nudge);
            }
            if (!Mathf.IsEqualApprox(bar.Nudge, nudge)) bar.SetNudge(nudge, camera);
            _taken.Add(rect);
            if (!_carrying.TryGetValue(bar, out var under)) continue;
            // The mount's plate hangs directly under its rider's, so the two read as one pair.
            under.RestPosition = under.GetParent<Node3D>().ToLocal(bar.GetParent<Node3D>().ToGlobal(bar.RestPosition));
            under.SetNudge(nudge - rect.Size.Y, camera);
            _taken.Add(under.ScreenRect(camera, under.Nudge));
        }
    }

    /// <summary>A swarm with others in its space shows its HP plate under the space, clear of their bodies and plates.
    /// The swarm and the others are told of each other, for the look of the crowd.</summary>
    private void ShareSpaces(Camera3D camera)
    {
        _dropped.Clear();
        _inSwarm.Clear();
        foreach (var swarm in Board.Units.Values)
        {
            if (!swarm.IsSwarm) continue;
            _crowd.Clear();
            float half = swarm.Character.TileWidth * 0.5f;
            var centre = swarm.GlobalPosition;
            foreach (var other in Board.Units.Values)
            {
                var gap = other.GlobalPosition - centre;
                if (other == swarm || !other.IsVisibleInTree() || other.Character.Health?.IsDead == true
                    || Mathf.Abs(gap.X) >= half || Mathf.Abs(gap.Z) >= half) continue;
                _inSwarm.Add(other);
                _crowd.Add(new Vector4(other.GlobalPosition.X, other.GlobalPosition.Y, other.GlobalPosition.Z, other.HpBarHeight));
            }
            swarm.ShowCrowd(_crowd);
            if (_crowd.Count == 0 || camera.IsPositionBehind(swarm.HpPlate.GlobalPosition)) continue;
            float near = float.MinValue;
            foreach (float x in new[] { -half, half })
                foreach (float z in new[] { -half, half })
                    near = Mathf.Max(near, camera.UnprojectPosition(centre + new Vector3(x, 0, z)).Y);
            _dropped[swarm.HpPlate] = swarm.HpPlate.ScreenRect(camera, 0).GetCenter().Y - near - SwarmPlateDrop;
        }
        foreach (var visual in Board.Units.Values) visual.SetInSwarm(_inSwarm.Contains(visual));
    }

    private bool Overlaps(Rect2 rect)
    {
        foreach (var taken in _taken)
            if (taken.Intersects(rect)) return true;
        return false;
    }
}
