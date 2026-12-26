using System.Threading.Tasks;
using PF2e.Conditions;
using PF2e.Core;

namespace Ungilded.Tutorial.Encounters;

/// <summary>
/// What the heroes get back after a won fight. With <see cref="SafetyNet.HealToFullAfterWin"/> both
/// return to full HP on the board, a hero at 0 HP included, with no check, no time on the clock and
/// no Wounded left. With <see cref="SafetyNet.TreatWoundsAfterWin"/> the net's Treat Wounds plays
/// (<see cref="TreatWoundsBeat.AfterWin"/>). With neither, HP stays as the fight left it, and a hero at 0 HP gets up
/// with 1 HP and no Dying or Wounded.
/// </summary>
internal static class WinRecovery
{
    internal static async Task Play(EncounterStage s)
    {
        if (s.Net is { HealToFullAfterWin: false, TreatWoundsAfterWin: true })
        {
            await TreatWoundsBeat.AfterWin(s);
            return;
        }
        bool full = s.Net is { HealToFullAfterWin: true };
        foreach (var (hero, other) in new[] { (s.Player, s.Friend), (s.Friend, s.Player) })
        {
            int before = hero.Health.CurrentHP;
            s.Session.Run(() => { if (full) Restore(hero); else StandUp(hero); });
            s.Scene.SyncConditionMarks();
            int after = hero.Health.CurrentHP;
            if (after == before) continue;
            s.Scene.AppendLog($"{hero.Name} HP {before} → {after}");
            await s.Scene.PresentHeal(other, hero, after - before).WaitAsync(s.Token);
        }
    }

    /// <summary>Full HP. Rising from 0 HP ends Dying and grants Wounded, so Wounded goes last.</summary>
    private static void Restore(ICharacter hero)
    {
        hero.Health.RestoreToFull();
        EndWounded(hero);
    }

    private static void StandUp(ICharacter hero)
    {
        if (ZeroHpWake.Wake(hero)) EndWounded(hero);
    }

    private static void EndWounded(ICharacter hero)
    {
        if (ConditionDatabase.Instance?.Wounded is { } wounded) hero.Conditions?.RemoveCondition(wounded);
    }
}
