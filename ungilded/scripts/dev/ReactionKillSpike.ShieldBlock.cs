using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.CharacterComponents;
using PF2e.Core;
using PF2e.Actions;
using PF2e.Data;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Presets;
using Ungilded.Rules;
using Ungilded.Tutorial;

namespace Ungilded.Dev;

/// <summary>
/// The third fight: the Prologue Player raises his shield, and an enemy monk's Flurry of Blows hits
/// him. Flurry strikes come from the game's class action, not a turn executor, so this checks that
/// Shield Block (attack-roll damage only) is still offered for them and blocks the damage.
/// </summary>
public partial class ReactionKillSpike
{
    private const string FlurryId = "flurry-of-blows";
    private const string MonkId = "josen";

    private async Task RunFlurryShieldBlock(CombatSetup previous)
    {
        var defender = PrologueCast.BuildPlayer();
        var monkSpec = BulwarkWayfarers.Find(MonkId);
        Check("the monk preset exists", monkSpec != null);
        if (monkSpec == null) return;
        var monk = PresetCharacters.BuildWayfarer(monkSpec, StartLevel);
        monk.TeamId = 2;
        var setup = previous with
        {
            FixedInitiative = true,
            Party = new() { (defender, Vec(HeroTile)) },
            Enemies = new() { (monk, Vec(RatBTile)) },
        };

        int blocks = 0, prompts = 0, hits = 0;
        bool raised = false, flurried = false, monkDone = false;
        void Blocked(ICharacter c, int _) { if (ReferenceEquals(c, defender)) blocks++; }
        EncounterEvents? shieldEvents = null;
        using var turnStart = _hooks.OnTurnStarted(async unit =>
        {
            if (!ReferenceEquals(unit, monk) || flurried) return;
            flurried = true;
            int d20 = TutorialHooks.D20For(monk, defender, DegreeOfSuccess.Success) ?? 15;
            _hooks.ClearForcedDice();
            _hooks.ForceNextD20(d20, d20);
            await new ClassAction(ClassActions.All.First(s => s.Id == FlurryId)).ExecuteAsync(monk, defender);
            _hooks.ClearForcedDice();
        });
        try
        {
            _scene.StartEncounter(setup);
            var session = _scene.Session!;
            shieldEvents = session.Runtime!.Events;
            shieldEvents.ShieldBlocked += Blocked;
            session.EventPresented += evt =>
            {
                if (evt.Type == BattleEventType.DamageDealt && ReferenceEquals(evt.Target, defender)) hits++;
                if (evt.Type == BattleEventType.TurnEnded && ReferenceEquals(evt.Source, monk)) monkDone = true;
            };
            ulong deadline = Time.GetTicksMsec() + (ulong)(TimeoutSeconds * 1000);
            while (!monkDone && Time.GetTicksMsec() < deadline)
            {
                await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
                if (_scene.ReactionPromptOpen)
                {
                    if (ReferenceEquals(session.CurrentActor, monk)) prompts++;
                    _scene.ChooseReaction(true);
                    continue;
                }
                if (!session.PlayerTurnActive || !ReferenceEquals(session.CurrentActor, defender)
                    || _scene.Controller is not { CanAcceptOrders: true }) continue;
                if (!raised) raised = await session.PlayerActions.ExecuteRaiseShield(defender) == ActionExecutionResult.Completed;
                session.RequestEndPlayerTurn();
            }
        }
        finally { if (shieldEvents != null) shieldEvents.ShieldBlocked -= Blocked; }

        GD.Print($"[ReactionKill] flurry fight: raised {raised}, flurry {flurried}, prompts {prompts} frames, blocks {blocks}, hits {hits}");
        Check("flurry fight: the Player raised his shield and the monk flurried", raised && flurried && monkDone);
        Check($"flurry fight: a Shield Block prompt opened for a Flurry of Blows hit and blocked it ({prompts} frames, {blocks} blocks)",
            prompts > 0 && blocks > 0);
        _scene.EndHostedEncounter();
    }
}
