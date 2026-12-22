using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Actions;
using PF2e.Core;
using Ungilded.Autoload;
using Ungilded.Data;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

/// <summary>Checks that each accepted monster sprite is reachable from the freeplay pool and
/// loads its default combat frame. Alternate equipment clips stay authored in their resources.</summary>
public partial class MonsterPoolSpriteSpike : SpikeBase
{
    private static readonly (CreatureRef Creature, string Idle, int Clips)[] Expected =
    {
        (EncounterTables.GuardDog, "rest", 2),
        (EncounterTables.SkeletonGuard, "scimitar", 6),
        (EncounterTables.SkeletalChampion, "sword_shield", 6),
        (EncounterTables.Mitflit, "shortsword", 3),
        (EncounterTables.HalflingStreetWatcher, "pan", 3),
        (EncounterTables.SewerOoze, "rest", 1),
        (EncounterTables.Compsognathus, "rest", 1),
        (EncounterTables.Grindylow, "spear", 2),
        (EncounterTables.Homunculus, "rest", 1),
        (EncounterTables.Eagle, "rest", 1),
        (EncounterTables.Bloodseeker, "rest", 1),
        (EncounterTables.Sprigjack, "rest", 1),
        (EncounterTables.AzarketiCrabCatcher, "dagger_cage", 2),
        (EncounterTables.GiantCentipede, "rest", 1),
        (EncounterTables.CrawlingHand, "rest", 1),
        (EncounterTables.FlashBeetle, "rest", 2),
        (EncounterTables.AnimatedBroom, "rest", 1),
        (EncounterTables.ZombieShambler, "shirt_grey", 3),
    };

    protected override Task RunSpikeAsync(DataManager data)
    {
        var pool = FreeplayEncounters.EligibleCreatures(data);
        Check("freeplay pool has eligible imported creatures", pool.Length > 0);
        foreach (var (creature, idle, clips) in Expected)
        {
            var definition = data.ResolveCreature(creature);
            Check($"{creature.DisplayName} resolves from its source pack", definition != null);
            if (definition == null) continue;
            Check($"{creature.DisplayName} is in the actual freeplay pool",
                pool.Any(entry => CreatureSlug.Normalize(entry.CreatureName) == creature.Slug));
            var unit = CreatureFactory.Create(definition, teamId: 2);
            Check($"{creature.DisplayName} can be built for an encounter", unit.CreatureStats != null);
            if (creature == EncounterTables.Mitflit)
                Check("Mitflit retains a strike action for the AI",
                    definition.AvailableActions?.Any(action => action is StrikeAction) == true);
            string folder = EnemySpriteMap.FolderForCreature(unit.Name, unit.CreatureStats?.Size ?? PF2e.Data.CreatureSize.Medium);
            Check($"{creature.DisplayName} maps to authored art", !folder.GetFile().StartsWith("placeholder"));
            var art = EnemySpriteMap.Definition(folder);
            Check($"{creature.DisplayName} sprite resource loads", art?.Frames != null);
            if (art?.Frames == null) continue;
            Check($"{creature.DisplayName} uses the accepted default pose", art.IdleAnimation == idle);
            Check($"{creature.DisplayName} retains its authored variants", art.Frames.GetAnimationNames().Length == clips);
            if (creature == EncounterTables.HalflingStreetWatcher)
                Check("Street Watcher retains sling staff and unarmed poses",
                    art.Frames.HasAnimation("sling_staff") && art.Frames.HasAnimation("unarmed"));
            if (creature == EncounterTables.Grindylow)
                Check("Grindylow retains an unarmed pose", art.Frames.HasAnimation("unarmed"));
            if (creature == EncounterTables.Eagle)
                Check("Eagle has a static visual lift above its ground shadow",
                    Mathf.IsEqualApprox(art.VisualElevationMetres, 0.3f) && Mathf.IsEqualApprox(art.GroundAnchorX, 68f));
            if (creature == EncounterTables.Bloodseeker)
                Check("Bloodseeker has a static visual lift above its ground shadow",
                    Mathf.IsEqualApprox(art.VisualElevationMetres, 0.18f) && Mathf.IsEqualApprox(art.GroundAnchorX, 33f));
            if (creature == EncounterTables.Sprigjack)
                Check("Sprigjack rests at the center ground anchor",
                    Mathf.IsZeroApprox(art.VisualElevationMetres) && Mathf.IsEqualApprox(art.GroundAnchorX, 24f));
            if (creature == EncounterTables.AzarketiCrabCatcher)
                Check("Azarketi Crab Catcher keeps its unarmed pose",
                    art.Frames.HasAnimation("unarmed")
                    && Mathf.IsZeroApprox(art.VisualElevationMetres)
                    && Mathf.IsEqualApprox(art.GroundAnchorX, 40f));
            if (creature == EncounterTables.GuardDog)
                Check("Grounded sprites keep zero visual lift", Mathf.IsZeroApprox(art.VisualElevationMetres));
            Check($"{creature.DisplayName} default texture loads",
                art.Frames.HasAnimation(art.IdleAnimation)
                && art.Frames.GetFrameCount(art.IdleAnimation) > 0
                && art.Frames.GetFrameTexture(art.IdleAnimation, 0) is { } texture
                && texture.GetWidth() > 0 && texture.GetHeight() > 0);
        }
        return Task.CompletedTask;
    }
}
