using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Spellcasting;
using Ungilded.Combat;

namespace Ungilded.Fx;

/// <summary>
/// Creates one of each effect the combatants' spells and abilities can play, one a frame as the fight opens, and drops it again.
/// The engine sets up an effect's shaders and textures the first time its scene is created. That held the
/// frame of a fight's first cast for 70 to 200 ms. A scene is only created ahead once per run of the game.
/// </summary>
public static class SpellVfxWarmup
{
    private static readonly HashSet<PackedScene> Ready = new();

    public static async Task PrepareOverFrames(Node host, SpellVfxLibrary? library, IEnumerable<ICharacter> combatants)
    {
        if (library == null) return;
        var scenes = combatants.SelectMany(unit => SpellScenes(library, unit).Concat(AbilityScenes(library, unit))).ToList();
        foreach (var scene in scenes)
        {
            if (scene == null || !Ready.Add(scene)) continue;
            scene.Instantiate().Free();
            await host.ToSignal(host.GetTree(), SceneTree.SignalName.ProcessFrame);
            if (!GodotObject.IsInstanceValid(host) || !host.IsInsideTree()) return;
        }
    }

    private static IEnumerable<PackedScene?> SpellScenes(SpellVfxLibrary library, ICharacter caster)
    {
        if (caster.Spellcasting is not { } casting) yield break;
        foreach (var spell in casting.Cantrips.Concat(casting.GetCastableLeveledSpells()))
            for (var look = SpellVfxCatalog.For(spell, caster); look != null; look = look.Alt)
            {
                yield return library.For("hd-cast-" + look.Cast);
                yield return library.For("hd-hand-" + look.Cast);
                yield return library.For(look.Family);
                if (look.DamageFamily != null) yield return library.For(look.DamageFamily);
                yield return library.LinkFor(look.LinkFamily);
                yield return library.LinkFor(look.AreaLinkFamily);
                foreach (string bolt in new[] { look.Bolt, look.Drain }.OfType<string>())
                {
                    yield return library.LinkFor("hd-bolt-" + bolt);
                    yield return library.For("hd-ping-" + bolt);
                }
            }
    }

    private static IEnumerable<PackedScene?> AbilityScenes(SpellVfxLibrary library, ICharacter unit)
    {
        foreach (string? id in AbilityIds(unit).Distinct())
        {
            if (SpellVfxCatalog.AbilityLook(id, unit) is not { } look) continue;
            yield return library.For(look.Family);
            if (look.Second != null) yield return library.For(look.Second);
            if (look.Moment == AbilityVfxMoment.Burst) yield return library.LinkFor("hd-bolt-acid");
        }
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
