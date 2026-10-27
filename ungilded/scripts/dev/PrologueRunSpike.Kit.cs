using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Classes;
using PF2e.Equipment;
using Ungilded.Tutorial;

namespace Ungilded.Dev;

/// <summary>
/// The Friend's consumables at each Prepare (house rules 2026-10-23): the daily preparations give 8
/// lesser acid flasks and 6 versatile vials once, nothing refills the flasks per fight, and the
/// Encounter 4 retry starts with what the first attempt started with. The Control flyout is locked
/// in every fight.
/// </summary>
public partial class PrologueRunSpike
{
    private readonly List<(int Index, int Attempt, int Flasks, int Vials, bool ControlLocked)> _kits = new();

    private void NoteKit(int index, int attempt)
    {
        var friend = _runner.Friend;
        if (friend == null) return;
        _kits.Add((index, attempt, friend.Equipment.Consumables.GetCount(AlchemicalItems.AcidFlaskLesserId),
            AlchemistDailyPreparation.GetVersatileVialCount(friend),
            !_runner.Hooks.IsCommandAllowed(TutorialHooks.ControlCommand)));
    }

    private void CheckKit()
    {
        string text = string.Join("; ", _kits.Select(k => $"E{k.Index}.{k.Attempt} flasks {k.Flasks} vials {k.Vials}"));
        GD.Print($"[PrologueRun] Friend's kit at each Prepare: {text}");
        var first = _kits.FirstOrDefault(k => k.Index == 1);
        Check($"the Friend starts the Prologue with 8 lesser acid flasks and 6 versatile vials ({text})",
            first.Index == 1 && first.Flasks == 8 && first.Vials == 6);
        var e3 = _kits.FirstOrDefault(k => k.Index == 3);
        var e4 = _kits.Where(k => k.Index == 4).ToArray();
        Check("the two Encounter 3 flasks are not refilled for Encounter 4",
            e3.Index == 3 && e4.Length > 0 && e4[0].Flasks <= e3.Flasks - 2);
        Check("the Encounter 4 retry starts with the first attempt's kit",
            e4.Length == 2 && e4[0].Flasks == e4[1].Flasks && e4[0].Vials == e4[1].Vials);
        Check("the Control flyout was locked at every Prepare", _kits.Count > 0 && _kits.All(k => k.ControlLocked));
    }
}
