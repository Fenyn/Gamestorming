using System.Linq;
using System.Text.Json;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Data;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SkillOutcomeSpike
{
    private async Task CheckMinorMagic()
    {
        foreach (var tradition in FreeplayMinorMagic.Traditions)
        {
            var choice = FreeplayMinorMagic.Default(tradition);
            Check($"Minor Magic {tradition}: two common executable choices", FreeplayMinorMagic.IsValid(choice));
            var build = new FreeplayBuild { HeroId = "elara", MinorMagic = choice, Picks = [new(2, FreeplayOptions.Class, "minor-magic")] };
            for (int level = 2; level <= 6; level++)
            {
                var rogue = PresetCharacters.BuildFreeplay(build, level);
                Check($"Minor Magic {tradition} level {level}: two cantrips and no wizard preparations", rogue.Spellcasting.Cantrips.Count == 2
                    && rogue.Spellcasting.LeveledSpells.Count == 0 && rogue.Spellcasting.CantripCapacity == 2
                    && rogue.Spellcasting.Cantrips.All(spell => spell.CastingSource != null && spell.Spell.Traditions.Contains(tradition)));
                Check($"Minor Magic {tradition} level {level}: Charisma and trained proficiency", StatsCalculator.CalculateSpellDC(rogue) == 13 + level
                    && StatsCalculator.CalculateSpellAttack(rogue) == 3 + level);
            }
            var saved = JsonSerializer.Deserialize<FreeplayBuild>(JsonSerializer.Serialize(build.Copy()))!;
            Check($"Minor Magic {tradition}: choices survive copy and save", saved.MinorMagic!.Tradition == tradition
                && saved.MinorMagic.Cantrips.SequenceEqual(choice.Cantrips) && !ReferenceEquals(build.Copy().MinorMagic!.Cantrips, choice.Cantrips));
            var actor = PresetCharacters.BuildFreeplay(saved, 2);
            var replacement = FreeplaySpellbook.Eligible(actor, 0, 0).FirstOrDefault(spell => !choice.Cantrips.Contains(spell.SpellId));
            Check($"Minor Magic {tradition}: spellbook exposes only common cantrips", FreeplaySpellbook.Pool(actor, 0).All(spell => MinorMagicFeature.IsEligible(spell, tradition))
                && FreeplaySpellbook.Pool(actor, 1).Count == 0);
            if (replacement != null)
            {
                Check($"Minor Magic {tradition}: spellbook assignment is persistent", FreeplaySpellbook.Assign(saved, actor, 0, 0, replacement.SpellId)
                    && PresetCharacters.BuildFreeplay(saved, 2).Spellcasting.Cantrips[0].SpellId == replacement.SpellId);
            }
        }
        var combatBuild = new FreeplayBuild { HeroId = "elara", MinorMagic = new(SpellcastingTradition.Occult,
            ["feat-void-warp", "feat-haunting-hymn"]), Picks = [new(2, FreeplayOptions.Class, "minor-magic")] };
        var caster = PresetCharacters.BuildFreeplay(combatBuild, 2);
        using var arena = new Arena(); arena.Register(caster); arena.Grid.PlaceCreature(caster, new PF2e.Vector2Int(2, 1));
        arena.Runtime.Random.EnqueueD20(1);
        Check("Minor Magic: native cantrip executes through the player command", await arena.Executor.ExecuteCast(caster, "feat-void-warp", -1,
            arena.Target.GridPosition) == ActionExecutionResult.Completed && caster.Actions.TotalActionsRemaining == 1);
        Check("Minor Magic: owned spell clone retains its critical failure rider", arena.Target.Conditions.HasCondition(Condition.Enfeebled)
            && UtilityCantrips.Get("feat-void-warp").CastingSource == null);
        caster.Actions.RefillActions();
        Check("Minor Magic: host rejects an unselected template without spending", await arena.Executor.ExecuteCast(caster, PresetSpells.IgnitionId, -1,
            arena.Target.GridPosition) == ActionExecutionResult.Rejected && caster.Actions.TotalActionsRemaining == 3);
        PresetCharacters.RefreshFreeplayCasting(caster, combatBuild);
        Check("Minor Magic: rest preserves the selected cantrips", caster.Spellcasting.Cantrips.Select(spell => spell.SpellId).SequenceEqual(combatBuild.MinorMagic.Cantrips)
            && caster.Spellcasting.LeveledSpells.Count == 0);
    }
}
