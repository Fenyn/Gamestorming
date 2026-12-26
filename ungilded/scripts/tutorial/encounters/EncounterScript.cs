using System.Threading.Tasks;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Story;

namespace Ungilded.Tutorial.Encounters;

/// <summary>
/// One Prologue encounter as spec section 3 scripts it. <see cref="Configure"/> adjusts the setup,
/// <see cref="Arm"/> registers the hooks before the fight starts, and <see cref="Play"/> runs the
/// steps on the held turns until the result is known.
/// </summary>
internal abstract class EncounterScript
{
    protected EncounterStage S { get; private set; } = null!;

    /// <summary>Scripted fights run in setup order (party, then enemies).</summary>
    public virtual CombatSetup Configure(CombatSetup setup) => setup with { FixedInitiative = true };

    /// <summary>True ends a hero's turn at 0 actions. Encounter 1 keeps it open to teach End Turn.</summary>
    public virtual bool AutoEndTurn => true;

    /// <summary>True keeps the heroes off autobattle and automatic reactions
    /// (<see cref="TutorialHooks.ControlLocked"/>): the taught steps wait for the player's own orders.</summary>
    public virtual bool LocksControl => true;

    /// <summary>False leaves a hero who drops where they fall: no rescue by the other one.</summary>
    public virtual bool Rescues => true;

    /// <summary>Where a fight that the story goes on from left everyone, or null.</summary>
    public WaveFightEnd? End { get; protected set; }

    /// <summary>The fight is off the board and its runtime is gone.</summary>
    public virtual void OnReleased() { }

    public void Arm(EncounterStage stage)
    {
        S = stage;
        OnArm();
    }

    protected virtual void OnArm() { }

    public abstract Task<EncounterOutcome> Play();

    /// <summary>True when the script plays its own Treat Wounds beat after a win, or the
    /// recovery (<see cref="WinRecovery"/>) at a later point, so <see cref="Outcome"/> does not run it.</summary>
    protected virtual bool TreatsWoundsItself => false;

    /// <summary>Wait for the result once the scripted steps are done. A win shows the short Victory
    /// banner once the death dust is gone, then plays the recovery (<see cref="WinRecovery"/>) on the board,
    /// before anything the script plays after it.</summary>
    protected async Task<EncounterOutcome> Outcome()
    {
        S.Unlock();
        S.LetTurnsRun();
        await S.WaitResult();
        if (!S.Won) return EncounterOutcome.Defeat;
        await S.CelebrateWin();
        if (!TreatsWoundsItself) await WinRecovery.Play(S);
        return EncounterOutcome.Victory;
    }

    /// <summary>Hand every turn left to <paramref name="turn"/> until the encounter ends. The handler
    /// releases the gate.</summary>
    protected async Task RunTurns(System.Func<TurnGate, Task> turn)
    {
        while (await S.NextTurn() is { } gate)
            await turn(gate);
    }
}
