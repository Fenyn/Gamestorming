using Godot;
using Ungilded.Story;

namespace Ungilded.World;

/// <summary>
/// A place where the party turns back. The leader steps into the box, a short talk plays, and the party walks a few steps back.
/// It works every time. Put scenes/world/ward_turn_back.tscn in the map's landmark scene, with <see cref="WardPerson.ReachSize"/>
/// as wide as the way. It has no key cue and marks no step.
/// </summary>
public partial class TurnBack : WardPerson
{
    /// <summary>The lines while the second hero is with the party, and while the leader is alone.</summary>
    [Export] public DialogueSequence? TogetherLines { get; set; }
    [Export] public DialogueSequence? AloneLines { get; set; }

    /// <summary>The way they walk back: x is east, y is south. Zero: against the way the leader faces.</summary>
    [Export] public Vector2 BackWay { get; set; } = Vector2.Zero;

    /// <summary>Metres they walk back. They walk farther where that would leave the leader in the box.</summary>
    [Export] public float BackMetres { get; set; } = 2.2f;

    /// <summary>Where the camera goes during the lines. It looks along the marker's -Z, as a Camera3D does. Empty: it stays.</summary>
    [Export] public Marker3D? View { get; set; }
    [Export(PropertyHint.Range, "10,90,0.5")] public float ViewFov { get; set; } = 37f;

    /// <summary>Seconds of the camera's way there, and of its way back.</summary>
    [Export] public float ViewSeconds { get; set; } = 1.2f;

    /// <summary>Things that go while the camera is at <see cref="View"/>, and houses that stand whole then.</summary>
    [Export] public Node3D[] Hides { get; set; } = System.Array.Empty<Node3D>();
    [Export] public CutHouse[] ShowsWhole { get; set; } = System.Array.Empty<CutHouse>();

    /// <summary>The share of the camera's way by which the first have gone, and from which the houses fill in. The camera has to be
    /// past those houses by then.</summary>
    [Export(PropertyHint.Range, "0.05,1,0.01")] public float HiddenBy { get; set; } = 0.35f;
    [Export(PropertyHint.Range, "0,0.95,0.01")] public float WholeFrom { get; set; } = 0.85f;

    /// <summary>Metres past the edge of the box at which the leader stops at the least.</summary>
    private const float PastEdge = 0.6f;

    private TalkEntry? _together, _alone;

    public TalkEntry? Entry(bool together) => together ? _together ??= Of(TogetherLines) : _alone ??= Of(AloneLines);

    private static TalkEntry? Of(DialogueSequence? lines) => lines == null ? null : new TalkEntry { Sequence = lines, StartsByItself = true };

    /// <summary>Metres a leader at <paramref name="at"/> has to walk along <paramref name="way"/>.</summary>
    public float MetresBack(Vector3 at, Vector2 way)
    {
        float leaves = Mathf.Min(ToEdge(at.X - GlobalPosition.X, ReachSize.X, way.X), ToEdge(at.Z - GlobalPosition.Z, ReachSize.Z, way.Y));
        return Mathf.Max(BackMetres, leaves + PastEdge);
    }

    private static float ToEdge(float from, float size, float way) => Mathf.Abs(way) < 0.01f ? float.MaxValue : (Mathf.Sign(way) * size / 2f - from) / way;
}
