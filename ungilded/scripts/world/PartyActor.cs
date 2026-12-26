using Godot;
using Ungilded.Data;
using Ungilded.Story.Cutscene;

namespace Ungilded.World;

/// <summary>The hero billboard a party member walks with: a <see cref="CutsceneActor"/> drawn from the
/// hero's sprite folder.</summary>
public static class PartyActor
{
    /// <summary>Add the actor for <paramref name="heroId"/> under <paramref name="owner"/> at its
    /// origin, shown and facing <paramref name="facing"/>.</summary>
    public static CutsceneActor Attach(Node3D owner, PackedScene scene, StringName heroId, Vector2 facing)
        => Attach(owner, scene, heroId, EnemySpriteMap.Definition(HeroSpriteMap.FolderFor(heroId)), facing);

    /// <summary>The same for someone drawn by <paramref name="definition"/>.</summary>
    public static CutsceneActor Attach(Node3D owner, PackedScene scene, StringName id, EnemySpriteDefinition? definition, Vector2 facing)
    {
        var actor = CutsceneActor.Spawn(scene, id, definition);
        owner.AddChild(actor);
        actor.Place(Vector2I.Zero, Vector3.Zero, facing);
        return actor;
    }
}
