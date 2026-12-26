using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>One thing that hangs over a street. It fades as a whole, or with <see cref="OpensInPart"/> only round each figure it
/// hides. While it is faded, a surface with a StandardMaterial3D wears a
/// copy that can thin out; one whose shader has "shown" (scenery.gdshader) thins out by itself. Saved materials are not touched.</summary>
public sealed class OverheadPiece
{
    private const string Shown = "shown";

    /// <summary>The length of the lists in overhead_fade.gdshaderinc.</summary>
    public const int MostFigures = 16;

    private readonly record struct Part(MeshInstance3D Mesh, Material? Over, Material?[] Own, Material?[] Fading);

    private readonly List<Part> _parts = new();
    private float _shown = 1f, _kept = 1f;
    private bool _dressed, _dissolves;
    private double _clear = double.PositiveInfinity;
    private readonly float[] _open = new float[MostFigures];
    private readonly double[] _seen = new double[MostFigures];
    private readonly List<ShaderMaterial> _skins = new();

    public Node3D Root { get; }

    public bool OpensInPart { get; }

    /// <summary>The share of its dots that is drawn now, or for one that opens in part the share left at its widest opening.</summary>
    public float ShownShare => Mathf.Min(_shown, _kept);

    public IEnumerable<MeshInstance3D> Meshes => _parts.Select(part => part.Mesh);

    /// <param name="copies">The fading copies made so far, by the material they stand in for.</param>
    /// <param name="opensInPart">Open round the figures only. Such a piece needs copies of its own.</param>
    public OverheadPiece(Node3D root, Shader lit, Shader unshaded, Dictionary<Material, Material> copies, bool opensInPart = false)
    {
        (Root, OpensInPart) = (root, opensInPart);
        var meshes = root.FindChildren("*", nameof(MeshInstance3D), owned: false).Cast<MeshInstance3D>();
        if (root is MeshInstance3D self) meshes = meshes.Prepend(self);
        foreach (var mesh in meshes.Where(m => m.Mesh != null))
        {
            int count = mesh.Mesh.GetSurfaceCount();
            var own = Enumerable.Range(0, count).Select(mesh.GetSurfaceOverrideMaterial).ToArray();
            var fading = Enumerable.Range(0, count).Select(i => Fading(mesh.GetActiveMaterial(i), lit, unshaded, copies)).ToArray();
            _parts.Add(new Part(mesh, mesh.MaterialOverride, own, fading));
        }
        if (!opensInPart) return;
        _skins.AddRange(copies.Values.OfType<ShaderMaterial>());
        foreach (var skin in _skins) skin.SetShaderParameter("in_part", true);
    }

    /// <summary>True when the piece is drawn and crosses a line from <paramref name="eye"/> to one of <paramref name="points"/>.</summary>
    /// <param name="wider">Metres the piece counts as wider, for the width of a body.</param>
    public bool Hides(Vector3 eye, IReadOnlyList<Vector3> points, float wider)
    {
        if (Off || !Root.IsVisibleInTree()) return false;
        foreach (var part in _parts)
        {
            var box = part.Mesh.Mesh.GetAabb().Grow(wider);
            var inside = part.Mesh.GlobalTransform.AffineInverse();
            var from = inside * eye;
            foreach (var point in points)
                if (box.IntersectsSegment(from, inside * point)) return true;
        }
        return false;
    }

    /// <summary>Fade towards <paramref name="trace"/> while the piece hides someone, and back once it has hidden nobody for
    /// <paramref name="hold"/> seconds.</summary>
    public void Step(bool hides, float trace, float seconds, float hold, double delta)
    {
        _clear = hides ? 0 : _clear + delta;
        if (!hides && _clear < hold) return;
        float goal = hides ? trace : 1f;
        Show(Mathf.MoveToward(_shown, goal, (float)delta * (1f - trace) / Mathf.Max(seconds, 0.001f)));
    }

