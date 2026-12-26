using Godot;
using Ungilded.Story;

namespace Ungilded.Dev;

/// <summary>Play the ward test maps (F6 on <c>scenes/dev/ward/ward_play.tscn</c>). Saves made there go to
/// <see cref="SaveFile"/>, so the player's own stay as they are.</summary>
public partial class WardPlay : Node
{
    [Export] public PackedScene PrologueScene { get; set; } = null!;
    [Export] public string SaveFile { get; set; } = "user://ward_play.json";

    private string _players = "";

    public override void _Ready()
    {
        _players = StorySaves.FilePath;
        StorySaves.FilePath = SaveFile;
        StorySaves.OpenNew();
        AddChild(PrologueScene.Instantiate());
    }

    public override void _ExitTree() => StorySaves.FilePath = _players;
}
