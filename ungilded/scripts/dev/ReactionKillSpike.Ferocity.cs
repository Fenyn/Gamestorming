using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Presets;
using Ungilded.Rules;
using Ungilded.Tutorial;

namespace Ungilded.Dev;

/// <summary>
/// The fourth fight: the Prologue Player, with Orc Ferocity and a Quick Shield Block reaction, stands at
/// 1 HP behind his raised shield, and the monk's first Flurry of Blows Strike is a critical hit. Shield
/// Block opens first. The damage left still drops him to 0, so the Orc Ferocity prompt opens next in the
/// same panel, and he stays at 1 HP with Wounded 1.
/// </summary>
public partial class ReactionKillSpike
{
    private async Task RunShieldBlockThenFerocity(CombatSetup previous)
    {
        var defender = PrologueCast.BuildPlayer();
        var monkSpec = BulwarkWayfarers.Find(MonkId);
        if (monkSpec == null) return;
        var monk = PresetCharacters.BuildWayfarer(monkSpec, StartLevel);
        monk.TeamId = 2;
        var setup = previous with
        {
            FixedInitiative = true,
            Party = new() { (defender, Vec(HeroTile)) },
            Enemies = new() { (monk, Vec(RatBTile)) },
        };

        var answered = new List<string>();
        var offScreen = new List<string>();
        var damage = new List<string>();
        int hpAfterBlow = -1, woundedAfterBlow = -1;
        bool ready = false, flurried = false, monkDone = false;
        using var turnStart = _hooks.OnTurnStarted(async unit =>
        {
            if (!ReferenceEquals(unit, monk) || flurried || !ready) return;
            flurried = true;
            int crit = TutorialHooks.D20For(monk, defender, DegreeOfSuccess.CriticalSuccess) ?? 20;
            int miss = TutorialHooks.D20For(monk, defender, DegreeOfSuccess.CriticalFailure) ?? 1;
            _hooks.ClearForcedDice();
            _hooks.ForceNextD20(crit, miss);
            await new ClassAction(ClassActions.All.First(s => s.Id == FlurryId)).ExecuteAsync(monk, defender);
            _hooks.ClearForcedDice();
        });

        _scene.StartEncounter(setup);
        var session = _scene.Session!;
        session.EventPresented += evt =>
        {
            if (evt.Type == BattleEventType.DamageDealt && ReferenceEquals(evt.Target, defender))
                damage.Add($"{evt.IntValue} ({evt.Description})");
            if (evt.Type != BattleEventType.TurnEnded || !ReferenceEquals(evt.Source, monk)) return;
            monkDone = true;
            hpAfterBlow = defender.Health.CurrentHP;
            woundedAfterBlow = defender.Conditions.GetConditionValue(ConditionDatabase.Instance.Wounded);
        };
        ulong deadline = Time.GetTicksMsec() + (ulong)(TimeoutSeconds * 1000);
        while (!monkDone && Time.GetTicksMsec() < deadline)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            if (_scene.ReactionPromptOpen)
            {
                answered.Add($"{_scene.ReactionPromptTitle}/{_scene.ReactionPromptAccept}");
                if (!Headless && !_scene.ReactionPromptOnScreen) offScreen.Add(_scene.ReactionPromptTitle);
                _scene.ChooseReaction(true);
                continue;
            }
            if (ready || !session.PlayerTurnActive || !ReferenceEquals(session.CurrentActor, defender)
                || _scene.Controller is not { CanAcceptOrders: true }) continue;
            bool raised = await session.PlayerActions.ExecuteRaiseShield(defender) == ActionExecutionResult.Completed;
            session.Run(() =>
            {
                defender.Features.GrantFeature(new OrcFerocityFeature());
                defender.Actions.GrantBonusReaction(BonusReactionType.ShieldBlock);
                defender.Health.SetCurrentHP(1);
            });
            ready = raised;
            session.RequestEndPlayerTurn();
        }

        GD.Print($"[ReactionKill] ferocity fight: prompts {string.Join(", ", answered)}, damage {string.Join(", ", damage)}, "
            + $"hardness {defender.Equipment?.EquippedShield?.Hardness}, HP after the flurry {hpAfterBlow}, wounded {woundedAfterBlow}");
        Check("ferocity fight: the Player raised his shield at 1 HP and the monk flurried", ready && flurried && monkDone);
        Check($"ferocity fight: Shield Block, then Orc Ferocity on the same blow ({string.Join(", ", answered)})",
            answered.Take(2).SequenceEqual(new[] { "Shield Block?/Block", "Orc Ferocity?/Use" }));
        Check($"ferocity fight: the blow hurt the Player through the block ({string.Join(", ", damage)})", damage.Count > 0);
        Check($"ferocity fight: the Player stayed at 1 HP with Wounded 1 ({hpAfterBlow}, {woundedAfterBlow})",
            hpAfterBlow == 1 && woundedAfterBlow == 1);
        Check($"ferocity fight: each prompt was on screen ({string.Join(", ", offScreen)})", offScreen.Count == 0);
        _scene.EndHostedEncounter();
    }
}
