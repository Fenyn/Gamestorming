using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Spellcasting;
using Ungilded.Combat;
using Ungilded.Data;

namespace Ungilded.Fx;

/// <summary>
/// Loads the effects the combatants' spells, abilities and hits can play on worker threads as the fight opens, then
/// creates one of each, one a frame, and drops it again.
/// The engine sets up an effect's shaders and textures the first time its scene is created. That held the
/// frame of a fight's first cast for 70 to 200 ms. A scene is only created ahead once per run of the game.
/// </summary>
public static class SpellVfxWarmup
{
    /// <summary>Scenes on their way at once. More of them would hold up the fight's own sprites.</summary>
    private const int Ahead = 4;

    private static readonly HashSet<string> Ready = new();

    public static async Task PrepareOverFrames(Node host, SpellVfxLibrary? library, IEnumerable<ICharacter> combatants)
    {
        if (library == null) return;
        var units = combatants.ToList();
        // Ordinary hits come first: the first Strike can land before the rest is in.
        var paths = HitPaths(library, units).Concat(units.SelectMany(unit => SpellPaths(library, unit).Concat(AbilityPaths(library, unit))))
            .OfType<string>().Where(path => !Ready.Contains(path)).Distinct().ToList();
        for (int i = 0; i < paths.Count; i++)
        {
            if (SpriteNormalPages.LoadsOnThreads)
                foreach (string ahead in paths.Skip(i).Take(Ahead)) library.Request(ahead);
            do
            {
                await host.ToSignal(host.GetTree(), SceneTree.SignalName.ProcessFrame);
                if (!GodotObject.IsInstanceValid(host) || !host.IsInsideTree()) return;
            } while (!library.IsReady(paths[i]));
            if (Ready.Add(paths[i])) library.Take(paths[i])?.Instantiate().Free();
        }
    }

    /// <summary>Every ordinary hit look: a rune, a bomb or a weakness can add any kind of damage.</summary>
    private static IEnumerable<string?> HitPaths(SpellVfxLibrary library, IReadOnlyList<ICharacter> units)
    {
        var slugs = units.Select(unit => CreatureSlug.Normalize(unit.CreatureStats?.SourceDefinition?.CreatureName))
            .Where(slug => slug.Length > 0).Distinct().Select(slug => slug + ":").ToList();
        // A creature's own rows are the looks of its Strikes and of abilities it shares with others.
        foreach (string id in SpellVfxCatalog.AbilityIds.Where(id => id.StartsWith("hit-") || slugs.Any(id.StartsWith)))
            foreach (string? path in LookPaths(library, SpellVfxCatalog.AbilityLook(id)!)) yield return path;
        foreach (string family in slugs.SelectMany(SpellVfxCatalog.ExtraFamilies)) yield return library.EffectPath(family);
    }

    private static IEnumerable<string?> SpellPaths(SpellVfxLibrary library, ICharacter caster)
    {
        if (caster.Spellcasting is not { } casting) yield break;
        foreach (var spell in casting.Cantrips.Concat(casting.GetCastableLeveledSpells()))
            for (var look = SpellVfxCatalog.For(spell, caster); look != null; look = look.Alt)
            {
                yield return library.EffectPath("hd-cast-" + look.Cast);
                yield return library.EffectPath("hd-hand-" + look.Cast);
                yield return library.EffectPath(look.Family);
                yield return library.EffectPath(look.DamageFamily);
                yield return library.LinkPath(look.LinkFamily);
                yield return library.LinkPath(look.AreaLinkFamily);
                foreach (string bolt in new[] { look.Bolt, look.Drain }.OfType<string>())
                {
                    yield return library.LinkPath("hd-bolt-" + bolt);
                    yield return library.EffectPath("hd-ping-" + bolt);
                }
            }
    }

    private static IEnumerable<string?> AbilityPaths(SpellVfxLibrary library, ICharacter unit)
    {
        foreach (string? id in AbilityIds(unit).Distinct())
        {
            yield return library.EffectPath(SpellVfxCatalog.AbilityFamily(id));
            if (SpellVfxCatalog.AbilityLook(id, unit) is { } look)
                foreach (string? path in LookPaths(library, look)) yield return path;
            foreach (var kind in Enum.GetValues<PF2e.Data.DamageType>())
                if (SpellVfxCatalog.AbilityLook(id + "-" + kind.ToString().ToLowerInvariant()) is { } dyed) yield return library.EffectPath(dyed.Family);
        }
    }

    private static IEnumerable<string?> LookPaths(SpellVfxLibrary library, AbilityVfxLook look)
    {
        yield return library.EffectPath(look.Family);
        yield return library.EffectPath(look.Second);
        if (look.Moment == AbilityVfxMoment.Burst) yield return library.LinkPath("hd-bolt-" + look.Bolt);
        if (look.Flies != null) yield return library.LinkPath("hd-bolt-" + look.Flies);
    }

    private static IEnumerable<string?> AbilityIds(ICharacter unit)
    {
        var definition = unit.CreatureStats?.SourceDefinition;
        foreach (var action in (definition?.AvailableActions ?? Enumerable.Empty<BaseAction>()).Concat(unit.Features?.GetAllGrantedActions() ?? new()))
        {
            if (action == null) continue;
            yield return action.ActionId;
            yield return SkillActionCatalog.IdForGrantedAction(action);
        }
        foreach (var skill in SkillActionCatalog.Basic) yield return skill.Id;
    }
}
