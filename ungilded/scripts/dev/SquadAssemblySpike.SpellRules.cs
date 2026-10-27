using System.Linq;
using Ungilded.Data;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private void CheckSpellSlotRules()
    {
        var build = new FreeplayBuild { HeroId = "fenwick" };
        var wizard = PresetCharacters.BuildFreeplay(build, 3);
        var initial = FreeplaySpellbook.Assigned(wizard, 1);
        string current = FreeplaySpellbook.BaseId(initial[0]);
        Check("same spell is a no-op without a serialized pick", !FreeplaySpellbook.Assign(build, wizard, 1, 0, current) && build.Spells.Count == 0);
        Check("rank pool contains each current preparation", initial.All(s => FreeplaySpellbook.Pool(wizard, 1).Any(p => p.SpellId == FreeplaySpellbook.BaseId(s))));
        Check("rank pool contains legal choices from every target", Enumerable.Range(0, initial.Count)
            .SelectMany(slot => FreeplaySpellbook.Eligible(wizard, 1, slot)).All(s => FreeplaySpellbook.Pool(wizard, 1).Any(p => p.SpellId == s.SpellId)));
        var curriculum = wizard.Spellcasting.SchoolSlotSchool;
        var duplicate = Enumerable.Range(0, initial.Count).SelectMany(slot => initial.Where((_, i) => i != slot)
            .Select(s => (Slot: slot, Id: FreeplaySpellbook.BaseId(s)))).First(p => FreeplaySpellbook.CanAssign(wizard, 1, p.Slot, p.Id));
        Check("prepared leveled spells can repeat", FreeplaySpellbook.Assign(build, wizard, 1, duplicate.Slot, duplicate.Id));
        wizard = PresetCharacters.BuildFreeplay(build, 3);
        var prepared = FreeplaySpellbook.Assigned(wizard, 1);
        Check("duplicate preparation reaches reconstruction", prepared.Select(FreeplaySpellbook.BaseId).Distinct().Count() < prepared.Count);
        Check("curriculum minimum survives replacement", curriculum == null || prepared.Count(s => !wizard.Spellcasting.SchoolSlotSchool!.IsCurriculumSpell(s))
            <= wizard.Spellcasting.GetMaxSlots(1) - wizard.Spellcasting.GetSchoolBonusSlots(1));
        var snapshot = build.Spells.ToArray();
        Check("replaying the current replacement changes no picks", !FreeplaySpellbook.Assign(build, wizard, 1, duplicate.Slot, duplicate.Id) && snapshot.SequenceEqual(build.Spells));
        var focus = wizard.Spellcasting.LeveledSpells.First(s => s.Spell.IsFocusSpell);
        foreach (var invalid in new[] { (-1, 0, current), (9, 0, current), (1, -1, current), (1, prepared.Count, current),
                     (1, 0, "missing-spell"), (1, 0, PresetSpells.HealId), (1, 0, PresetSpells.FireballId), (1, 0, focus.SpellId) })
            Check($"invalid spell target {invalid} changes no picks", !FreeplaySpellbook.Assign(build, wizard, invalid.Item1, invalid.Item2, invalid.Item3)
                && snapshot.SequenceEqual(build.Spells));
        Check("absent rank exposes no synthetic slots or choices", FreeplaySpellbook.Assigned(wizard, 9).Count == 0 && FreeplaySpellbook.Pool(wizard, 9).Count == 0);
        Check("hero mismatch cannot write another build", !FreeplaySpellbook.Assign(new FreeplayBuild { HeroId = "flick" }, wizard, 1, 0,
            FreeplaySpellbook.Pool(wizard, 1).First(s => FreeplaySpellbook.CanAssign(wizard, 1, 0, s.SpellId)).SpellId));
        foreach (string heroId in new[] { "fenwick", "flick" })
        {
            var casterBuild = new FreeplayBuild { HeroId = heroId };
            var caster = PresetCharacters.BuildFreeplay(casterBuild, 3);
            foreach (int rank in heroId == "flick" ? new[] { 0, 1, 2 } : new[] { 0 })
            {
                var assigned = FreeplaySpellbook.Assigned(caster, rank);
                string other = FreeplaySpellbook.BaseId(assigned[1]);
                Check($"{heroId} rank {rank} cannot duplicate another slot", !FreeplaySpellbook.CanAssign(caster, rank, 0, other)
                    && !FreeplaySpellbook.Assign(casterBuild, caster, rank, 0, other) && casterBuild.Spells.Count == 0);
                Check($"{heroId} rank {rank} pool keeps other assigned spells inspectable", FreeplaySpellbook.Pool(caster, rank).Any(s => s.SpellId == other));
            }
        }
    }
}
