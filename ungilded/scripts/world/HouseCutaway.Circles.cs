using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>A small round hole over a hero or a townsperson who stands behind a floor, a roof or a wall that stays up. It is the
/// hole the sewer opens in a pillar.</summary>
public partial class HouseCutaway
{
    /// <summary>Seconds a hole takes to grow, and to close.</summary>
    [Export] public float HoleSeconds { get; set; } = 0.28f;

    /// <summary>The length of the list in house_dissolve.gdshaderinc.</summary>
    private const int MostHoles = 8;

    /// <summary>Metres above the feet: the middle of a hole, and the two spots of which one has to be hidden.</summary>
    private const float Chest = 0.8f, Waist = 0.9f, Head = 1.6f;

    /// <summary>Metres round a line of sight in which a part takes part in the hole, so that no hole is half open.</summary>
    private const float HoleReach = 1.5f;

    private sealed class Hole
    {
        public Vector3 Feet;
        public float Open;
        public readonly HashSet<HousePart> Parts = new();
    }

    private readonly Dictionary<ulong, Hole> _holes = new();
    private readonly List<(ulong Id, Vector3 Feet)> _figures = new();
    private HashSet<HousePart> _holed = new();

    /// <summary>Who must not be hidden: the party, and the townsfolk in the zones it is in. Nobody shows through from another street.</summary>
    public void SetFigures(IEnumerable<Node3D> party, IEnumerable<Node3D> townsfolk)
    {
        _figures.Clear();
        _figures.AddRange(party.Concat(townsfolk.Where(person => _inside.Keys.Any(zone => Within(zone, person.GlobalPosition))))
            .Select(body => (body.GetInstanceId(), body.GlobalPosition)));
    }

    private static bool Within(Area3D zone, Vector3 at)
    {
        var shape = (CollisionShape3D)zone.GetChild(0);
        var (off, size) = (shape.ToLocal(at), ((BoxShape3D)shape.Shape).Size);
        return Mathf.Abs(off.X) <= size.X * 0.5f && Mathf.Abs(off.Z) <= size.Z * 0.5f;
    }

    private void StepCircles(Camera3D camera, float delta)
    {
        if (_figures.Count == 0 && _holes.Count == 0) return;
        var eye = camera.GlobalPosition;
        var hidden = new HashSet<ulong>();
        foreach (var (id, feet) in _figures)
        {
            var parts = camera.IsPositionInFrustum(feet + Vector3.Up * Chest) ? Hiding(feet, eye).ToList() : new List<HousePart>();
            bool behind = parts.Count > 0;
            if (behind) hidden.Add(id);
            if (!_holes.TryGetValue(id, out var hole))
            {
                if (!behind || _holes.Count >= MostHoles) continue;
                hole = _holes[id] = new Hole();
            }
            hole.Feet = feet;
            hole.Parts.UnionWith(parts);
        }
        foreach (var (id, hole) in _holes.ToList())
        {
            hole.Open = Mathf.MoveToward(hole.Open, hidden.Contains(id) ? 1f : 0f, delta / Mathf.Max(0.001f, HoleSeconds));
            if (hole.Open <= 0f) _holes.Remove(id);
        }
        var holed = _holes.Values.SelectMany(hole => hole.Parts).ToHashSet();
        foreach (var part in _holed.Where(part => !holed.Contains(part))) part.Hole(false);
        foreach (var part in holed) part.Hole(true);
        _holed = holed;
        var list = new Vector4[MostHoles];
        int count = 0;
        foreach (var hole in _holes.Values)
        {
            var at = hole.Feet + Vector3.Up * Chest;
            list[count++] = new Vector4(at.X, at.Y, at.Z, Mathf.SmoothStep(0f, 1f, hole.Open));
        }
        _skins.SetHoles(list, count);
    }

    /// <summary>The parts a hole over a figure goes through, or none while nothing that stays up hides it. Hanging things that fade by
    /// themselves are not among them.</summary>
    private IEnumerable<HousePart> Hiding(Vector3 feet, Vector3 eye)
    {
        var (waist, head) = (feet + Vector3.Up * Waist, feet + Vector3.Up * Head);
        bool Crosses(Aabb box) => box.IntersectsSegment(waist, eye) || box.IntersectsSegment(head, eye);
        var things = Houses.Where(h => h.Hangs).SelectMany(h => h.Parts).Where(part => !part.Goes && !part.FadesItself && Crosses(part.Box));
        // The footprint, and not the boxes of the floors: whoever leans on a wall is inside the box of its sills and eaves.
        var houses = Houses.Where(h => !h.Hangs && Crosses(h.Body)).ToList();
        return houses.Count == 0 ? things : things.Concat(houses.Concat(Houses.Where(h => !h.Hangs && Crosses(h.Body.Grow(HoleReach)))).Distinct()
            .SelectMany(h => h.Parts.Where(part => !part.Goes).Concat(h.StandingRooms)));
    }
}
