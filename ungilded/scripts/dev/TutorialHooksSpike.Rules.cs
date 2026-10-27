using System;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Knowledge;
using Ungilded.Tutorial;
using Ungilded.Tutorial.Encounters;

namespace Ungilded.Dev;

/// <summary>
/// Checks of the tutorial rules that need no running fight: forced rolls that cannot be met return
/// no roll instead of throwing (A4-3), a commit force waits for its order kind and target and drops
/// at the next turn start (A4-1, A4-2), the forced-reveal queue clears (A4-9), an HP threshold
/// crossed by a killing blow does not run (C6), the Control lock (A2-3), the flat-check guard
/// (A4-6), bomb dice (A4-7) and kill dice (A4-8).
/// </summary>
public partial class TutorialHooksSpike
{
    /// <summary>The checks run in an encounter of their own with no board fight: the hooks bind to it
    /// for forced dice, and the rules read its services.</summary>
    private async Task CheckTutorialRules()
    {
        using var scope = new EngineEncounterScope(PF2e.Grid.BattleGrid.CreateFlat(8, 8), _ => false,
            _ => Task.FromResult(false), (_, _) => null);
        using var entered = scope.Runtime.Enter();
        _hooks.Bind(scope.Runtime);
        try { await CheckTutorialRulesIn(scope.Runtime); }
        finally { _hooks.Unbind(scope.Runtime); }
    }

    private async Task CheckTutorialRulesIn(EncounterRuntime runtime)
    {
        Check("no d20 gives a critical failure at +30 vs DC 10: no roll, no throw",
            TutorialHooks.D20ForCheck(30, 10, DegreeOfSuccess.CriticalFailure) == null);
        Check("an unknown skill id gives no roll, no throw",
            TutorialHooks.D20ForSkill(_hero, _ratA, "no-such-skill", DegreeOfSuccess.Success) == null);

        _hooks.ForceNextReveal(_ratA.CreatureStats!.CreatureId, CreatureKnowledgeField.AC);
        _hooks.ClearForcedReveals();
        Check("ClearForcedReveals empties the reveal queue", _hooks.TakeForcedReveals(_ratA.CreatureStats.CreatureId, 2).Count == 0);

        Check("the Control flyout is allowed by default", _hooks.IsCommandAllowed(TutorialHooks.ControlCommand));
        _hooks.ControlLocked = true;
        Check("ControlLocked refuses the Control flyout and keeps Move", !_hooks.IsCommandAllowed(TutorialHooks.ControlCommand)
            && _hooks.IsCommandAllowed("Move"));
        _hooks.ControlLocked = false;

        int fired = 0;
        using (_hooks.OnHpBelow(_ratA, 0.5f, () => { fired++; return Task.CompletedTask; }))
        {
            await _hooks.RaiseDamage(_ratA, 0);
            await _hooks.RaiseDamage(_ratA, 1);
        }
        Check($"an HP threshold crossed by a blow to 0 HP is marked fired and does not run ({fired} runs)", fired == 0);

        Check("no flat check stands before the hero's Strike on a rat", TutorialDice.FlatCheckBefore(_hero, _ratA) == null);
        var dazzled = ConditionDatabase.Instance!.Dazzled;
        _hooks.ClearForcedDice();
        _hero.Conditions.AddCondition(dazzled);
        Check("a dazzled attacker is reported before a forced roll", TutorialDice.FlatCheckBefore(_hero, _ratA) == "dazzled");
        _hero.Conditions.RemoveCondition(dazzled);

        Check("a forced Alchemist's Fire throw queues its 1d8 at 4; the acid flask has no damage dice",
            TutorialRolls.BombDice(AlchemicalItems.AlchemistsFireLesser()).SequenceEqual(new[] { 4 })
            && TutorialRolls.BombDice(AlchemicalItems.AcidFlaskLesser()).Length == 0);

        var dice = TutorialRolls.KillDice(_hero, _ratA);
        var preview = CombatPreviewCalculator.CalculateAttackPreview(_hero, _ratA);
        int flat = preview.DamageMin - WeaponAttackCalculator.ResolveWeapon(_hero).GetEffectiveDamageDice().NumberOfDice;
        Check($"KillDice brings the rat to 0 HP ({string.Join("+", dice)} + {flat} vs {_ratA.Health.CurrentHP} HP)",
            dice.Sum() + flat >= _ratA.Health.CurrentHP);

        CheckCommitForce(runtime.Random);
    }

    /// <summary>A stage with no scene: only its dice and commit logic run here.</summary>
    private void CheckCommitForce(EncounterRandom dice)
    {
        var stage = new EncounterStage(this)
        {
            Index = 0, Attempt = 1, Scene = null!, Hooks = _hooks, Popup = null!, Dialogue = null!, Battle = null!,
            Player = _hero, Friend = _friend, Enemies = new[] { _ratA, _ratB },
            Lines = new PrologueLines(null, null, null, null, null), PopupLog = new(), Clock = new(),
        };
        stage.HoldTurns = false;
        int leftovers = _hooks.LeftoverDiceCount;

        stage.ForceOnCommit(() => 12, PlayerOrderKind.Reaction, _ratA, 6);
        stage.OnCommit(new PlayerOrder(PlayerOrderKind.Other));
        Check("a reaction force does not fire on a Move", !dice.HasD20Overrides && stage.CommitForcePending);
        stage.OnTurnStarted(_hero).Wait();
        Check("the next turn start drops the waiting force (the reaction was declined)", !stage.CommitForcePending);

        stage.ForceOnCommit(() => 12, PlayerOrderKind.Strike, _ratA, 6);
        stage.OnCommit(new PlayerOrder(PlayerOrderKind.Strike, _ratB));
        Check("a Strike force for rat A does not fire on a Strike at rat B", !dice.HasD20Overrides && stage.CommitForcePending);
        stage.OnCommit(new PlayerOrder(PlayerOrderKind.Strike, _ratA));
        Check("the Strike at rat A takes the force", dice.HasD20Overrides && dice.HasDieOverrides && !stage.CommitForcePending);
        stage.OnTurnStarted(_ratA).Wait();
        Check($"a turn start empties unused forced dice and counts them ({_hooks.LeftoverDiceCount - leftovers})",
            !dice.HasD20Overrides && !dice.HasDieOverrides && _hooks.LeftoverDiceCount == leftovers + 1);
    }
}
