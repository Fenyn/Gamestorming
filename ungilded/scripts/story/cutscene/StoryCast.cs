using Godot;
using Godot.Collections;
using Ungilded.Data;

namespace Ungilded.Story.Cutscene;

/// <summary>The sprite folder that draws each of the story's own people on a <see cref="CutsceneSet"/>.
/// Point a row at another folder to change who is drawn in every scene.</summary>
[GlobalClass]
public partial class StoryCast : Resource
{
    /// <summary>Actor id to the folder that holds its <c>sprite.tres</c>. A joined picture of two people has a row too.</summary>
    [Export] public Dictionary<StringName, string> Folders { get; set; } = new();

    /// <summary>Who draws a person whose own row is missing or has no sprite in its folder yet.</summary>
    [Export] public Dictionary<StringName, string> StandIns { get; set; } = new();

    /// <summary>True when the row's own sprite is drawn.</summary>
    public bool HasArt(StringName id) =>
        Folders.TryGetValue(id, out var folder) && ResourceLoader.Exists(EnemySpriteMap.DefinitionPath(folder));

    public string? FolderFor(StringName id) =>
        !HasArt(id) && StandIns.TryGetValue(id, out var standIn) ? standIn
        : Folders.TryGetValue(id, out var folder) ? folder : null;

    /// <summary>The clip a person of <see cref="WalkSpeeds"/> walks with.</summary>
    [Export] public StringName WalkClip { get; set; } = "walk";

    /// <summary>People whose folder serves other scenes too and names another gait there. Here they walk with
    /// <see cref="WalkClip"/>. The value is the metres per second at which its planted foot stays in place.</summary>
    [Export] public Dictionary<StringName, float> WalkSpeeds { get; set; } = new();

    /// <summary>Clips a person stands and walks with here in place of the art's own, such as with the sword put away. Art
    /// without the clip keeps its own.</summary>
    [Export] public Dictionary<StringName, StringName> StandClips { get; set; } = new();
    [Export] public Dictionary<StringName, StringName> WalkClips { get; set; } = new();

    /// <summary>The art of <paramref name="id"/> with its walk of <see cref="WalkSpeeds"/> and its clips of <see cref="StandClips"/>. The shared
    /// definition is not changed, and it comes back as it is while the art has no such clip.</summary>
    public EnemySpriteDefinition? WithWalk(StringName id, EnemySpriteDefinition? definition)
    {
        if (definition?.Frames is not { } frames || !HasArt(id)) return definition;
        var walk = WalkClips.TryGetValue(id, out var named) && frames.HasAnimation(named) ? named : WalkClip;
        bool walks = frames.HasAnimation(walk) && WalkSpeeds.ContainsKey(id);
        bool stands = StandClips.TryGetValue(id, out var stand) && frames.HasAnimation(stand);
        if (!walks && !stands) return definition;
        var own = (EnemySpriteDefinition)definition.Duplicate();
        if (stands) own.EaseIdleAnimation = stand!;
        if (walks)
        {
            own.EaseMoveAnimation = walk;
            own.EaseMoveSpeed = WalkSpeeds[id];
        }
        return own;
    }
}
