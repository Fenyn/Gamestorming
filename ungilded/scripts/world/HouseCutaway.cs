using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>
/// Cuts down the houses between the camera and the part of a town the party stands in. Each zone is a box over one street or
/// yard. Every house keeps as many floors as it can without covering any ground of an occupied zone. The cut depends on the
/// zone and the camera's angle, not on where in the zone the party is, so nothing changes while they walk along a street.
/// The sewer's walls have their own cutaway (<see cref="Terrain.CutawayMap"/>).
/// </summary>
public partial class HouseCutaway : Node3D
{
    [Export] public CutHouse[] Houses { get; set; } = System.Array.Empty<CutHouse>();

    /// <summary>Boxes that watch the party's bodies. Each holds one box shape.</summary>
    [Export] public Area3D[] Zones { get; set; } = System.Array.Empty<Area3D>();

    /// <summary>Metres between the points of a zone that are kept clear.</summary>
    [Export] public float SampleMetres { get; set; } = 0.7f;

    /// <summary>Metres a house counts as wider than its footprint, for jutting floors and eaves.</summary>
    [Export] public float Overhang { get; set; } = 0.6f;

    /// <summary>Metres above the ground at which the jutting floors begin.</summary>
    [Export] public float OverhangFrom { get; set; } = 2.4f;

    /// <summary>Degrees the camera turns or tilts before the cut is worked out again.</summary>
    [Export] public float TurnDegrees { get; set; } = 3f;

    /// <summary>What goes or comes back does so in dots that spread outward from the party. False switches it in one frame.</summary>
    [Export] public bool Dissolves { get; set; } = true;

    /// <summary>False shows every house whole.</summary>
    public bool Cutting { get; set; } = true;

    private readonly HashSet<CutHouse> _held = new();
    private readonly Dictionary<Area3D, int> _inside = new();
    private Vector3 _worked;
    private List<Vector3>? _spreadOf;
    private (Vector3 Middle, Vector3 Half) _spread;
    private bool _changed = true;

    public override void _Ready()
    {
        foreach (var zone in Zones)
        {
            zone.BodyEntered += _ => Count(zone, 1);
            zone.BodyExited += _ => Count(zone, -1);
        }
    }

    public void Refresh() => _changed = true;

    /// <summary>Leave <paramref name="house"/> as it stands until <see cref="Release"/>.</summary>
    public void Hold(CutHouse house) => _held.Add(house);

    public void Release(CutHouse house)
    {
        if (_held.Remove(house)) Refresh();
    }

    public override void _Process(double delta)
    {
        if (GetViewport().GetCamera3D() is not { } camera) return;
        if (Dissolves && _overhead != null)
        {
            Dissolve(camera, (float)delta);
            return;
        }
        var back = camera.GlobalBasis.Z;
        if (!_changed && back.AngleTo(_worked) < Mathf.DegToRad(TurnDegrees)) return;
        _changed = false;
        _worked = back;
        var points = KeptClear();
        foreach (var house in Houses.Where(h => !h.Hangs && !_held.Contains(h))) house.CutTo(Cutting ? Allowed(house, points, back) : float.PositiveInfinity);
        foreach (var thing in Houses.Where(h => h.Hangs)) thing.Visible = thing.Held;
    }

    private List<Vector3> KeptClear() => _inside.Keys.SelectMany(Ground).ToList();

    /// <summary>The middle of the points and half their spread: most houses are told apart from all of them in one step.</summary>
    private static (Vector3 Middle, Vector3 Half) Spread(List<Vector3> points)
    {
        if (points.Count == 0) return default;
        var (low, high) = (points[0], points[0]);
        foreach (var point in points) (low, high) = (low.Min(point), high.Max(point));
        return ((low + high) * 0.5f, (high - low) * 0.5f);
    }

    private void Count(Area3D zone, int by)
    {
        int now = _inside.GetValueOrDefault(zone) + by;
        if (now > 0) _inside[zone] = now;
        else if (_inside.Count > 1) _inside.Remove(zone);
        else _inside[zone] = 0;
        // The last zone stays until the party is in another, so the houses do not jump up between two.
        if (now > 0) foreach (var left in _inside.Where(z => z.Value <= 0).Select(z => z.Key).ToList()) _inside.Remove(left);
        _changed = true;
    }

    private IEnumerable<Vector3> Ground(Area3D zone)
    {
        var shape = (CollisionShape3D)zone.GetChild(0);
        var size = ((BoxShape3D)shape.Shape).Size;
        var corner = ToLocal(shape.GlobalPosition) - size * 0.5f;
        for (float x = 0f; x <= size.X; x += SampleMetres)
            for (float z = 0f; z <= size.Z; z += SampleMetres)
                yield return new Vector3(corner.X + x, 0f, corner.Z + z);
    }

    /// <summary>The height above the house's own foot at which it starts to cover one of the points.</summary>
    private float Allowed(CutHouse house, List<Vector3> points, Vector3 back)
    {
        float least = float.PositiveInfinity;
        // Read once: each read of a node's property is a call into the engine.
        var (foot, size) = (house.Position, house.Size);
        if (_spreadOf != points) (_spreadOf, _spread) = (points, Spread(points));
        var (near, far) = Through(foot, size, _spread.Middle, back, Overhang + _spread.Half.X, Overhang + _spread.Half.Z);
        if (near >= far) return least;
        foreach (var point in points)
        {
            var (from, to) = Through(foot, size, point, back, 0f, 0f);
            if (from < to) least = Mathf.Min(least, from * back.Y - foot.Y);
            // The floors above the first stand out over the street, and hide nothing lower than their own underside.
            (from, to) = Through(foot, size, point, back, Overhang, Overhang);
            if (from < to && to * back.Y - foot.Y > OverhangFrom) least = Mathf.Min(least, Mathf.Max(from * back.Y - foot.Y, OverhangFrom));
        }
        return least;
    }

    /// <summary>Where the line from <paramref name="point"/> to the camera goes into the house's footprint and out of it.</summary>
    private static (float From, float To) Through(Vector3 foot, Vector3 size, Vector3 point, Vector3 back, float widerX, float widerZ)
    {
        float from = 0f, to = float.PositiveInfinity;
        Clip(foot.X - widerX - point.X, foot.X + size.X + widerX - point.X, back.X, ref from, ref to);
        Clip(foot.Z - widerZ - point.Z, foot.Z + size.Z + widerZ - point.Z, back.Z, ref from, ref to);
        return (from, to);
    }

    private static void Clip(float low, float high, float along, ref float from, ref float to)
    {
        if (Mathf.Abs(along) < 0.0001f)
        {
            if (low > 0f || high < 0f) to = -1f;
            return;
        }
        float a = low / along, b = high / along;
        from = Mathf.Max(from, Mathf.Min(a, b));
        to = Mathf.Min(to, Mathf.Max(a, b));
    }
}
