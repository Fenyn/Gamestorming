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

    /// <param name="log">Takes a line for each hero, weapon, armor or item that was replaced or dropped.</param>
    /// <exception cref="InvalidOperationException">A trip from home has a hero the game no longer has. The home ends that trip and takes in its finds.</exception>
    public static void Repair(FreeplayProgress progress, Action<string>? log = null)
    {
        foreach (string id in progress.Heroes.Where(id => !Plays(id)).ToList())
        {
            progress.Heroes.Remove(id);
            log?.Invoke($"the hero '{id}' is unknown and has left the roster");
        }
        foreach (var hero in FreeplayRoster.All.Where(hero => hero.Starter))
            if (progress.Heroes.Count < PartySize) progress.Heroes.Add(hero.Id);
        var seated = new HashSet<string>();
        progress.Party.RemoveAll(id => !progress.Heroes.Contains(id) || !seated.Add(id) || seated.Count > PartySize);
        foreach (string id in progress.Heroes.Where(id => !progress.Party.Contains(id)).ToList())
            if (progress.Party.Count < PartySize) progress.Party.Add(id);
        foreach (string id in progress.Commitments.Keys.Where(id => !Plays(id)).ToList()) progress.Commitments.Remove(id);
        foreach (var build in progress.KeptBuilds) Repair(build, log);
        FreeplayGearRepair.Repair(progress, log);

        // A run cannot go on without one of its heroes.
        if (progress.Run?.Party.FirstOrDefault(build => !Plays(build.HeroId)) is { } gone)
        {
            if (progress.Home != null) throw new InvalidOperationException($"The hero '{gone.HeroId}' of the trip is unknown.");
            progress.Run = null;
            log?.Invoke($"the run has ended, because its hero '{gone.HeroId}' is unknown");
        }
        if (progress.Run is not { } run) return;
        foreach (var build in run.Party) Repair(build, log);
        foreach (var draft in run.Drafts.Where(d => d.Options.Any(id => !FreeplayOptions.All.Any(option => option.Id == id)))) draft.Options = [];
        foreach (var state in run.Resources.Values) Repair(state);
        foreach (var room in run.Dungeon?.Rooms.Values.ToList() ?? new())
            room.Foes = room.Foes.Select(name => StandIns.GetValueOrDefault(name, name)).ToList();
    }

    /// <summary>Give each hero whose saved choices the game can't build the build they start with. Level, XP and found gear stay.</summary>
    /// <returns>A line for each hero that was reset.</returns>
    public static IReadOnlyList<string> ResetBroken(FreeplayProgress progress)
    {
        var resets = new List<string>();
        foreach (var standing in progress.Home?.Heroes.Values.ToList() ?? []) standing.Level = Math.Max(1, standing.Level);
        foreach (string id in progress.Heroes)
            try
            {
                Presets.PresetCharacters.BuildFreeplay(progress.PreviewBuild(id), progress.LevelOf(id));
            }
            catch (Exception e)
            {
                progress.Builds.Remove(id);
                progress.Commitments.Remove(id);
                resets.Add($"{id} has the starting build again, because the saved one cannot be built: {e}");
            }
        return resets;
    }

    private const int PartySize = 4;

    private static bool Plays(string heroId) => FreeplayRoster.Has(heroId);

    /// <summary>Give the roster the player's own hero, in a class the game has.</summary>
    public static void SeatOwn(FreeplayProgress progress)
    {
        if (progress.Own is { } own)
        {
            bool Real(string cls) => FreeplayRoster.All.Any(hero => hero.Class == cls);
            if (!Real(own.Class)) own.Class = new OwnHero().Class;
            foreach (string cls in own.Builds.Keys.Where(cls => !Real(cls)).ToList()) own.Builds.Remove(cls);
        }
        FreeplayRoster.Seat(progress.Own);
    }

    private static void Repair(FreeplayBuild build, Action<string>? log)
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
        build.Spells.RemoveAll(pick => !FreeplaySpellbook.Exists(pick.SpellId));
        build.Signatures.RemoveAll(pick => !FreeplaySpellbook.Exists(pick.SpellId));
        if (build.WizardBook is { } book)
        {
            foreach (var list in new[] { book.Cantrips, book.Spells, book.Learned }) list.RemoveAll(id => !FreeplaySpellbook.Exists(id));
            if (!FreeplaySpellbook.Exists(book.Split?.SpellId)) book.Split = null;
        }
        if (build.Wizard is { } wizard)
        {
            if (!FreeplaySpellbook.Exists(wizard.StaffCantrip)) wizard.StaffCantrip = null;
            if (!FreeplaySpellbook.Exists(wizard.StaffSpell)) wizard.StaffSpell = null;
        }
        if (GameDataLoader.Equipment.Count == 0) return;
        string starter = FreeplayRoster.Find(build.HeroId).Weapon;
        if (build.Weapon != "" && build.Weapon != starter && GameDataLoader.FindEquipment(build.Weapon) == null)
        {
            log?.Invoke($"{build.HeroId}: the weapon '{build.Weapon}' is unknown, so it is '{starter}' again");
            build.Weapon = starter;
        }
        if (!string.IsNullOrEmpty(build.Armor) && GameDataLoader.FindEquipment(build.Armor) is { } worn && FreeplayEquipment.IsBarding(worn))
        {
            log?.Invoke($"{build.HeroId}: '{build.Armor}' is armor for a mount, so the starting armor is back");
            build.Armor = null;
        }
        if (!string.IsNullOrEmpty(build.Armor) && FreeplayEquipment.ArmorItem(build.Armor) == null && GameDataLoader.FindEquipment(build.Armor) == null)
        {
            log?.Invoke($"{build.HeroId}: the armor '{build.Armor}' is unknown and was taken off");
            build.Armor = null;
        }
        if (!string.IsNullOrEmpty(build.OffHand) && !FreeplayEquipment.IsShieldSelection(build.OffHand) && !FreeplayLights.IsLight(build.OffHand)
            && GameDataLoader.FindEquipment(build.OffHand) == null)
        {
            log?.Invoke($"{build.HeroId}: the off-hand item '{build.OffHand}' is unknown and was put away");
            build.OffHand = null;
        }
    }

    private static void Repair(FreeplayResources state)
    {
        if (state.Spells == null) return;
        for (int i = 0; i < state.Spells.Length; i++)
            state.Spells[i].SpellIds = state.Spells[i].SpellIds?.Where(FreeplaySpellbook.Exists).ToArray();
    }
}
