using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Conditions;
using PF2e.Data;
using PF2e.Spellcasting.Catalog;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;
using Ungilded.Freeplay;
using Ungilded.Fx;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

public partial class SpellVfxRange
{
    private readonly List<PF2eCharacter> _casters = new();
    private static PF2e.Actions.SpellCastAction RangeSpell(string id)
        => PresetSpells.Get(id) ?? SpellCatalog.Create(id);

    private CombatSetup BuildSetup(DataManager data, string first = "fenwick")
    {
        _casters.Clear();
        foreach (string id in new[] { "fenwick", "tharr", "flick", "grub" }.OrderBy(id => id == first ? 0 : 1))
        {
            var build = new FreeplayBuild { HeroId = id };
            if (id == "flick")
            {
                build.Bloodline = Option("element") == null ? "aberrant" : "elemental";
                build.BloodlineChoice = FreeplayBloodlines.Choice(build.Bloodline, Option("element"));
            }
            int level = AutoMode || CoverageGroup(Godot.OS.GetCmdlineUserArgs()) == "ranked"
                || Godot.OS.GetCmdlineUserArgs().Contains("--hd-vfx-test") && !Flag("low") ? 6 : 1;
            var hero = PresetCharacters.BuildFreeplay(build, level);
            var casting = hero.Spellcasting!;
            // This development range lends a broad repertoire. Actual costs and defenses still resolve normally.
            foreach (var source in casting.Sources) source.CastingType = SpellcastingType.Spontaneous;
            casting.Cantrips.Clear(); casting.LeveledSpells.Clear();
            foreach (string spellId in Hd ? SpellVfxCatalog.SpellIds.Union(HdCases.Where(test => !test.Ability).Select(test => test.Id)) : SpellVfxCatalog.SpellIds)
            {
                // The engine picks its own spell, so an --ai run knows only the tested ones.
                if (_aiSpell != null && spellId != _aiSpell) continue;
                var spell = RangeSpell(spellId);
                bool lent = Hd && CaptureFilter(Godot.OS.GetCmdlineUserArgs())?.Split(',').Contains(spellId) == true;
                if (!lent && !spell.Spell.Traditions.Contains(casting.PrimaryTradition)) continue;
                if (!spell.Spell.IsCantrip && spell.Spell.SpellLevel > (level + 1) / 2) continue;
                if (spell.Spell.IsCantrip) casting.Cantrips.Add(spell);
                else { casting.LearnSpell(spell); casting.LeveledSpells.Add(spell); }
            }
            casting.IncrementMaxFocusPoints(1);
            casting.RefillSlots();
            hero.Health.SetCurrentHP(Math.Max(1, hero.Health.MaxHP / 2));
            // Area-spell captures must not end the encounter before the effect has dissipated.
            hero.Health.GrantTempHP(1000);
            _casters.Add(hero);
        }
        var setup = new CombatSetup { GridWidth = 14, GridHeight = 11, FixedInitiative = !Flag("rolled"),
            AmbientLight = LightLevel.BrightLight, RngSeed = 8081, BiomeId = "sewer" };
        for (int index = 0; index < _casters.Count; index++)
            setup.Party.Add((_casters[index], AutoMode
                ? new[] { new PF2eVec(4, 4), new PF2eVec(4, 5), new PF2eVec(3, 5), new PF2eVec(3, 4) }[index]
                : Godot.OS.GetCmdlineUserArgs().Any(arg => arg is "--rank1-vfx-test" or "--layered-vfx-test" or "--occlusion-vfx-test")
                ? new PF2eVec(index == 0 ? 4 : 3 + index, index == 0 ? 4 : 5) : new PF2eVec(3 + index, 4)));
        if (AbilityHero(first) is { } guest)
        {
            guest.Health.GrantTempHP(1000);
            setup.Party.Insert(0, (guest, new PF2eVec(4, 5)));
        }
        string? cast = AutoMode ? SelectedSpell?.SpellId : Hd ? CaptureFilter(Godot.OS.GetCmdlineUserArgs()) : null;
        var firstKind = cast == "vitality-lash" ? EncounterTables.SkeletonGuard : cast == "goblin-pox" ? EncounterTables.KoboldWarrior : EncounterTables.GoblinWarrior;
        var firstDummy = CreatureFactory.Create(data.ResolveCreature(firstKind)!, teamId: 2);
        var secondDummy = CreatureFactory.Create(data.ResolveCreature(EncounterTables.KoboldWarrior)!, teamId: 2);
        if (firstDummy != null) setup.Enemies.Add((firstDummy, new PF2eVec(AutoMode ? 5 : 7, 4)));
        if (secondDummy != null) setup.Enemies.Add((secondDummy,
            AutoMode ? new PF2eVec(7, 4) : Godot.OS.GetCmdlineUserArgs().Contains("--line") ? new PF2eVec(9, 4) : new PF2eVec(8, 5)));
        if (Hd) SpreadForHd(setup);
        foreach (var (dummy, _) in setup.Enemies)
        {
            dummy.Health.GrantTempHP(1000);
            dummy.Conditions.AddCondition(ConditionDatabase.Instance.GetCondition(Condition.Stunned), 999);
        }
        if (Hd && Option("monster") is { } monster) PlaceMonster(setup, data, monster);
        return setup;
    }

    private void Refill()
    {
        if (_combat?.Session?.Runtime is not { } runtime || _combat.Controller?.Busy == true) return;
        using var entered = runtime.Enter();
        foreach (var caster in _casters)
        {
            caster.Actions.RefillActions();
            caster.Spellcasting?.RefillSlots();
            caster.Health.SetCurrentHP(Math.Max(1, caster.Health.MaxHP / 2));
        }
        Status.Text = "Party refilled";
        _combat.Controller?.RefreshState();
    }
}
