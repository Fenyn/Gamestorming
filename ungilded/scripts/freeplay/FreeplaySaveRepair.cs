using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Import;
using PF2e.Spellcasting;
using Ungilded.Data;

namespace Ungilded.Freeplay;

/// <summary>
/// Replaces what a save names and the game no longer has: heroes without a class, creatures, spells, an instinct, a school and
/// gear, and gods. Feats are <see cref="FreeplayPickRepair"/>'s job, which runs after this one.
/// </summary>
public static class FreeplaySaveRepair
{
    /// <summary>What now stands where a dungeon room of an older save holds a removed creature. Each is of the same level or one close to it.</summary>
    private static readonly Dictionary<string, string> StandIns = new()
    {
        ["Ghoul"] = "Ghoul Stalker", ["Ghast"] = "Ghoul Soldier", ["Sea Devil Scout"] = "Sedacthy Scout",
        ["Sea Devil Brute"] = "Sedacthy Marauder", ["Sea Devil Baron"] = "Sedacthy Speaker", ["Troll"] = "Forest Troll",
        ["Troll King"] = "Troll Warleader", ["Centaur"] = "Centaur Herbalist", ["Kapoacinth"] = "Gargoyle",
        ["Shambler"] = "Sargassum Heap", ["Gelatinous Cube"] = "Tomb Jelly", ["Otyugh"] = "Larval Ofalth",
        ["Flesh Golem"] = "Charnel Creation", ["Alchemical Golem"] = "Noxious Needler", ["Clay Golem"] = "Clay Effigy",
        ["Stone Golem"] = "Stone Bulwark", ["Iron Golem"] = "Iron Warden", ["Bloodseeker"] = "Viper", ["Skum"] = "Boggard Warrior",
        ["Bunyip"] = "Brine Shark", ["Rust Monster"] = "Ankhrav", ["Web Lurker"] = "Grothlut", ["Owlbear"] = "Daeodon",
        ["Cloaker"] = "Cyclops", ["Gibbering Mouther"] = "Bogwid", ["Ochre Jelly"] = "Tomb Jelly", ["Ettin"] = "Hobgoblin General",
        ["White Dragon (Young)"] = "Wyvern", ["Black Dragon (Young)"] = "Frost Drake", ["Chuul"] = "Ogre Boss",
        ["Hill Giant"] = "Ogre Boss", ["Salamander"] = "Dullahan", ["Xorn"] = "Phade", ["Tidal Master"] = "Stone Mauler",
        ["Roper"] = "Clay Effigy",
    };

    public static void Repair(FreeplayProgress progress)
    {
        progress.Heroes.RemoveWhere(id => !Plays(id));
        progress.Party.RemoveAll(id => !Plays(id));
        foreach (string id in progress.Heroes.Where(id => !progress.Party.Contains(id)).ToList())
            if (progress.Party.Count < PartySize) progress.Party.Add(id);
        foreach (var build in progress.Builds.Values) Repair(build);

        // A run cannot go on without one of its heroes.
        if (progress.Run?.Party.Any(build => !Plays(build.HeroId)) == true) progress.Run = null;
        if (progress.Run is not { } run) return;
        foreach (var build in run.Party) Repair(build);
        foreach (var draft in run.Drafts.Where(d => d.Options.Any(id => !OpenContent.AllowsFeat(id)))) draft.Options = [];
        foreach (var state in run.Resources.Values) Repair(state);
        foreach (var room in run.Dungeon?.Rooms.Values.ToList() ?? new())
            room.Foes = room.Foes.Select(name => StandIns.GetValueOrDefault(name, name)).ToList();
    }

    private const int PartySize = 4;

    private static bool Plays(string heroId) => FreeplayRoster.All.Any(hero => hero.Id == heroId);

    private static void Repair(FreeplayBuild build)
    {
        if (!Plays(build.HeroId)) return;
        if (!FreeplayInstincts.Available.Contains(build.Instinct)) (build.Instinct, build.InstinctChoice) = ("fury", "");
        if (build.Deity == "nethys") build.Deity = "thessora";
        if (build.Deity != FreeplayFaith.Normalize(build.Deity))
        {
            // The old god's hammer and font choices do not carry over to Aveline.
            (build.Deity, build.Sanctification, build.HealingFontSlots) = ("aveline", null, null);
            if (build.Weapon == "light-hammer") build.Weapon = "";
        }
        build.ElementalEvolutionDamage = null;
        build.MinorMagic = null;
        build.Alignment = null;
        (build.SyncreticDeity, build.SyncreticDomain) = ("", "");
        build.Spells.RemoveAll(pick => !OpenContent.AllowsSpell(pick.SpellId));
        build.Signatures.RemoveAll(pick => !OpenContent.AllowsSpell(pick.SpellId));
        if (build.WizardBook is { } book)
        {
            foreach (var list in new[] { book.Cantrips, book.Spells, book.Learned }) list.RemoveAll(id => !OpenContent.AllowsSpell(id));
            if (!OpenContent.AllowsSpell(book.Split?.SpellId)) book.Split = null;
        }
        if (build.Wizard is { } wizard)
        {
            if (!OpenContent.AllowsSpell(wizard.StaffCantrip)) wizard.StaffCantrip = null;
            if (!OpenContent.AllowsSpell(wizard.StaffSpell)) wizard.StaffSpell = null;
        }
        if (GameDataLoader.Equipment.Count == 0) return;
        string starter = FreeplayRoster.Find(build.HeroId).Weapon;
        if (build.Weapon != "" && build.Weapon != starter && GameDataLoader.FindEquipment(build.Weapon) == null) build.Weapon = starter;
        if (!string.IsNullOrEmpty(build.Armor) && FreeplayEquipment.ArmorItem(build.Armor) == null && GameDataLoader.FindEquipment(build.Armor) == null)
            build.Armor = null;
        if (!string.IsNullOrEmpty(build.OffHand) && !FreeplayEquipment.IsShieldSelection(build.OffHand) && !FreeplayLights.IsLight(build.OffHand)
            && GameDataLoader.FindEquipment(build.OffHand) == null) build.OffHand = null;
    }

    private static void Repair(FreeplayResources state)
    {
        if (state.Weapons != null) state.Weapons.Decks = [];
        if (state.Spells == null) return;
        for (int i = 0; i < state.Spells.Length; i++)
            state.Spells[i].SpellIds = state.Spells[i].SpellIds?.Where(OpenContent.AllowsSpell).ToArray();
    }
}
