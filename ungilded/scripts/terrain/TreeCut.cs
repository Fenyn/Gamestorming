using System.Collections.Generic;
using Godot;
using PF2e.MapGen;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Terrain;

/// <summary>
/// The clean cut of tall scenery that covers ground people stand on (tree_cut.gdshaderinc). It gives each tree a copy of its
/// material that knows the tiles of this stage, so a fight board and the field behind it keep their own cuts, and saved
/// materials are not touched. The cut follows the camera in the shader. A great bough and its trunk stay whole, but for a round
/// hole over each figure they hide (<see cref="AddBough"/>).
/// </summary>
public sealed class TreeCut
{
    private const string Switch = "tree_cuts";

    /// <summary>Metres of a trunk that stay over the ground.</summary>
    public const float Stump = 0.3f;

    /// <summary>Seconds a hole takes to open or close, as in <see cref="TerrainCutaway"/>.</summary>
    private const float HoleSeconds = 0.28f;

    /// <summary>Metres over a figure's feet a hole is centred on, and how near its sight line wood counts as over it.</summary>
    private const float ChestHeight = 0.8f, HidesWithin = 0.65f;

    /// <summary>Metres past the farthest of the party that may still be cut.</summary>
    private const float RearSlack = 0.3f;

    /// <summary>The length of the list in tree_cut.gdshaderinc.</summary>
    private const int MostHoles = 8;

    private readonly Dictionary<(Material Own, float Stump, float Wood), ShaderMaterial> _copies = new();
    private readonly List<(Vector3 From, Vector3 To)> _wood = new();
    private readonly List<Vector3> _figures = new();
    private readonly List<float> _open = new();
    private readonly Vector4[] _holes = new Vector4[MostHoles];
    private int _holeCount;
    private float _rear = RearSlack;
    private readonly HashSet<Material> _worn = new();
    private ImageTexture? _tiles;
    private Vector2 _origin;
    private Vector4 _rect;
    private Vector2 _span;
    private Vector3 _round;

    /// <summary>True from <see cref="Fit"/> to <see cref="Off"/>.</summary>
    public bool On { get; private set; }

    /// <summary>Protect every square of the board someone can stand on.</summary>
    /// <param name="board">The layout the skirt was grown from.</param>
    /// <param name="heights">The skirt's heights.</param>
    /// <param name="origin">World x and z of the skirt's tile (0, 0).</param>
    /// <param name="lift">World height of the stage.</param>
    public void Fit(SkirtResult skirt, MapLayout board, TerrainHeightMap heights, Vector2 origin, float lift)
    {
        int width = skirt.Layout.Width, height = skirt.Layout.Height, margin = skirt.Margin;
        float low = float.MaxValue, high = float.MinValue;
        using var image = Image.CreateEmpty(width, height, false, Image.Format.Rgbaf);
        for (int y = 0; y < height; y++)
            for (int x = 0; x < width; x++)
            {
                var tile = new PF2eVec(x, y);
                var corners = heights.Corners(tile);
                var (least, most) = (corners.MinHeight * heights.HeightScale + lift, corners.MaxHeight * heights.HeightScale + lift);
                // The skirt lays its trees on level ground; the board still counts their tiles as walls.
                var (bx, by) = (x - margin, y - margin);
                bool stands = board.IsInBounds(bx, by) && board.GetTile(bx, by) is not (TileRole.Wall or TileRole.Empty) && !board.Holds(bx, by, SquareFeature.Tree);
                if (stands) (low, high) = (Mathf.Min(low, least), Mathf.Max(high, most));
                image.SetPixel(x, y, new Color(least, most, heights.CenterY(tile) + lift, stands ? 1f : 0f));
            }
        _tiles = ImageTexture.CreateFromImage(image);
        (_origin, _rect, _span, _round) = (origin, new Vector4(margin, margin, width - margin, height - margin), new Vector2(low, high), Vector3.Zero);
        On = low <= high;
        _wood.Clear();
        _open.Clear();
        _holeCount = 0;
        foreach (var copy in _copies.Values) Write(copy);
    }

    /// <summary>Protect only the ground within <paramref name="radius"/> metres of <paramref name="centre"/>, for a walked field.</summary>
    public void Round(Vector3 centre, float radius)
    {
        var round = new Vector3(centre.X, centre.Z, radius);
        if (!On || round.IsEqualApprox(_round)) return;
        _round = round;
        foreach (var copy in _copies.Values) copy.SetShaderParameter("tree_cut_round", round);
    }

