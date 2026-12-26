using System;
using Godot;
using Ungilded.Look;

namespace Ungilded.Story.Cutscene;

/// <summary>
/// A story stage whose room is authored in its scene, with no board under it: the walls and furniture,
/// the lights and a <see cref="LookScene"/> are children. Tile (2, 3) is the square metre from (2, 3) to
/// (3, 4), as on a board. The children of the Pieces node are the parts a <see cref="PieceCue"/> moves,
/// shows or lights.
/// </summary>
public partial class RoomSet : CutsceneSet
{
    /// <summary>Raised floors: the tiles they cover and their height in metres. The highest one counts.</summary>
    [Export] public Godot.Collections.Dictionary<Rect2I, float> Platforms { get; set; } = new();

    /// <summary>How strongly a lamp behind or beside an actor lights the edge that faces it. 0 for none.</summary>
    [Export(PropertyHint.Range, "0,4,0.05")] public float ActorRim { get; set; }

    /// <summary>Actors who stand on <see cref="OutlineLayer"/> only. A lamp whose cull mask leaves that layer out does not
    /// light them, so they stay dark in front of what it lights.</summary>
    [Export] public Godot.Collections.Array<StringName> Outlines { get; set; } = new();

    [Export(PropertyHint.Range, "1,20,1")] public int OutlineLayer { get; set; } = 6;

    private readonly System.Collections.Generic.Dictionary<StringName, SetPiece> _pieces = new();
    private bool _built;

    public override bool IsBuilt => _built;

    public override void _Ready()
    {
        base._Ready();
        foreach (var child in GetNode("%Pieces").GetChildren())
            if (child is Node3D piece) _pieces[piece.Name] = new SetPiece(piece);
    }

    /// <summary>The room stands as authored, so only the camera is taken.</summary>
    public override void Build()
    {
        _built = true;
        Camera.Current = true;
    }

    protected override void Dress(StringName id, CutsceneActor actor)
    {
        if (ActorRim > 0f) actor.SetRim(ActorRim);
        if (Outlines.Contains(id)) actor.Sprite.Layers = 1u << (OutlineLayer - 1);
    }

    public override float SurfaceY(Vector2I tile)
    {
        float y = 0f;
        foreach (var (area, height) in Platforms)
            if (area.HasPoint(tile)) y = Mathf.Max(y, height);
        return y;
    }

    public SetPiece Piece(StringName id) => _pieces.TryGetValue(id, out var piece) ? piece
        : throw new InvalidOperationException($"[RoomSet] {Name} has no piece '{id}'.");
}
