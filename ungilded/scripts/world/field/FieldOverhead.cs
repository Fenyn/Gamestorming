using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Combat;

namespace Ungilded.World;

/// <summary>The bridges, washing lines and hoists over a street (<see cref="OverheadPiece"/>). One fades while it hides someone of
/// the party from the camera. A piece is any node of a landmark scene in the group <see cref="OverheadGroup"/>, which fades whole, or
/// <see cref="OverheadPartGroup"/>, which opens only round whoever it hides.</summary>
public partial class FieldOverhead : Node
{
    private FieldInputs _inputs = null!;
    private PartyHold _hold = null!;
    private BuiltFloor _floor = null!;
    private FieldParty _party = null!;
    private FieldPeople _people = null!;

    internal void Wire(FieldInputs inputs, PartyHold hold, BuiltFloor floor, FieldParty party, FieldPeople people)
    {
        _inputs = inputs;
        _hold = hold;
        _floor = floor;
        _party = party;
        _people = people;
    }

    private OrbitCameraRig Camera => _inputs.Camera;

    public static readonly StringName OverheadGroup = "overhead";
    public static readonly StringName OverheadPartGroup = "overhead_part";

    /// <summary>The share of a piece's dots that stays while it is faded.</summary>
    [Export(PropertyHint.Range, "0,1,0.01")] public float OverheadTrace { get; set; } = 0.2f;

    /// <summary>Seconds a piece takes to fade, and again to come back.</summary>
    [Export] public float OverheadFadeSeconds { get; set; } = 0.25f;

    /// <summary>Seconds a piece stays faded after it last hid someone.</summary>
    [Export] public float OverheadHoldSeconds { get; set; } = 0.4f;

    /// <summary>Metres above the feet at which a body is looked for, and half its width.</summary>
    [Export] public float[] OverheadBody { get; set; } = { 0.1f, 0.7f, 1.3f };

    [Export] public float OverheadBodyHalfWidth { get; set; } = 0.25f;

    /// <summary>The height, and half the width, of the picture of a figure in metres. A faded piece draws no dots over it.</summary>
    [Export] public float OverheadClearHeight { get; set; } = 1.9f;

    [Export] public float OverheadClearHalfWidth { get; set; } = 0.65f;

    [Export] public Shader? OverheadShader { get; set; }

    [Export] public Shader? OverheadGlowShader { get; set; }

    private readonly List<OverheadPiece> _overhead = new();
    private readonly List<ShaderMaterial> _overheadSkins = new();

    public IReadOnlyList<OverheadPiece> Pieces => _overhead;

    internal void ForgetPieces() => _overhead.Clear();

    internal void WireOverhead()
    {
        FindOverhead();
        WireHouses();
    }

    private void FindOverhead()
    {
        _overhead.Clear();
        _overheadSkins.Clear();
        var marked = _floor.OnMaps<Node3D>(OverheadGroup).Select(found => found.Node).ToList();
        var opening = _floor.OnMaps<Node3D>(OverheadPartGroup).Select(found => found.Node).ToList();
        if (marked.Count + opening.Count == 0) return;
        if (OverheadShader == null || OverheadGlowShader == null)
        {
            GD.PushWarning($"[FieldOverhead] the map {string.Join(", ", _floor.Screens.Keys)} has overhead pieces but no OverheadShader and OverheadGlowShader, so they do not fade.");
            return;
        }
        var copies = new Dictionary<Material, Material>();
        foreach (var root in marked.Except(opening)) _overhead.Add(new OverheadPiece(root, OverheadShader, OverheadGlowShader, copies));
        _overheadSkins.AddRange(copies.Values.OfType<ShaderMaterial>());
        foreach (var root in opening) _overhead.Add(new OverheadPiece(root, OverheadShader, OverheadGlowShader, new Dictionary<Material, Material>(), opensInPart: true));
    }

    internal void FadeOverhead(double delta)
    {
        if (_overhead.Count == 0 || GetViewport().GetCamera3D() is not { } camera) return;
        var figures = _party.Figures().Concat(StandingHeroes()).Take(OverheadPiece.MostFigures).ToList();
        var bodies = figures.Select(feet => OverheadBody.Select(up => feet + Vector3.Up * up).ToList()).ToList();
        var eye = camera.GlobalPosition;
        Vector4[]? screens = null;
        foreach (var piece in _overhead)
        {
            var hides = bodies.Select(points => piece.Hides(eye, points, OverheadBodyHalfWidth)).ToList();
            if (piece.OpensInPart) piece.Open(hides, screens ??= OnScreen(camera, figures), OverheadFadeSeconds, OverheadHoldSeconds, delta);
            else piece.Step(hides.Contains(true), OverheadTrace, OverheadFadeSeconds, OverheadHoldSeconds, delta);
        }
        if (_overhead.Any(piece => !piece.OpensInPart && piece.ShownShare < 1f)) ClearOverBodies(camera);
    }

    /// <summary>Where each figure is on the screen: its middle, then half its size, both 0 to 1. One behind the camera has no size.</summary>
    private Vector4[] OnScreen(Camera3D camera, IEnumerable<Vector3> figures)
    {
        var window = camera.GetViewport().GetVisibleRect().Size;
        var screens = new Vector4[OverheadPiece.MostFigures];
        int count = 0;
        foreach (var feet in figures.Take(screens.Length))
        {
            int at = count++;
            var head = feet + camera.GlobalBasis.Y * OverheadClearHeight;
            if (camera.IsPositionBehind(feet) || camera.IsPositionBehind(head)) continue;
            var (low, high) = (camera.UnprojectPosition(feet), camera.UnprojectPosition(head));
            var middle = (low + high) * 0.5f;
            float half = Mathf.Abs(low.Y - high.Y) * 0.5f, side = half * 2f * OverheadClearHalfWidth / OverheadClearHeight;
            screens[at] = new Vector4(middle.X / window.X, middle.Y / window.Y, side / window.X, half / window.Y);
        }
        return screens;
    }

    /// <summary>Tell the pieces that fade whole where the party and the townsfolk in sight are.</summary>
    private void ClearOverBodies(Camera3D camera)
    {
        var figures = _party.Figures().Concat(_people.ByReach.Values.Where(person => person.Visible && camera.IsPositionInFrustum(person.GlobalPosition + Vector3.Up))
            .Select(person => person.GlobalPosition)).Take(OverheadPiece.MostFigures).ToList();
        var bodies = OnScreen(camera, figures);
        int count = figures.Count;
        foreach (var skin in _overheadSkins)
        {
            skin.SetShaderParameter("bodies", bodies);
            skin.SetShaderParameter("body_count", count);
        }
    }

    /// <summary>A hero who stands on the map and has not joined yet.</summary>
    private IEnumerable<Vector3> StandingHeroes() =>
        _people.ByReach.Values.Where(person => !person.HeroId.IsEmpty && person.Visible).Select(person => person.GlobalPosition);
}
