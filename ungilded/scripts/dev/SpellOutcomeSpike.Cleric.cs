using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.CharacterComponents;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Data;

namespace Ungilded.Dev;

public partial class SpellOutcomeSpike
{
    private async Task CheckClericSpells(BattleGrid grid)
    {
        var caster = Caster(); var ally = Caster(); var undead = Caster(); undead.TeamId = 2; undead.Health.HasVoidHealing = true;
        var actors = new[] { caster, ally, undead };
        grid.PlaceCreature(caster, new(1, 1)); grid.PlaceCreature(ally, new(2, 1)); grid.PlaceCreature(undead, new(1, 2));
        foreach (var actor in actors) { _runtime.World.Registry.Register(actor); actor.Health.TakeDamage(new DamageResult { TotalDamage = 30 }); }
        caster.Spellcasting.DivineFont = new DivineFontPool(); caster.Spellcasting.DivineFont.Configure(PresetSpells.HealIdentity, 6, 3);
        var features = new FeatureHolder(); caster.Features = features; features.Initialize(caster); features.GrantFeature(ClericFeatCatalog.Create("healing-hands"));
        var heal = PresetSpells.Get(PresetSpells.HealId)!; var harm = PresetSpells.Get(PresetSpells.HarmId)!;
        caster.Spellcasting.LeveledSpells.Add(heal); caster.Spellcasting.LeveledSpells.Add(harm);
        var runner = new BattleRunner(); runner.SetPresenter(_ => Task.CompletedTask);
        var spells = new SpellActions(grid, new BattleEventEmitter(runner), id => id == heal.SpellId ? heal : harm);
        try
        {
            Check("Heal and Harm use Core identities and all three casting forms", heal.Spell.Identity == DivineSpellCatalog.HealIdentity
                && harm.Spell.Identity == DivineSpellCatalog.HarmIdentity && heal.Spell.CostVariants.Count == 3 && harm.Spell.CostVariants.Count == 3);
            var targets = spells.GetSpellTargets(caster, heal.SpellId, 0);
            Check("Heal touch can target a living ally and an undead enemy", targets.Kind == TargetingKind.SingleAny
                && targets.Tiles.Contains(ally.GridPosition) && targets.Tiles.Contains(undead.GridPosition));
            int hp = undead.Health.CurrentHP; _runtime.Random.EnqueueD20(1); _runtime.Random.EnqueueDie(4, 4, 4);
            Check("Hosted Heal damages undead and consumes one font casting", await spells.ExecuteCast(caster, heal.SpellId, 0, undead.GridPosition) == ActionExecutionResult.Completed
                && undead.Health.CurrentHP < hp && caster.Spellcasting.DivineFont.CurrentSlots == 4);
            caster.Actions.RefillActions(); hp = ally.Health.CurrentHP; _runtime.Random.EnqueueDie(3, 3, 3);
            Check("Hosted two-action Heal scales its flat healing with the consumed rank", await spells.ExecuteCast(caster, heal.SpellId, 1, ally.GridPosition) == ActionExecutionResult.Completed
                && ally.Health.CurrentHP - hp == 30 && caster.Actions.TotalActionsRemaining == 1);
            caster.Actions.RefillActions(); caster.Spellcasting.DivineFont.Configure(DivineSpellCatalog.HarmIdentity, 6, 1);
            var harmTargets = spells.GetSpellTargets(caster, harm.SpellId, 0);
            Check("Harm touch cannot heal an unwilling undead enemy", !harmTargets.Tiles.Contains(undead.GridPosition));
            undead.TeamId = caster.TeamId; hp = undead.Health.CurrentHP; _runtime.Random.EnqueueDie(4);
            Check("Hosted Harm heals a willing undead ally", await spells.ExecuteCast(caster, harm.SpellId, 0, undead.GridPosition) == ActionExecutionResult.Completed
                && undead.Health.CurrentHP - hp == 4);
            caster.Spellcasting.LeveledSpells.Clear(); caster.Actions.RefillActions();
            var fontEntry = spells.GetSpellEntries(caster).FirstOrDefault(entry => entry.SpellId == "font-harm" && entry.VariantIndex == 0);
            Check("Font castings remain available without ordinary preparations", fontEntry?.Castable == true && fontEntry.SlotsText.StartsWith("font x"));
            hp = undead.Health.CurrentHP; _runtime.Random.EnqueueDie(4);
            Check("An unprepared font spell executes through the hosted command", await spells.ExecuteCast(caster, "font-harm", 0, undead.GridPosition) == ActionExecutionResult.Completed
                && undead.Health.CurrentHP - hp == 4 && caster.Spellcasting.LeveledSpells.Count == 0);
            Check("Hosted casts leave shared spell definitions and variants clear", heal.ActiveVariant == null && harm.ActiveVariant == null
                && heal.Spell.DamageFormula.DieSize == 8 && !heal.Traits.HasTraitById("concentrate"));
        }
        finally
        {
            features.RevokeAll(); _runtime.Random.ClearAllOverrides();
            foreach (var actor in actors) { grid.RemoveCreature(actor); _runtime.World.Registry.Unregister(actor); }
        }
    }
}
