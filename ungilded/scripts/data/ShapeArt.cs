using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Spellcasting.Forms;

namespace Ungilded.Data;

/// <summary>The sprite folder of each shape a monster takes with Change Shape. A shape without a row here keeps the
/// monster's own sprite, and enemies do not choose it.</summary>
public static class ShapeArt
{
    private const string Root = "res://assets/sprites/enemies/";

    private static readonly Dictionary<(string Creature, string Shape), string> Folders = new()
    {
        [("wererat", "giant-rat")] = Root + "rat_v3",
        [("werewolf", "wolf")] = Root + "wolf_base",
        [("werebear", "bear")] = Root + "grizzly_bear_base",
        [("cacodaemon", "lizard")] = Root + "cacodaemon_lizard",
        [("cacodaemon", "octopus")] = Root + "cacodaemon_octopus",
        [("cacodaemon", "scorpion")] = Root + "cacodaemon_scorpion",
        [("cassisian", "dog")] = Root + "cassisian_dog",
        [("cassisian", "fish")] = Root + "cassisian_fish",
    };

    /// <summary>Tell the rules which shapes have a picture. Safe to repeat.</summary>
    public static void Register()
    {
        foreach (var (creature, shape) in Folders.Keys) CreatureShapes.RegisterPicture(creature, shape);
    }

    /// <summary>The folder that draws a creature in <paramref name="shape"/>, or null when its own sprite does.</summary>
    public static string? FolderOf(ICharacter creature, string? shape)
        => shape != null && Folders.TryGetValue((SlugOf(creature), shape), out var folder) ? folder : null;

    /// <summary>The folders of all shapes a creature can take, to load ahead.</summary>
    public static IEnumerable<string> FoldersFor(ICharacter creature)
        => creature.CreatureStats == null ? Enumerable.Empty<string>() : Folders.Where(row => row.Key.Creature == SlugOf(creature)).Select(row => row.Value);

    private static string SlugOf(ICharacter creature) => CreatureSlug.Normalize(creature.CreatureStats?.SourceDefinition?.CreatureName);
}