    /// <summary>Open round each figure it hides, and close again once it has not hidden them for <paramref name="hold"/> seconds.</summary>
    /// <param name="hides">For each figure, whether the piece hides it now.</param>
    /// <param name="screens">For each figure, its picture on the screen: the middle, then half the size, both 0 to 1.</param>
    public void Open(IReadOnlyList<bool> hides, Vector4[] screens, float seconds, float hold, double delta)
    {
        for (int i = 0; i < MostFigures; i++)
        {
            bool hidden = i < hides.Count && hides[i];
            _seen[i] = hidden ? 0 : _seen[i] + delta;
            if (hidden || _seen[i] >= hold || i >= hides.Count) _open[i] = Mathf.MoveToward(_open[i], hidden ? 1f : 0f, (float)delta / Mathf.Max(seconds, 0.001f));
        }
        Show(1f - _open.Max());
        if (_shown >= 1f) return;
        foreach (var skin in _skins)
        {
            skin.SetShaderParameter("bodies", screens);
            skin.SetShaderParameter("openings", _open);
            skin.SetShaderParameter("body_count", Mathf.Min(hides.Count, MostFigures));
        }
    }

    public void Show(float share)
    {
        if (share == _shown) return;
        _shown = share;
        Draw();
    }

    /// <summary>True while its <see cref="HousePart"/> runs its own dots over it, so that it wears its copies.</summary>
    public bool Dissolves
    {
        set
        {
            if (value == _dissolves) return;
            _dissolves = value;
            Draw();
        }
    }

    /// <summary>True while its <see cref="HousePart"/> has taken it off. It hides nobody then.</summary>
    public bool Off { get; set; }

    /// <summary>Draw no more than <paramref name="share"/> of it, whoever it hides. 1 ends that.</summary>
    public void Keep(float share)
    {
        if (share == _kept) return;
        _kept = share;
        Draw();
    }

    private void Draw()
    {
        bool fades = ShownShare < 1f || _dissolves;
        if (fades && !_dressed) Dress(true);
        foreach (var part in _parts) part.Mesh.SetInstanceShaderParameter(Shown, OpensInPart ? _kept : ShownShare);
        if (!fades && _dressed) Dress(false);
        _dressed = fades;
    }

    private void Dress(bool fades)
    {
        foreach (var (mesh, over, own, fading) in _parts)
        {
            mesh.MaterialOverride = fades ? null : over;
            for (int i = 0; i < own.Length; i++) mesh.SetSurfaceOverrideMaterial(i, fades ? fading[i] : own[i]);
        }
    }

    private static Material? Fading(Material? own, Shader lit, Shader unshaded, Dictionary<Material, Material> copies)
    {
        if (own is not StandardMaterial3D plain)
        {
            if (own is not ShaderMaterial { Shader: { } shader } || !shader.Code.Contains($"instance uniform float {Shown}"))
                GD.PushWarning($"[Overhead] {own?.ResourcePath} cannot fade. Use a StandardMaterial3D or scenery.gdshader.");
            return own;
        }
        if (copies.TryGetValue(own, out var known)) return known;
        bool glows = plain.ShadingMode == BaseMaterial3D.ShadingModeEnum.Unshaded;
        var copy = new ShaderMaterial { Shader = glows ? unshaded : lit };
        copy.SetShaderParameter("albedo", plain.AlbedoColor);
        if (plain.AlbedoTexture != null) copy.SetShaderParameter("albedo_texture", plain.AlbedoTexture);
        copy.SetShaderParameter("scissor", plain.Transparency == BaseMaterial3D.TransparencyEnum.AlphaScissor ? plain.AlphaScissorThreshold : 0f);
        copy.SetShaderParameter("vertex_colour", plain.VertexColorUseAsAlbedo);
        if (!glows)
        {
            copy.SetShaderParameter("roughness", plain.Roughness);
            copy.SetShaderParameter("specular", plain.MetallicSpecular);
            copy.SetShaderParameter("metallic", plain.Metallic);
        }
        return copies[own] = copy;
    }
}
