using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>One floor, roof, lid or hanging thing of the ward that goes and comes back in dots. The dots spread outward from where the
/// party stood when the change began. A change of mind runs the same dots backwards from where they are.</summary>
public sealed class HousePart
{
    private const GeometryInstance3D.ShadowCastingSetting On = GeometryInstance3D.ShadowCastingSetting.On,
        Off = GeometryInstance3D.ShadowCastingSetting.Off, Only = GeometryInstance3D.ShadowCastingSetting.ShadowsOnly;

    // house_dissolve.gdshaderinc has the same two.
    private const float Speed = 48f, Far = 24f;

    private static readonly StringName Sweep = "sweep", ViewShare = "view_share";

    /// <summary>A mesh and the materials it wore before it was dressed.</summary>
    private sealed class Skin(MeshInstance3D mesh)
    {
        public MeshInstance3D Mesh => mesh;
        public Material? Over;
        public Material?[] Own = System.Array.Empty<Material?>();
    }

    private readonly HouseSkins _skins;
    private readonly List<Skin> _meshes = new();
    private readonly List<GeometryInstance3D> _others = new();
    private readonly List<OverheadPiece> _shared = new();
    private readonly HashSet<GeometryInstance3D> _castsNone = new();

    private Aabb _box;
    private bool _gone, _back, _dressed, _hidden, _holed;
    private Vector2 _from;
    private float _clock, _ends, _way;
    private float _most = 1f, _least;
    private Vector4 _sweep = new(0f, 0f, -1f, 1f);

    /// <summary>Seconds one spot takes to go, and to come back.</summary>
    public float FadeSeconds { get; set; } = 0.3f;
    public float ReturnSeconds { get; set; } = 0.45f;

    /// <summary>True for a floor or a roof with nothing in it: the backs of its walls are not drawn while it is thin.</summary>
    public bool Shell { get; init; }

    public Node3D Root { get; }

    /// <summary>True while the dots run.</summary>
    public bool Moves => _way != 0f;

    /// <summary>All of it is there, or none of it, and nothing runs.</summary>
    public bool Stands => !_gone && !Moves;
    public bool Gone => _gone && !Moves;

    /// <summary>Off, or on its way.</summary>
    public bool Goes => _gone;

    /// <summary>The share a view draws at the least.</summary>
    public float Least => _least;

    /// <summary>True for a thing that thins out by itself when somebody is behind it.</summary>
    public bool FadesItself => _shared.Any(piece => piece.Root == Root);

    /// <summary>In world metres.</summary>
    public Aabb Box => _box;

    /// <param name="overhead">Pieces that fade by themselves. One that is this part, or in it, goes on wearing its own copies.</param>
    public HousePart(Node3D root, HouseSkins skins, IEnumerable<OverheadPiece> overhead)
    {
        (Root, _skins) = (root, skins);
        _shared.AddRange(overhead.Where(piece => piece.Root == root || root.IsAncestorOf(piece.Root)));
        var theirs = _shared.SelectMany(piece => piece.Meshes).ToHashSet();
        var all = root.FindChildren("*", nameof(GeometryInstance3D), owned: false).Cast<GeometryInstance3D>();
        if (root is GeometryInstance3D self) all = all.Prepend(self);
        foreach (var found in all)
        {
            if (found.CastShadow == Off) _castsNone.Add(found);
            if (found is not MeshInstance3D { Mesh: not null } mesh)
            {
                _others.Add(found);
                continue;
            }
            if (!theirs.Contains(mesh)) _meshes.Add(new Skin(mesh));
            var box = found.GlobalTransform * found.GetAabb();
            _box = _box.HasVolume() || _box.HasSurface() ? _box.Merge(box) : box;
        }
    }

    /// <summary>Make the copies now, so that none is made on the frame the part first changes.</summary>
    public void Prepare()
    {
        foreach (var skin in _meshes)
            for (int i = 0; i < skin.Mesh.Mesh.GetSurfaceCount(); i++) _skins.Of(skin.Mesh.GetActiveMaterial(i), skin.Mesh);
    }

    public void Go(bool gone, Vector3 from, bool atOnce)
    {
        if (atOnce)
        {
            if (gone == _gone && !Moves) return;
            (_gone, _way) = (gone, 0f);
            Draw();
            return;
        }
        if (gone == _gone) return;
        _gone = gone;
        if (!Moves)
        {
            (_back, _clock, _from) = (!gone, 0f, new Vector2(from.X, from.Z));
            _ends = Mathf.Min(Farthest(), Far) / Speed + Seconds;
        }
        _way = gone != _back ? 1f : -(_back ? ReturnSeconds / FadeSeconds : FadeSeconds / ReturnSeconds);
        Draw();
    }

    public void Step(float delta)
    {
        if (!Moves) return;
        _clock += delta * _way;
        if (_clock <= 0f || _clock >= _ends) _way = 0f;
        Draw();
    }

