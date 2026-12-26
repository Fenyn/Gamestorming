using Godot;
using Ungilded.World;

namespace Ungilded.Freeplay;

/// <summary>A spot of a dungeon room with its model on it.</summary>
public partial class DungeonSpot : StorySpot
{
    private DungeonModel? _model;
    private Node3D? _glint;

    /// <summary>Stand <paramref name="scene"/> on the spot, already used or not.</summary>
    public DungeonModel Stand(PackedScene scene, bool used)
    {
        _model = scene.Instantiate<DungeonModel>();
        AddChild(_model);
        _model.Used = used;
        CueHeight = _model.CueHeight;
        return _model;
    }

    /// <summary>Hang <paramref name="scene"/> at <paramref name="height"/> metres over the spot, shown by <see cref="ShowGlint"/>.</summary>
    public void Hang(PackedScene scene, float height, bool shown)
    {
        _glint = scene.Instantiate<Node3D>();
        _glint.Position = Vector3.Up * height;
        _glint.Visible = shown;
        AddChild(_glint);
    }

    public void ShowGlint(bool shown)
    {
        if (_glint != null) _glint.Visible = shown;
    }

    public void MarkUsed()
    {
        if (_model != null) _model.Used = true;
    }
}
