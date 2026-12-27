using System.Collections.Generic;
using System.Linq;
using Ungilded.Props;
using Godot;

namespace Ungilded.Terrain;

/// <summary>
/// The HD-2D occluder pass: every frame the camera moves, each tracked tree is tested against the
/// battlefield's bounding box, and a tree standing between the camera and the box fades to a ghost
/// (<see cref="TreeProp.SetOccluding"/>) so the fight stays readable from any pitch. The test is a
/// ray from the camera through the tree's canopy: if that ray goes on to pass through a meaningful
/// depth of battlefield volume, the tree is in the way; a tree past the far edge, or off to the
/// side, never fades.
///
/// Owned per build by <see cref="TerrainStage"/>, which hands it the board box and every spawned
/// tree. Does nothing until configured. While <see cref="Cut"/> is on, the shader cuts each model cleanly off the ground it
/// covers, and this pass only takes away trees the camera stands in and ghosts flat sprites.
/// </summary>
[Tool]
public partial class TreeFader : Node
{
    /// <summary>World depth of battlefield the ray must still cross behind the tree before the tree
    /// counts as occluding. Keeps far-edge trees solid: nothing readable stands behind them.</summary>
    private const float ClearDepth = 3f;

    /// <summary>Fractions of a tree's height the test rays are aimed through. Three points because
    /// the camera regime decides which part of the tree covers the fight: from a high orbit it is
    /// the mid canopy (a trunk ray dives under the board), and from the pitch floor it is the
    /// UPPER canopy of a tall tree in front of a low eye — a mid ray from there plunges below the
    /// board floor before it can enter the box. Any ray hitting fades the tree.</summary>
    private static readonly float[] TestPoints = { 0.15f, 0.5f, 0.85f };

    /// <summary>A tree whose foot is this near the camera, in metres over the ground, is not drawn: it would fill the
    /// screen, and the rays through its height miss the board from there.</summary>
    private const float NearCamera = 9f;

    /// <summary>A tree hidden for that comes back only from this far, so one at the edge does not flicker.</summary>
    private const float ClearOfCamera = 10.5f;

    /// <summary>Seconds a whole tree takes to fade out or in.</summary>
    private const float FadeSeconds = 0.25f;

    /// <summary>Metres the camera moves in one frame that count as a cut. Trees change at once on a cut.</summary>
    private const float CutMetres = 3f;

    /// <summary>Half a tree's width, as a share of its height, and how high on a unit the camera looks, for
    /// <see cref="ClearSight"/>.</summary>
    private const float CrownShare = 0.45f;
    private const float UnitHeight = 0.6f;

    private readonly List<TreeProp> _trees = new();

    /// <summary>The clean cut the trees tracked from now on wear while it is on.</summary>
    public TreeCut Cut { get; } = new();

    /// <summary>Metres over the ground of a hanging part, such as the limb with the swing, that stay: the ropes and the seat.</summary>
    private const float HangingStump = 2.9f;

    /// <summary>Metres over the height of a bough at which its trunk ends, and the bough and its twigs.</summary>
    private const float TrunkOver = 0.4f, TwigsOver = 0.6f;

    /// <summary>Where a tracked tree stands, whether it is ghosted, whether it is out of the camera's way whole, and the share
    /// of it drawn.</summary>
    private record struct State(Vector3 Foot, bool Faded, bool Away, float Shown);

    /// <summary>Kept so a pass over a large field asks the engine for none of it.</summary>
    private readonly List<State> _states = new();
    private readonly List<int> _fading = new();
    private IReadOnlyList<Vector3>? _units;
    private Camera3D? _camera;
    private Aabb _board;
    private bool _configured;
    private Transform3D _lastCamera;
    private bool _dirty = true;

    /// <summary>Set the battlefield box (world space) and forget any previously tracked trees.</summary>
    public void Configure(Aabb board)
    {
        _board = board;
        _trees.Clear();
        _states.Clear();
        _fading.Clear();
        _units = null;
        _camera = null;
        _configured = true;
        _dirty = true;
    }

    /// <summary>Move the protected box and keep the tracked trees, for a crawl whose current room
    /// changes while its forest stays built.</summary>
    /// <param name="ghostAlpha">Alpha of the ghosted canopy; null keeps each tree's own.</param>
    public void Retarget(Aabb board, float? ghostAlpha = null)
    {
        _board = board;
        _dirty = true;
        foreach (var tree in _trees)
        {
            if (ghostAlpha != null) tree.GhostAlpha = ghostAlpha;
            tree.SetBattlefield(board);
        }
    }

    public IReadOnlyList<TreeProp> Trees => _trees;

    /// <summary>Add one tree to the pass.</summary>
    public void Track(TreeProp tree)
    {
        _trees.Add(tree);
        tree.CutWith(Cut.Skin(tree.ModelMaterial));
        _states.Add(new State(Vector3.Inf, false, false, 1f));
        _dirty = true;
    }

    /// <summary>Add a tree that stands in a scene by hand, with the limb modelled apart from it on the same spot.</summary>
    public void TrackPlaced(TreeProp tree)
    {
        Track(tree);
        bool bough = tree.Bough != Vector3.Zero && Cut.On;
        if (bough)
        {
            tree.CutWith(Cut.Skin(tree.ModelMaterial, TreeCut.Stump, tree.Bough.Y + TrunkOver));
            Cut.AddBough(tree.GlobalPosition, tree.GlobalPosition + tree.Bough);
        }
        foreach (var part in tree.GetParent()?.GetChildren().OfType<MeshInstance3D>() ?? Enumerable.Empty<MeshInstance3D>())
            if (new Vector2(part.Position.X - tree.Position.X, part.Position.Z - tree.Position.Z).IsZeroApprox() && part.Mesh != null)
                part.MaterialOverride = Cut.Skin(part.Mesh.SurfaceGetMaterial(0), HangingStump, bough ? tree.Bough.Y + TwigsOver : 0f);
    }

