using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Data;
using Ungilded.Data;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

/// <summary>The hero the player makes: a name, a look and a class that can change between trips. The build of the class they have now is with
/// the other heroes' builds in <see cref="FreeplayProgress.Builds"/>, and level, XP and runes are in their <see cref="HeroStanding"/>.</summary>
public sealed class OwnHero
{
    public const string Id = "self";
    public const int NameLength = 12;

    public string Name { get; set; } = "";
    /// <summary>The chosen parts and colors of the sprite, by <see cref="LookPart.Id"/>. A part with no entry has its default.</summary>
    public Dictionary<string, string> Look { get; set; } = new();
    public string Class { get; set; } = "Fighter";
    /// <summary>The player is done with the first setup.</summary>
    public bool Created { get; set; }
    /// <summary>The builds of the classes they had before, by class. Each has the id of the roster hero of that class.</summary>
    public Dictionary<string, FreeplayBuild> Builds { get; set; } = new();
}

/// <summary>What the player's own hero can do that the others can't.</summary>
public static class OwnHeroes
{
    /// <summary>Whom the player walks as: their own hero, or Aldric in a save from before there was one.</summary>
    public static string PlayerId(FreeplayProgress progress) => progress.Own != null ? OwnHero.Id : PresetCharacters.PlayerId;

    /// <summary>The first setup still waits.</summary>
    public static bool Creating(FreeplayProgress progress) => progress is { Run: null, Own.Created: false };

    /// <summary>A class is open once a hero who has it has joined.</summary>
    public static bool IsOpen(FreeplayProgress progress, string cls) => progress.Heroes.Contains(FreeplayRoster.OfClass(cls).Id);

    /// <summary>Bring the player's hero into a save that has none, at Aldric's level and in his place of the party. A trip under way ends first.</summary>
    public static void Join(FreeplayProgress progress)
    {
        if (progress is not { Run: null, Own: null, Home: { } home }) return;
        progress.Own = new();
        FreeplayRoster.Seat(progress.Own);
        progress.Heroes.Add(OwnHero.Id);
        var (aldric, own) = (home.Peek(PresetCharacters.PlayerId), home.Of(OwnHero.Id));
        (own.Level, own.Experience) = (aldric.Level, aldric.Experience);
        int place = progress.Party.IndexOf(PresetCharacters.PlayerId);
        if (place >= 0) progress.Party[place] = OwnHero.Id;
        else if (progress.Party.Count < FreeplayProgress.PartySize) progress.Party.Insert(0, OwnHero.Id);
        else progress.Party[0] = OwnHero.Id;
    }

    /// <summary>A name as it is kept, or null when it can't be one.</summary>
    public static string? CleanName(string text)
        => text.Trim(' ', '-', '\'') is { Length: > 0 and <= OwnHero.NameLength } name && name.All(c => char.IsLetter(c) || c is ' ' or '-' or '\'') ? name : null;

    public static bool SetName(FreeplayProgress progress, string text)
    {
        if (progress is not { Run: null, Own: { } own } || CleanName(text) is not { } name) return false;
        own.Name = name;
        FreeplayRoster.Seat(own);
        return true;
    }

    /// <summary>Change parts of the look. It has no effect on the rules, so it can change at any time.</summary>
    public static bool SetLook(FreeplayProgress progress, IReadOnlyDictionary<string, string> parts)
    {
        if (progress.Own is not { } own) return false;
        foreach (var (part, option) in parts) own.Look[part] = option;
        FreeplayRoster.Seat(own);
        return true;
    }

    /// <summary>The build the hero would have in a class: what they chose in it before, with the gear they wear now where the class can use it.
    /// It has the id of the roster hero of that class.</summary>
    public static FreeplayBuild Preview(FreeplayProgress progress, string cls)
    {
        var role = FreeplayRoster.OfClass(cls);
        var worn = progress.BuildFor(OwnHero.Id);
        int level = progress.LevelOf(OwnHero.Id);
        var next = progress.Own!.Builds.TryGetValue(cls, out var kept) ? kept.Copy() : new FreeplayBuild();
        (next.HeroId, next.Weapon, next.OffHand, next.Armor) = (role.Id, role.Weapon, null, null);
        var hero = PresetCharacters.BuildFreeplay(next, level);
        if (Found(worn) is { } weapon && FreeplayEquipment.Proficient(hero, weapon)) next.Weapon = weapon;
        if (worn.OffHand is { } held && Holds(held) && (GearOwnership.IsFree(next, FreeplayEquipmentSlot.OffHand, held) || !GearOwnership.IsFree(worn, FreeplayEquipmentSlot.OffHand, held))) next.OffHand = held;
        if (worn.Armor is { Length: > 0 } armor && !GearOwnership.IsFree(worn, FreeplayEquipmentSlot.Armor, armor) && FreeplayEquipment.ArmorItem(armor)?.ToArmorDefinition() is { } worth
            && FreeplayEquipment.ArmorProficiency(hero, worth.Category) >= ProficiencyLevel.Trained) next.Armor = armor;
        return FreeplayBuildEdit.Settle(next, level);

        bool Holds(string id) => id == FreeplaySymbols.SelectionId ? cls == "Cleric"
            : id == "" || FreeplayEquipment.IsShieldSelection(id) && !FreeplayEquipment.IsShieldAttachment(id) || FreeplayLights.IsLight(id) || FreeplayEquipment.Proficient(hero, id);
    }

    /// <summary>Change class between trips. The build of the old class is kept, and found gear the new class can't use goes to the stash.</summary>
    public static bool SetClass(FreeplayProgress progress, string cls)
    {
        if (progress is not { Run: null, Own: { } own } || own.Class == cls || !IsOpen(progress, cls)) return false;
        var next = Preview(progress, cls);
        var old = progress.BuildFor(OwnHero.Id).Copy();
        var worn = GearOwnership.Worn(old).ToArray();
        old.HeroId = FreeplayRoster.ClassId(OwnHero.Id);
        own.Builds[own.Class] = old;
        own.Builds.Remove(cls);
        own.Class = cls;
        next.HeroId = OwnHero.Id;
        progress.Builds[OwnHero.Id] = next;
        FreeplayRoster.Seat(own);
        progress.Home?.Change(OwnHero.Id, worn, next);
        return true;
    }

    /// <summary>The weapon in hand when it is not the one the class starts with.</summary>
    private static string? Found(FreeplayBuild worn)
    {
        var role = FreeplayRoster.Find(worn.HeroId);
        return worn.Weapon is not { Length: > 0 } weapon || weapon == role.Weapon || role.Class == "Cleric" && weapon == FreeplayFaith.StarterWeapon(worn) ? null : weapon;
    }
}
