using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Presets;
using Ungilded.Tutorial;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

public partial class CombatEventsSpike
{
    private const string HealSpellId = "events-heal";

    private async Task CheckHealSpell()
    {
        var hero = Fighter();
        hero.Health.SetCurrentHP(5);
        var healer = PrologueCast.BuildFriend();
        healer.Spellcasting = new PF2e.CharacterComponents.Spellcasting(healer, healer.Stats);
        healer.Spellcasting.Sources.Add(new SpellcastingSource { CastingType = SpellcastingType.Prepared });
        healer.Spellcasting.LeveledSpells.Add(new SpellCastAction
        {
            SpellId = HealSpellId, ActionName = "Events heal", ActionCostCount = 1, CanTargetSelf = true, RequiresTarget = true,
            TargetMode = TargetMode.Allies, Traits = new TraitCollection(), Area = new AreaDefinition { RangeInFeet = 30 },
            Spell = new SpellDefinition { SpellLevel = 1, DefenseType = SpellDefenseType.None, HealingFormula = new DiceFormula(1, 1, 5) },
        });
        var setup = Setup(hero, (Foe(), new PF2eVec(8, 6)));
        setup.Party.Add((healer, new PF2eVec(2, 3)));
        var fight = await Fight.Start(setup);
        try
        {
            if (!Ensure("Heal: the hero's turn starts", fight.Started)) return;
            var result = await fight.Actions.ExecuteCast(healer, HealSpellId, -1, hero.GridPosition);
            Check("Heal: the cast completes through the session", result == ActionExecutionResult.Completed);
            var healed = fight.Outcomes.OfType<HealingOutcome>().ToList();
            Check("Heal: one healing outcome for 6 HP", healed.Count == 1 && healed[0].Amount == 6 && hero.Health.CurrentHP == 11);
            Check("Heal: the outcome carries the spell's identity and caster",
                healed.Count == 1 && healed[0].Action?.ActionId == HealSpellId && ReferenceEquals(healed[0].Action.Actor, healer));
            Check($"Heal: one presented heal ({fight.Order()})", fight.Order() == "Heal");
            CheckOnce("Heal", fight);
        }
        finally { await fight.End(); }
    }

    private async Task CheckLayOnHands()
    {
        var champion = PresetCharacters.BuildWayfarer(BulwarkWayfarers.Find("aldric")!, 1);
        var hero = Fighter();
        hero.Health.SetCurrentHP(5);
        var setup = Setup(champion, (Foe(), new PF2eVec(8, 6)));
        setup.Party.Add((hero, new PF2eVec(3, 2)));
        var fight = await Fight.Start(setup);
        try
        {
            if (!Ensure("Lay on Hands: the champion's turn starts", fight.Started)) return;
            int before = hero.Health.CurrentHP;
            var result = await fight.Actions.ExecuteSkillAction(champion, "lay-on-hands", hero.GridPosition);
            Check("Lay on Hands completes through the session", result == ActionExecutionResult.Completed);
            var healed = fight.Outcomes.OfType<HealingOutcome>().ToList();
            Check($"Lay on Hands: one healing outcome ({before} → {hero.Health.CurrentHP} HP)", healed.Count == 1 && hero.Health.CurrentHP > before);
            Check("Lay on Hands: the heal names no source, and its occurrence names the champion",
                healed.Count == 1 && healed[0].Source == null && healed[0].Action?.ActionId == "lay-on-hands"
                && ReferenceEquals(healed[0].Action.Actor, champion));
            var shown = fight.Presented.Where(e => e.Type == BattleEventType.Healed).ToList();
            Check("Lay on Hands: the presented heal names the champion", shown.Count == 1 && ReferenceEquals(shown[0].Source, champion));
            Check($"Lay on Hands: the action, then one heal ({fight.Order()})", fight.Order() == "Use,Heal");
            CheckOnce("Lay on Hands", fight);
        }
        finally { await fight.End(); }
    }

    private async Task CheckPersistentTick()
    {
        var hero = Fighter();
        var rat = DyingRat();
        var hooks = new TutorialHooks();
        hooks.ScriptEnemyTurn(rat, 1, new ScriptedTurn().EndTurn());
        var fight = await Fight.Start(Setup(hero, (rat, new PF2eVec(6, 2))), hooks);
        var finished = new TaskCompletionSource<BattleResult>(TaskCreationOptions.RunContinuationsAsynchronously);
        fight.Session.EncounterFinished += r => finished.TrySetResult(r);
        try
        {
            if (!Ensure("Persistent tick: the hero's turn starts", fight.Started)) return;
            fight.Session.Run(() => rat.Conditions.ApplyPersistentDamage(new DiceFormula(0, 0, 3), DamageType.Acid, hero));
            fight.Runtime.Random.EnqueueD20(2);
            fight.Session.RequestEndPlayerTurn();
            Check("Persistent tick: the encounter ends after the rat's turn", await Completes(finished.Task) && finished.Task.Result == BattleResult.Team1Wins);

            var tick = fight.Outcomes.OfType<DamageOutcome>().FirstOrDefault();
            var death = fight.Outcomes.OfType<DeathOutcome>().FirstOrDefault();
            Check("Persistent tick: the tick is persistent acid from the hero, outside any action",
                tick is { Cause: DamageCause.Persistent, Action: null } && ReferenceEquals(tick.Source, hero));
            Check("Persistent tick: the death follows the tick", death != null && tick != null && death.Sequence > tick.Sequence);
            Check($"Persistent tick: one hit, then one death ({fight.Order()})", fight.Order() == "Dmg,Died");
            CheckOnce("Persistent tick", fight);
        }
        finally { await fight.End(); }
    }
}
