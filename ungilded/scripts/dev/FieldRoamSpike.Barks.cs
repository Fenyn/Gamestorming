using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Core;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Story;
using Ungilded.Tutorial;
using Ungilded.Tutorial.Encounters;
using EncounterOutcome = Ungilded.Story.EncounterOutcome;

namespace Ungilded.Dev;

/// <summary>
/// The Prologue's free story fights keep the Tutorial's mid-fight lines (plan item 18), played
/// straight through a fresh Prologue runner. Encounter 1: the Friend holds, the rat passes, the
/// Player fights on AI with dice that hit for a little; his first hit that leaves the rat standing
/// plays the Friend's strike line. Encounter 4: everyone passes and the spike deals the blows; the
/// half and quarter lines play with their log rows. Both fights are then won.
/// </summary>
public partial class FieldRoamSpike
{
    /// <summary>Rounds the Player gets to land his first hit in Encounter 1.</summary>
    [Export] public int BarkRounds { get; set; } = 6;

    private readonly List<string> _barkLines = new();

    private async Task CheckPrologueBarks()
    {
        var director = PrologueScene!.Instantiate<PrologueDirector>();
        director.AutoStart = false;
        director.TitleScenePath = "";
        AddChild(director);
        director.Fade.SetOpaque(false);
        if (director.Runner is not PrologueEncounterRunner runner)
        {
            Check("barks: the Prologue uses the real encounter runner", false);
            return;
        }
        Check("barks: the Prologue plays its story fights free", !runner.Scripted);
        director.Dialogue.LineStarted += line => _barkLines.Add(line.Text);
        try
        {
            await StrikeBark(director, runner);
            await ThresholdBarks(director, runner);
        }
        finally
        {
            director.QueueFree();
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
    }

    private async Task StrikeBark(PrologueDirector director, PrologueEncounterRunner runner)
    {
        var line = runner.FriendStrikeLines?.Lines.FirstOrDefault();
        bool shown = false, killed = false;
        var rolls = new List<string>();
        void Held(int _)
        {
            var hooks = runner.Hooks;
            var player = runner.Player!;
            hooks.AutoPass(runner.Friend!, PassLine);
            hooks.AfterStrikeResolved(strike =>
            {
                if (ReferenceEquals(strike.Attacker, player))
                    rolls.Add($"{strike.Degree} d20 {strike.D20} total {strike.Total} vs AC {strike.TargetAc}, {strike.Damage} damage{(strike.Killed ? ", killed" : "")}");
                return Task.CompletedTask;
            });
            var session = runner.Scene!.Session!;
            var rat = session.Team2[0];
            for (int round = 1; round <= PassRounds; round++) hooks.ScriptEnemyTurn(rat, round, new ScriptedTurn().EndTurn());
            runner.Scene.SetAllPlayerAi(true);
            void ForceHit()
            {
                int hit = session.Query(() => TutorialRolls.Strike(player, rat, PF2e.Data.DegreeOfSuccess.Success)) ?? HitD20;
                rolls.Add($"forced d20 {hit} at round {session.RoundNumber}");
                hooks.ForceNextD20(hit, 1, 1);
                hooks.ForceNextDice(1, 1, 1);
            }
            hooks.OnTurnStarted(unit =>
            {
                shown = line != null && _barkLines.Contains(line.Text);
                if (shown && !killed)
                {
                    killed = true;
                    KillFoes(session);
                }
                else if (!shown && ReferenceEquals(unit, player)) ForceHit();
                return Task.CompletedTask;
            });
            // The fight rolls initiative. When the Player wins it, his turn is the held first turn: its turn-start
            // callbacks ran before this one was added, so the hit is forced here while the turn waits.
            if (ReferenceEquals(session.CurrentActor, player)) ForceHit();
        }
        runner.Prepared += Held;
        try { await runner.Prepare(1); }
        finally { runner.Prepared -= Held; }
        var outcome = await PlayAdvancing(director, runner.Run(1));
        runner.Release(1);
        Check($"barks: Encounter 1 in the Prologue plays the Friend's strike line after the Player's first hit (\"{line?.Text}\", {outcome}; {string.Join("; ", rolls)})",
            line != null && _barkLines.Contains(line.Text) && outcome == EncounterOutcome.Victory);
    }

    /// <summary>A d20 that hits a Sewer Rat from the Player's bonus, when the tutorial roll finds none.</summary>
    private const int HitD20 = 12;

    private async Task ThresholdBarks(PrologueDirector director, PrologueEncounterRunner runner)
    {
        int step = 0;
        void Held(int _)
        {
            var hooks = runner.Hooks;
            hooks.AutoPass(runner.Player!, PassLine);
            hooks.AutoPass(runner.Friend!, PassLine);
            var session = runner.Scene!.Session!;
            foreach (var foe in session.Team2)
                for (int round = 1; round <= PassRounds; round++) hooks.ScriptEnemyTurn(foe, round, new ScriptedTurn().EndTurn());
            var tyrant = session.Team2.First(f => f.CreatureStats?.CreatureId == PrologueBestiary.SewerTyrantId);
            hooks.OnTurnStarted(unit =>
            {
                if (unit.TeamId == 1 || director.Dialogue.IsShowing) return Task.CompletedTask;
                int max = tyrant.Health.MaxHP;
                switch (step++)
                {
                    case 0: Wound(session, tyrant, max / 2, unit); break;
                    case 1: Wound(session, tyrant, max / 4, unit); break;
                    case 2: KillFoes(session); break;
                }
                return Task.CompletedTask;
            });
        }
        runner.Prepared += Held;
        try { await runner.Prepare(4); }
        finally { runner.Prepared -= Held; }
        var outcome = await PlayAdvancing(director, runner.Run(4));
        string log = runner.Scene!.LogText;
        runner.Release(4);
        bool half = runner.HalfHpLines?.Lines.All(l => _barkLines.Contains(l.Text)) == true;
        bool quarter = runner.QuarterHpLines?.Lines.All(l => _barkLines.Contains(l.Text)) == true;
        Check($"barks: Encounter 4 in the Prologue plays the half and quarter lines with their log rows (half {half}, quarter {quarter}, {outcome})",
            half && quarter && log.Contains(Encounter4Script.HalfLog) && log.Contains(Encounter4Script.QuarterLog)
            && outcome == EncounterOutcome.Victory);
    }

    /// <summary>Bring <paramref name="target"/> down to <paramref name="hp"/>.</summary>
    private static void Wound(CombatSession session, ICharacter target, int hp, ICharacter source)
        => session.Run(() => target.Health.TakeDamage(new PF2e.Data.DamageResult
        {
            TotalDamage = System.Math.Max(1, target.Health.CurrentHP - hp),
            DamageType = PF2e.Data.DamageType.Piercing,
            Source = source,
        }));

    /// <summary>Await <paramref name="run"/>, reading every line the box shows on the way.</summary>
    private async Task<EncounterOutcome?> PlayAdvancing(PrologueDirector director, Task<EncounterOutcome> run)
    {
        for (float waited = 0; !run.IsCompleted && waited < WaitTimeoutSeconds * 2; waited += (float)GetProcessDeltaTime())
        {
            if (director.Dialogue.IsShowing) director.Dialogue.Advance();
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        Check("barks: the fight ended before the timeout", run.IsCompleted);
        return run.IsCompleted ? run.Result : null;
    }
}