    /// <summary>Draw no more than <paramref name="most"/> of it and at least <paramref name="least"/>, whatever the cut is.
    /// 1 and 0 end that.</summary>
    public void View(float most, float least)
    {
        if (most == _most && least == _least) return;
        (_most, _least) = (most, least);
        Draw();
    }

    /// <summary>Be as far gone as <paramref name="other"/>: the rooms on a floor go with it.</summary>
    public void Follow(HousePart other)
    {
        if (Stands && other.Stands && _most == other._most && _least == other._least) return;
        (_gone, _back, _from, _clock, _ends, _way, _most, _least) = (other._gone, other._back, other._from, other._clock, other._ends, other._way, other._most, other._least);
        Draw();
    }

    /// <summary>Open or shut to the round holes of house_dissolve.gdshaderinc.</summary>
    public void Hole(bool holed)
    {
        if (holed == _holed) return;
        _holed = holed;
        Draw();
    }

    private float Seconds => _back ? ReturnSeconds : FadeSeconds;

    private float Farthest()
    {
        var (low, high) = (_box.Position, _box.End);
        return new Vector2(Mathf.Max(Mathf.Abs(low.X - _from.X), Mathf.Abs(high.X - _from.X)), Mathf.Max(Mathf.Abs(low.Z - _from.Y), Mathf.Abs(high.Z - _from.Y))).Length();
    }

    private void Draw()
    {
        _sweep = Moves ? new Vector4(_from.X, _from.Y, _clock, _back ? -Seconds : Seconds) : new Vector4(0f, 0f, _gone ? 1000f : -1f, 1f);
        bool hidden = Gone && _least <= 0f || _most <= 0f;
        bool dressed = !hidden && (Moves || Gone || _holed || _most < 1f);
        if (hidden != _hidden) Hide(hidden);
        if (dressed != _dressed) Dress(dressed);
        if (!dressed) return;
        foreach (var skin in _meshes) Set(skin.Mesh);
        foreach (var piece in _shared) foreach (var mesh in piece.Meshes) Set(mesh);
        if (_others.Count == 0) return;
        float middle = GoneAt(new Vector2(_box.GetCenter().X, _box.GetCenter().Z));
        foreach (var other in _others) other.Transparency = middle;
    }

    /// <summary>How far the dots have gone at a spot, as the shader has it.</summary>
    private float GoneAt(Vector2 spot)
    {
        float share = Mathf.Clamp((_sweep.Z - Mathf.Min(spot.DistanceTo(_from), Far) / Speed) / Mathf.Abs(_sweep.W), 0f, 1f);
        if (_sweep.W < 0f) share = 1f - share;
        return Mathf.Max(Mathf.Min(share, 1f - _least), 1f - _most);
    }

    /// <summary>Give a mesh the values of house_dissolve.gdshaderinc.</summary>
    public void Set(GeometryInstance3D mesh)
    {
        mesh.SetInstanceShaderParameter(Sweep, _sweep);
        mesh.SetInstanceShaderParameter(ViewShare, new Vector3(_most, _least, Shell ? 1f : 0f));
    }

    /// <summary>What is off goes on casting its shadow, so the light in the street does not change.</summary>
    private void Hide(bool hidden)
    {
        _hidden = hidden;
        foreach (var mesh in _meshes.Select(skin => (GeometryInstance3D)skin.Mesh).Concat(_others).Concat(_shared.SelectMany(piece => piece.Meshes)))
            if (_castsNone.Contains(mesh)) mesh.Visible = !hidden;
            else mesh.CastShadow = hidden ? Only : On;
        foreach (var piece in _shared) piece.Off = hidden;
    }

    private void Dress(bool dressed)
    {
        _dressed = dressed;
        foreach (var piece in _shared) piece.Dissolves = dressed;
        foreach (var skin in _meshes)
        {
            var mesh = skin.Mesh;
            int count = mesh.Mesh.GetSurfaceCount();
            if (dressed)
            {
                skin.Own = Enumerable.Range(0, count).Select(mesh.GetSurfaceOverrideMaterial).ToArray();
                var copies = Enumerable.Range(0, count).Select(i => _skins.Of(mesh.GetActiveMaterial(i), mesh)).ToArray();
                skin.Over = mesh.MaterialOverride;
                mesh.MaterialOverride = null;
                for (int i = 0; i < count; i++) mesh.SetSurfaceOverrideMaterial(i, copies[i]);
            }
            else
            {
                mesh.MaterialOverride = skin.Over;
                for (int i = 0; i < count && i < skin.Own.Length; i++) mesh.SetSurfaceOverrideMaterial(i, skin.Own[i]);
            }
        }
        if (!dressed) foreach (var other in _others) other.Transparency = 0f;
    }
}
