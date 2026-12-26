using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Data;
using Ungilded.World;

namespace Ungilded.Freeplay;

/// <summary>Someone who stands in a dungeon room: the sprite at <see cref="SpritePath"/>, or while that file is
/// missing the first of <see cref="Faces"/> who is not in the party.</summary>
public partial class DungeonPerson : Node3D
{
    [Export] public PackedScene ActorScene { get; set; } = null!;
    /// <summary>An <see cref="EnemySpriteDefinition"/>. The file can be missing.</summary>
    [Export(PropertyHint.File, "*.tres")] public string SpritePath { get; set; } = "";
    /// <summary>Clips to stand in, the first that the sprite has. With none of them it stands as its file says.</summary>
    [Export] public Godot.Collections.Array<StringName> StandClips { get; set; } = new() { "idle", "rest" };
    /// <summary>Hero sprites to choose from, by hero id.</summary>
    [Export] public Godot.Collections.Array<StringName> Faces { get; set; } = new();

    public IReadOnlyList<StringName> Avoid { get; set; } = System.Array.Empty<StringName>();

    public override void _Ready()
    {
        if (OwnSprite() is { } own)
        {
            PartyActor.Attach(this, ActorScene, Name, own, Vector2.Down);
            return;
        }
        var face = Faces.FirstOrDefault(id => !Avoid.Contains(id)) ?? Faces[0];
        PartyActor.Attach(this, ActorScene, face, Vector2.Down);
    }

    private EnemySpriteDefinition? OwnSprite()
    {
        if (!ResourceLoader.Exists(SpritePath) || GD.Load<EnemySpriteDefinition>(SpritePath) is not { Frames: { } frames } sprite) return null;
        if (StandClips.FirstOrDefault(clip => frames.HasAnimation(clip)) is not { } stand) return sprite;
        var standing = (EnemySpriteDefinition)sprite.Duplicate();
        standing.IdleAnimation = standing.EaseIdleAnimation = stand;
        return standing;
    }
}
