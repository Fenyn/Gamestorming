using System.Threading.Tasks;
using PF2e.Conditions;
using PF2e.Core;

namespace Ungilded.Tutorial.Encounters;

/// <summary>
/// What the heroes get back after a won fight. With <see cref="SafetyNet.HealToFullAfterWin"/> both
/// return to full HP on the board, a hero at 0 HP included, with no check, no time on the clock and
/// no Wounded left. Without it the net's Treat Wounds plays (<see cref="TreatWoundsBeat.AfterWin"/>).
/// </summary>
internal static class WinRecovery
{
    internal static async Task Play(EncounterStage s)
    {
        if (s.Net is not { HealToFullAfterWin: true })
        {
            await TreatWoundsBeat.AfterWin(s);
            return;
        }
        foreach (var (hero, other) in new[] { (s.Player, s.Friend), (s.Friend, s.Player) })
        {
            int before = hero.Health.CurrentHP;
            s.Session.Run(() => Restore(hero));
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
        if (ConditionDatabase.Instance?.Wounded is { } wounded) hero.Conditions?.RemoveCondition(wounded);
    }
}
