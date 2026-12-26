using System;
using System.Threading.Tasks;
using PF2e.Data;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Story;
using EncounterOutcome = Ungilded.Story.EncounterOutcome;

namespace Ungilded.Tutorial.Encounters;

/// <summary>An unscripted fight: initiative is rolled, the heroes are the player's, the enemies
/// keep their AI, and the first result ends it. Roamer fights and the Prologue's story boards when
/// the runner is not <see cref="PrologueEncounterRunner.Scripted"/>. The story boards keep the lines
/// the taught fights play mid-fight: Encounter 1's Friend line after the Player's first Strike that
/// hits the rat and leaves it standing, and Encounter 4's threshold lines (<see cref="TyrantBarks"/>).
/// Encounters 1 and 2 show the light tips of <see cref="FightTips"/>.
/// Encounter 4 keeps its victory and closing lines, which are the story's end rather than teaching.</summary>
internal sealed class FreeFightScript : EncounterScript
{
    /// <summary>The encounter whose first hit plays the Friend's line.</summary>
    private const int FirstEncounter = 1;

    /// <summary>The encounter whose win plays the victory and closing lines.</summary>
    private const int LastEncounter = 4;

    private readonly Func<string, bool> _claimTip;
    private bool _strikeLinePlayed;

    /// <param name="claimTip">True the first time a tip id is asked for in a run.</param>
    public FreeFightScript(Func<string, bool> claimTip) => _claimTip = claimTip;

    public override CombatSetup Configure(CombatSetup setup) => setup with { NoRecallKnowledge = true };

    public override bool LocksControl => false;

    /// <summary>After the last encounter the heroes recover after the closing lines.</summary>
    protected override bool TreatsWoundsItself => S.Index == LastEncounter;

    protected override void OnArm()
    {
        if (S.Index == FirstEncounter) S.Hooks.AfterStrikeResolved(StrikeLine);
        if (S.Index == LastEncounter) TyrantBarks.Arm(S);
        FightTips.Arm(S, _claimTip);
    }

    public override async Task<EncounterOutcome> Play()
    {
        var outcome = await Outcome();
        if (outcome == EncounterOutcome.Victory && S.Index == LastEncounter)
        {
            await S.Say(S.Lines.Victory);
            await S.Say(S.Lines.Closing);
            await WinRecovery.Play(S);
        }
        return outcome;
    }

    /// <summary>The Friend's line once, after the Player's first Strike that hits the rat and leaves
    /// it standing. Combat holds until the line is read, as in the taught fight.</summary>
    private async Task StrikeLine(StrikeInfo strike)
    {
        if (_strikeLinePlayed || !ReferenceEquals(strike.Attacker, S.Player) || strike.Killed
            || strike.Degree < DegreeOfSuccess.Success || !ReferenceEquals(strike.Target, S.Enemy(PrologueMaps.RatAnchor))) return;
        _strikeLinePlayed = true;
        await S.Say(S.Lines.FriendStrike);
    }
}
