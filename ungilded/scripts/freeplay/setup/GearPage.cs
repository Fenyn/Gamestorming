using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Data;
using PF2e.Import;
using Ungilded.Content;
using Ungilded.Data;
using Ungilded.Presets;
using Ungilded.UI;

namespace Ungilded.Freeplay.Setup;

/// <summary>What the hero carries out of camp. Gear stays free to change.</summary>
public static class GearPage
{
    private const string Both = "Two hands", Free = "Free hand", NoLight = "None", NoArmor = "Robes";

    public static IReadOnlyList<SetupSlotGroup> Groups(SetupState state)
    {
        var hero = state.Hero;
        string id = state.HeroId, weapon = state.Standing.Weapon(id), armor = state.Standing.Armor(id), held = state.Standing.OffHand(id);
        bool both = hero.Equipment.MainHandWeapon?.Hands == HandRequirement.TwoHands, light = FreeplayLights.IsLight(held);
        var slots = new List<SetupSlot>
        {
            Slot("weapon", "Weapon", WeaponName(weapon), weapon, FreeplayEquipmentSlot.Weapon, _ => true, (b, choice) => b.Weapon = choice),
            Slot("off-hand", "Off hand", both ? Both : light ? Free : OffHandName(held), light ? "" : held, FreeplayEquipmentSlot.OffHand,
                choice => !FreeplayLights.IsLight(choice), (b, choice) => b.OffHand = choice, both),
            Slot("armor", "Armor", ArmorName(armor), armor, FreeplayEquipmentSlot.Armor, _ => true, (b, choice) => b.Armor = choice),
            Slot("light", "Light", both ? Both : light ? FreeplayLights.Name(held) : NoLight, light ? held : "", FreeplayEquipmentSlot.OffHand,
                choice => choice == "" || FreeplayLights.IsLight(choice), (b, choice) => b.OffHand = choice, both),
        };
        if (FreeplayEmblazon.HasFeat(hero)) slots.Add(Armament(state, hero));
        return [new("Gear", slots)];

        OptionSlot Slot(string key, string title, string value, string chosen, FreeplayEquipmentSlot place, Func<string, bool> shown,
            Action<FreeplayBuild, string> put, bool taken = false)
        {
            var choices = new Lazy<FreeplayEquipmentChoice[]>(() => FreeplayEquipmentChoices.For(state.Roster, place, hero, state.Progress).Where(c => shown(c.Id)).ToArray());
            FreeplayBuild With(string choice) { var next = state.Build; put(next, choice); return next; }
            string Name(FreeplayEquipmentChoice choice) => choice.Id != "" ? choice.Name : key switch { "armor" => NoArmor, "light" => NoLight, _ => Free };
            return new(state, key, title)
            {
                Lead = title, Value = value, Icon = value is Both or Free or NoLight ? null : state.ItemIcon(chosen), Dim = taken, Chosen = chosen, With = With,
                Options = () =>
                {
                    var rows = choices.Value.ToLookup(c => !c.Starter && !c.Access.Owned ? 2 : c.Missing.Count > 0 ? 1 : 0);
                    return new[] { ("", 0), ("Requirement not met", 1), (state.Progress.Home?.Store != null ? "Not owned" : "Not found", 2) }.Where(s => rows[s.Item2].Any())
                        .Select(s => new SetupSection(s.Item1, rows[s.Item2].Select(c => new SetupItem(c.Id, Name(c))
                        {
                            Icon = c.Id == "" ? null : state.ItemIcon(c.Id), Face = User(state, place, c.Id), Tone = s.Item2 == 0 ? SetupTone.Plain : SetupTone.Dim,
                            Ticked = c.Id == chosen && !taken ? true : null, NoteTone = SetupTone.Dim,
                            Note = s.Item2 switch { 1 => c.Missing[0], 2 => Source(state, c.Id), _ => c.Starter ? "" : Stored(state, c.Id) },
                        }).ToArray())).ToArray();
                },
                Describe = choice =>
                {
                    var option = choices.Value.First(c => c.Id == choice);
                    bool same = choice == chosen && !taken;
                    return new(Name(option), "")
                    {
                        Tags = Traits(choice), Action = same ? "Equipped" : "Equip", Enabled = !same && option.CanEquip,
                        Requirements = option.Missing.Select(missing => new FreeplayRequirement(missing, false)).ToArray(),
                        Facts = option.Missing.Count > 0 && !same ? [] : Facts(hero, same ? hero : state.With(With(choice))),
                    };
                },
            };
        }
    }