    /// <summary>Keep the wood of a placed tree whole from its foot up to where its bough leaves it, and along the bough.</summary>
    public void AddBough(Vector3 foot, Vector3 tip)
    {
        var fork = foot with { Y = tip.Y };
        _wood.Add((foot, fork));
        _wood.Add((fork, tip));
    }

    /// <summary>The feet of everyone who must stay in sight; on a walked field, the party.</summary>
    public void SetFigures(IEnumerable<Vector3> feet)
    {
        _figures.Clear();
        _figures.AddRange(feet);
    }

    /// <summary>Follow the camera and the figures for one frame.</summary>
    public void Step(Vector3 eye, float delta)
    {
        if (!On) return;
        if (_round.Z > 0f) StepRear(eye);
        if (_wood.Count > 0) StepHoles(eye, delta);
    }

    private void StepRear(Vector3 eye)
    {
        var centre = new Vector2(_round.X, _round.Y);
        var ahead = (centre - new Vector2(eye.X, eye.Z)).Normalized();
        float rear = 0f;
        foreach (var feet in _figures) rear = Mathf.Max(rear, (new Vector2(feet.X, feet.Z) - centre).Dot(ahead));
        rear = Mathf.Min(rear, _round.Z) + RearSlack;
        if (Mathf.IsEqualApprox(rear, _rear)) return;
        _rear = rear;
        foreach (var copy in _copies.Values) copy.SetShaderParameter("tree_cut_rear", rear);
    }

    private void StepHoles(Vector3 eye, float delta)
    {
        while (_open.Count < _figures.Count) _open.Add(0f);
        int count = 0;
        for (int i = 0; i < _figures.Count; i++)
        {
            var chest = _figures[i] + Vector3.Up * ChestHeight;
            _open[i] = Mathf.MoveToward(_open[i], Hides(eye, chest) ? 1f : 0f, delta / HoleSeconds);
            if (_open[i] > 0f && count < MostHoles) _holes[count++] = new Vector4(chest.X, chest.Y, chest.Z, Mathf.SmoothStep(0f, 1f, _open[i]));
        }
        if (count == 0 && _holeCount == 0) return;
        _holeCount = count;
        foreach (var (key, copy) in _copies)
        {
            if (key.Wood <= 0f) continue;
            copy.SetShaderParameter("tree_cut_holes", _holes);
            copy.SetShaderParameter("tree_cut_hole_count", count);
        }
    }

    private bool Hides(Vector3 eye, Vector3 chest)
    {
        foreach (var (from, to) in _wood)
        {
            var near = Geometry3D.GetClosestPointsBetweenSegments(eye, chest, from, to);
            if (near[0].DistanceTo(near[1]) < HidesWithin) return true;
        }
        return false;
    }

    public void Off()
    {
        On = false;
        foreach (var copy in _copies.Values) copy.SetShaderParameter(Switch, false);
    }

    /// <param name="wood">Metres over the ground up to which the bark stays (<see cref="AddBough"/>).</param>
    /// <summary>The copy of <paramref name="own"/> that takes the cut, or null while the cut is off or the material has none.</summary>
    public Material? Skin(Material? own, float stump = Stump, float wood = 0f)
    {
        if (!On || own is not ShaderMaterial { Shader: { } shader } plain) return null;
        if (_worn.Contains(own)) return own;
        if (_copies.TryGetValue((own, stump, wood), out var known)) return known;
        if (!shader.Code.Contains("tree_cut.gdshaderinc")) return null;
        var copy = (ShaderMaterial)plain.Duplicate();
        copy.SetShaderParameter("tree_cut_stump", stump);
        copy.SetShaderParameter("tree_cut_wood", wood);
        Write(copy);
        _worn.Add(copy);
        return _copies[(own, stump, wood)] = copy;
    }

    private void Write(ShaderMaterial copy)
    {
        copy.SetShaderParameter(Switch, On);
        copy.SetShaderParameter("tree_cut_tiles", _tiles!);
        copy.SetShaderParameter("tree_cut_origin", _origin);
        copy.SetShaderParameter("tree_cut_rect", _rect);
        copy.SetShaderParameter("tree_cut_span", _span);
        copy.SetShaderParameter("tree_cut_round", _round);
        copy.SetShaderParameter("tree_cut_rear", _rear);
        copy.SetShaderParameter("tree_cut_hole_count", _holeCount);
    }
}