    /// <summary>Hide every tree that covers one of <paramref name="units"/> (their feet, world space), until called with null.</summary>
    public void ClearSight(IReadOnlyList<Vector3>? units)
    {
        _units = units;
        _dirty = true;
        if (units != null) _camera = null;
    }

    public override void _Process(double delta)
    {
        if (!_configured || _trees.Count == 0) return;
        var camera = GetViewport()?.GetCamera3D();
        if (camera == null) return;
        Cut.Step(camera.GlobalPosition, (float)delta);
        if (_dirty || camera != _camera || camera.GlobalTransform != _lastCamera) Look(camera);
        for (int i = _fading.Count - 1; i >= 0; i--)
        {
            var state = _states[_fading[i]];
            float shown = Mathf.MoveToward(state.Shown, state.Away ? 0f : 1f, (float)delta / FadeSeconds);
            Show(_fading[i], state, shown);
            if (shown is 0f or 1f) _fading.RemoveAt(i);
        }
    }

    private void Look(Camera3D camera)
    {
        Vector3 eye = camera.GlobalPosition;
        bool cut = camera != _camera || eye.DistanceTo(_lastCamera.Origin) > CutMetres;
        // A tree that hides the box lies nearer the camera than the far side of the box.
        float reach = eye.DistanceTo(_board.GetCenter()) + _board.Size.Length();
        for (int i = 0; i < _trees.Count; i++)
        {
            var state = _states[i];
            // A tree is tracked before its wood enters the scene, so its place is read on the first pass.
            if (!state.Foot.IsFinite()) _states[i] = state = state with { Foot = _trees[i].GlobalPosition };
            bool cuts = _trees[i].Cuts;
            bool hides = !cuts && state.Foot.DistanceSquaredTo(eye) < reach * reach && Occludes(eye, state.Foot, _trees[i].Height);
            if (hides != state.Faded)
            {
                _trees[i].SetOccluding(hides);
                _states[i] = state = state with { Faded = hides };
            }
            float near = state.Away ? ClearOfCamera : NearCamera;
            bool away = new Vector2(state.Foot.X - eye.X, state.Foot.Z - eye.Z).LengthSquared() < near * near
                || !cuts && CoversUnit(eye, state.Foot, _trees[i].Height);
            if (away != state.Away)
            {
                _states[i] = state = state with { Away = away };
                if (!cut && !_fading.Contains(i)) _fading.Add(i);
            }
            if (!cut || state.Shown == (away ? 0f : 1f)) continue;
            Show(i, state, away ? 0f : 1f);
            _fading.Remove(i);
        }

        _camera = camera;
        _lastCamera = camera.GlobalTransform;
        _dirty = false;
    }

    private void Show(int i, State state, float shown)
    {
        _trees[i].SetShown(shown);
        _states[i] = state with { Shown = shown };
    }

    private bool CoversUnit(Vector3 eye, Vector3 foot, float height)
    {
        if (_units == null) return false;
        foreach (var feet in _units)
        {
            var sight = feet + Vector3.Up * UnitHeight - eye;
            var flat = new Vector2(sight.X, sight.Z);
            var tree = new Vector2(foot.X - eye.X, foot.Z - eye.Z);
            float along = tree.Dot(flat) / flat.LengthSquared();
            if (along is <= 0f or >= 1f || (tree - flat * along).Length() > height * CrownShare) continue;
            float over = eye.Y + sight.Y * along - foot.Y;
            if (over > 0f && over < height) return true;
        }
        return false;
    }

    /// <summary>True when a ray from <paramref name="eye"/> through one of the tree's test points
    /// crosses at least <see cref="ClearDepth"/> of battlefield volume BEYOND the tree.</summary>
    private bool Occludes(Vector3 eye, Vector3 foot, float height)
    {
        foreach (float point in TestPoints)
            if (OccludesThrough(eye, foot + Vector3.Up * (height * point)))
                return true;
        return false;
    }

    private bool OccludesThrough(Vector3 eye, Vector3 target)
    {
        Vector3 delta = target - eye;
        float distance = delta.Length();
        if (distance < 0.001f) return false;
        Vector3 dir = delta / distance;

        // Slab ray/AABB intersection: [enter, exit] along the ray, in world units from the eye.
        float enter = float.MinValue, exit = float.MaxValue;
        for (int axis = 0; axis < 3; axis++)
        {
            float origin = eye[axis], d = dir[axis];
            float lo = _board.Position[axis], hi = lo + _board.Size[axis];
            if (Mathf.Abs(d) < 1e-6f)
            {
                if (origin < lo || origin > hi) return false;
                continue;
            }
            float t0 = (lo - origin) / d, t1 = (hi - origin) / d;
            if (t0 > t1) (t0, t1) = (t1, t0);
            enter = Mathf.Max(enter, t0);
            exit = Mathf.Min(exit, t1);
            if (enter > exit) return false;
        }

        // The box must lie ahead of the eye, and the tree must sit at least ClearDepth of
        // battlefield short of where the ray leaves it.
        return exit > 0f && exit - distance > ClearDepth;
    }
}