    private const string Found = "Treasure or boss", Planned = "Blueprint";

    private static string Source(SetupState state, string id) => state.Progress.Home?.Store == null ? Found : state.Progress.KnowsBlueprint(id) ? Planned : "";

    private static string Stored(SetupState state, string id) => state.Progress.Home?.Store?.CountOf(id) is > 1 and var count ? $"x{count}" : "";

    public static string WeaponName(string id) => RosterFeats.Name(id);
    public static string ArmorName(string id) => id == "" ? NoArmor : RosterFeats.Name(id);
    public static string OffHandName(string id) => FreeplayEquipment.OffHandName(id);

    private static string Traits(string id) => GameDataLoader.FindEquipment(id)?.Traits is { } traits
        ? string.Join(", ", traits.Select(trait => RosterFeats.Name(trait))) : "";

    /// <summary>The face of a party member other than this hero who uses the item.</summary>
    private static Godot.Texture2D? User(SetupState state, FreeplayEquipmentSlot place, string item)
    {
        if (item == "") return null;
        string? user = state.Progress.Party.Where(id => id != state.HeroId).FirstOrDefault(id => item == place switch
        {
            FreeplayEquipmentSlot.Weapon => state.Standing.Weapon(id), FreeplayEquipmentSlot.Armor => state.Standing.Armor(id), _ => state.Standing.OffHand(id),
        });
        return user == null ? null : HeroPortraits.Face(user);
    }

    private static IReadOnlyList<SetupFact> Facts(PF2eCharacter was, PF2eCharacter now)
    {
        var (a, b) = (GearReading.Of(was), GearReading.Of(now));
        string Range(PF2eCharacter hero) => FieldGear.Striking(hero).WeaponDef is not { } weapon ? "" : weapon.RangeFeet > 0 ? $"{weapon.RangeFeet} ft"
            : weapon.ThrownRangeFeet > 0 ? $"Thrown {weapon.ThrownRangeFeet} ft" : weapon.HasTrait(TraitIds.Reach) ? "10 ft" : "5 ft";
        string before = Range(was), after = Range(now);
        var facts = new List<SetupFact>
        {
            SetupText.Fact("Attack", a.Attack, b.Attack, SetupText.Signed), new("Damage", a.Damage, b.Damage, b.Average.CompareTo(a.Average)),
            new("Range", before, after), SetupText.Fact("AC", a.Ac, b.Ac),
        };
        facts.AddRange(GearReading.Changes(a, b, GearSlot.Shield).Where(c => facts.All(f => f.Label != c.Label) && c.Label != "Weapon")
            .Select(c => new SetupFact(c.Label, c.Was, c.Now, c.Better == null ? 0 : c.Better.Value ? 1 : -1)));
        return facts;
    }

    /// <summary>The item Emblazon Armament marks when the run starts.</summary>
    private static OptionSlot Armament(SetupState state, PF2eCharacter hero)
    {
        var choices = FreeplayEmblazon.Choices(hero).ToArray();
        string chosen = choices.Any(c => c.Slot == state.Build.Emblazon) ? state.Build.Emblazon : "";
        string Name(string slot) => FreeplayEmblazon.Item(hero, slot)?.ItemName ?? NoLight;
        return new(state, "armament", "Armament")
        {
            Lead = "Armament", Value = Name(chosen), Chosen = chosen,
            Options = () => [new("", choices.Select(c => c.Slot).Prepend("").Select(slot => new SetupItem(slot, Name(slot)) { Ticked = slot == chosen ? true : null }).ToArray())],
            Describe = slot => new(Name(slot), slot == "" ? "" : FreeplayOptions.Find("emblazon-armament").Description)
                { Action = slot == chosen ? "Chosen" : "Choose", Enabled = slot != chosen },
            With = slot => { var next = state.Build; next.Emblazon = slot; return next; },
        };
    }
}
