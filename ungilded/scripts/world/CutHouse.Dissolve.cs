using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>The house under <see cref="HouseCutaway.Dissolves"/>: the same whole floors, but each goes and comes back in dots, with
/// its closed top, and a floor waits before it comes back.</summary>
public partial class CutHouse
{
    /// <summary>Metres to spare, and seconds that has to hold, before a floor comes back.</summary>
    private const float BackMargin = 0.4f, BackWait = 0.2f;

    private readonly List<HousePart> _parts = new();
    private readonly List<HousePart?> _rooms = new();
    private readonly HashSet<int> _open = new();
    private HouseSkins? _skins;
    private Material? _shade;

    /// <summary>The highest floor that stands. One more than the last means the house is whole.</summary>
    private int _level, _wanted;
    private float _waited;

    /// <summary>True once <see cref="HouseCutaway"/> has set it up to go in dots.</summary>
    public bool Dissolves => _skins != null;

    /// <summary>The floors over the foot and then the roof, or the hanging thing itself.</summary>
    internal IReadOnlyList<HousePart> Parts => _parts;

    internal IEnumerable<HousePart> StandingRooms => _rooms.Where((room, i) => room != null && _open.Contains(i)).Select(room => room!);

    /// <summary>What stands of the house over its footprint, in world metres.</summary>
    internal Aabb Body => new(_corner, Size with { Y = Shown });

    private Vector3 _corner;

    internal void SetUp(HouseSkins skins, IReadOnlyList<OverheadPiece> overhead, float fade, float back)
    {
        _skins = skins;
        _corner = GlobalPosition;
        CloseTops();
        if (Hangs) Visible = true;
        else CutTo(float.PositiveInfinity);
        _parts.AddRange((Hangs ? new Node3D[] { this } : Floors.Skip(1).Concat(Roof != null ? new[] { Roof } : System.Array.Empty<Node3D>()))
            .Select(root => new HousePart(root, skins, overhead) { FadeSeconds = fade, ReturnSeconds = back, Shell = !Hangs && EndsClosed }));
        foreach (var part in _parts) part.Prepare();
        if (Hangs) return;
        (_level, _wanted) = (Floors.Length, Floors.Length);
        _rooms.AddRange(Lids.Select(_ => (HousePart?)null));
        foreach (var lid in Lids) lid.Visible = false;
        _shade = FootShade != null ? skins.Of(FootShade) : null;
        Shown = Size.Y;
    }

    /// <summary>The meshes that ever wear copies.</summary>
    internal IEnumerable<MeshInstance3D> Dressed() => (Hangs ? new Node3D[] { this } : Floors.Skip(1).Concat(Lids).Concat(Roof != null ? new[] { Roof } : System.Array.Empty<Node3D>()))
        .SelectMany(Meshes).OfType<MeshInstance3D>().Where(mesh => mesh.Mesh != null);

    internal IEnumerable<(MeshInstance3D Mesh, Material Over)> Shaded() =>
        FootShade == null ? System.Array.Empty<(MeshInstance3D, Material)>() : Meshes(Floors[0]).OfType<MeshInstance3D>().Where(mesh => mesh.Mesh != null).Select(mesh => (mesh, FootShade));

    /// <summary>Show no more than <paramref name="height"/> metres, less at once and more after a wait.</summary>
    internal void Want(float height, Vector3 from, bool atOnce)
    {
        int level = LevelAt(height);
        if (level > _level && !atOnce)
        {
            level = Mathf.Max(LevelAt(height - BackMargin), _level);
            if (level > _level)
            {
                if (_wanted != level) (_wanted, _waited) = (level, 0f);
                return;
            }
        }
        _wanted = level;
        SetLevel(level, from, atOnce);
    }

    /// <summary>For a hanging thing: go once the houses that hold it are cut.</summary>
    internal void Hang(Vector3 from, bool atOnce) => _parts[0].Go(!Held, from, atOnce);

    /// <returns>True when a floor came back.</returns>
    internal bool Step(float delta, Vector3 from)
    {
        bool rose = false;
        if (_wanted > _level && (_waited += delta) >= BackWait)
        {
            SetLevel(_wanted, from, false);
            rose = true;
        }
        if (_parts.All(part => !part.Moves)) return rose;
        foreach (var part in _parts) part.Step(delta);
        KeepRooms();
        return rose;
    }

    /// <summary>Draw no more than <paramref name="share"/> of a hanging thing, whatever holds it.</summary>
    public void Keep(float share) => _parts[0].View(share, 0f);

    /// <summary>Draw at least <paramref name="share"/> of what is cut off.</summary>
    public void ShowWhole(float share)
    {
        foreach (var part in _parts) part.View(1f, share);
        KeepRooms();
    }

    /// <summary>How far the first thing that goes, over the foot, has gone at a spot of the world: 0 it stands, 1 it is off.</summary>
    public float GoneAt(Vector3 spot) => _parts.Count == 0 ? 0f : _parts[0].GoneAt(new Vector2(spot.X, spot.Z));

    private int LevelAt(float height)
    {
        if (height >= Size.Y) return Floors.Length;
        int top = Floors.Length - 1;
        while (top > 0 && Tops[top] > height) top--;
        return top;
    }

    private void SetLevel(int level, Vector3 from, bool atOnce)
    {
        if (level == _level && !atOnce) return;
        _level = level;
        // The part after the last floor is the roof, and its number is that of a whole house.
        for (int i = 0; i < _parts.Count; i++) _parts[i].Go(i + 1 > level, from, atOnce);
        Shown = level == Floors.Length ? Size.Y : Tops[level];
        if (level < Floors.Length) _open.Add(level);
        KeepRooms();
    }

    /// <summary>The top of a floor shows from when the floor over it starts to go until all that comes back over it is whole.</summary>
    private void KeepRooms()
    {
        foreach (int i in _open.ToList())
        {
            bool covered = i >= _parts.Count || i < _level && _parts.Take(_level).Skip(i).All(part => part.Stands);
            var floor = i > 0 ? _parts[i - 1] : null;
            if (covered || i != _level && floor is { Gone: true })
            {
                Lids[i].Visible = false;
                _open.Remove(i);
                continue;
            }
            Lids[i].Visible = _parts[i].Least < 1f;
            if (floor != null) (_rooms[i] ??= new HousePart(Lids[i], _skins!, System.Array.Empty<OverheadPiece>())).Follow(floor);
        }
        if (_shade != null) KeepShade();
    }

    /// <summary>The foot goes dark in the dots in which the floor over it goes.</summary>
    private void KeepShade()
    {
        var over = _parts[0];
        foreach (var mesh in Meshes(Floors[0]))
        {
            mesh.MaterialOverlay = over.Stands ? null : over.Gone && over.Least <= 0f ? FootShade : _shade;
            if (mesh.MaterialOverlay == _shade) over.Set(mesh);
        }
    }
}
