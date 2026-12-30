using System;
using System.Linq;
using System.Collections.Generic;
using Ungilded.Characters;
using Ungilded.Data;
using Ungilded.Freeplay;
using PF2e.CharacterComponents;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.Utilities;
using PF2e.Actions;
using PF2e.Spellcasting;

namespace Ungilded.Presets;

public static partial class PresetCharacters
{
    private static SpellIdentity? FontIdentity(PF2eCharacter hero) => hero.BuildChoices?.ChosenDivineFont is { } font
        ? font == DivineFontType.Heal ? DivineSpellCatalog.HealIdentity : DivineSpellCatalog.HarmIdentity
        : hero.BuildChoices?.Deity?.FontSpellIdentity;

    /// <summary>Freeplay owns every chosen feat. None of the preset tracks are replayed.</summary>
    public static PF2eCharacter BuildFreeplay(FreeplayBuild build, int level)
    {
        var h = FreeplayRoster.Find(build.HeroId);
        PresetSpells.EnsureRegistered();
        var deity = h.Class == "Cleric" ? FreeplayFaith.Deity(build) : null;
        var definition = h.Class switch
        {
            "Fighter" => PresetClasses.BuildFighter(),
            "Rogue" => PresetClasses.BuildRogue().ResolveSubclass(FreeplayRackets.Subclass(build.Racket, build.MastermindSkill)),
            "Barbarian" => FreeplayInstincts.Class(build, level),
            "Sorcerer" => FreeplayBloodlines.Class(build, level),
            "Cleric" => PresetClasses.BuildCleric().ResolveSubclass(FreeplayDoctrines.Subclass(build)),
            "Wizard" => FreeplayWizardChassis.Class(build, level),
            _ => WayfarerClasses.Build(h.Class, level, signature: FreeplayBloodlines.Signatures(build)),
        };
        string weaponId = string.IsNullOrEmpty(build.Weapon) ? deity != null ? FreeplayFaith.StarterWeapon(build) : h.Weapon : build.Weapon;
        var weapon = h.Class == "Monk" && weaponId == "fist" ? WayfarerClasses.PowerfulFist() : FindWeapon(weaponId);
        if (deity != null && weaponId == FreeplayFaith.StarterWeapon(build)) weapon = deity.FavoredWeapon;
        string offHand = build.OffHand ?? FreeplayLights.DefaultOffHand(h);
        if (weapon?.Hands == HandRequirement.TwoHands) offHand = "";
        string lightId = FreeplayLights.IsLight(offHand) ? offHand : "";
        if (lightId != "") offHand = "";
        bool religiousSymbol = offHand == FreeplaySymbols.SelectionId;
        if (religiousSymbol) offHand = "";
        string armor = FreeplayEquipment.ArmorId(build);
        var c = CharacterFactory.Build(new CharacterBuildSpec
        {
            Id = h.Id, Name = h.Name, Class = definition,
            Strength = h.Abilities[0], Dexterity = h.Abilities[1], Constitution = h.Abilities[2],
            Intelligence = h.Abilities[3], Wisdom = h.Abilities[4], Charisma = h.Abilities[5],
            MainHand = weapon, OffHand = offHand == "" || FreeplayEquipment.IsShieldSelection(offHand) ? null : FindWeapon(offHand),
            Armor = string.IsNullOrEmpty(armor) ? null : FreeplayEquipment.ArmorItem(armor)?.ToArmorDefinition() ?? FindArmor(armor),
            Shield = FreeplayEquipment.IsShieldSelection(offHand) ? FindShield(FreeplayEquipment.ShieldItem(offHand) != null ? offHand : h.Shield ?? "wooden-shield") : null,
            TrainedSkills = h.Class == "Rogue" ? FreeplayRackets.TrainedChoices(definition, h) : h.Skills,
            BuildChoices = new CharacterBuildChoices
            {
                ChosenWeaponGroup = weapon?.Group ?? WeaponGroup.Sword,
                Deity = deity,
                ChosenDivineFont = deity != null ? FreeplayFaith.Font(build) : null,
                SplinterDomains = deity != null ? FreeplayFaith.SelectedDomains(build).ToList() : new(),
                FaithRetrainingAllowed = build.SplinterRetrained,
                Sanctification = deity != null ? FreeplayFaith.Sanctification(build) : SanctificationType.None,
            },
            ConfigureSpellcasting = (hero, stats) =>
            {
                if (definition.SpellcastingSource == null) return;
                hero.Spellcasting = new Spellcasting(hero, stats);
                hero.Spellcasting.Sources.Add(definition.SpellcastingSource);
                hero.Spellcasting.InitializeSlots();
            },
        });
        c.Stats.Vision = FreeplaySight.Of(h.Id);
        FreeplaySize.Apply(c, h.Id);
        if (FreeplayEquipment.IsShieldAttachment(offHand))
            c.Equipment.EquippedShield.SetWeaponAttachment(new PF2e.Equipment.WeaponInstance(FindWeapon(offHand)));
        if (lightId != "") CarriedLights.PlaceInHand(c, PF2e.Equipment.LightItems.Create(lightId));
        if (h.Class == "Barbarian" && build.Instinct == "giant" && c.Equipment.MainHandWeapon is { } giantWeapon)
        {
            c.Equipment.StowMainHand();
            giantWeapon.BuiltForSize = PF2e.Data.CreatureSize.Large;
            c.Equipment.DrawMainHand(giantWeapon);
        }
        // Replay choices at their original level so prerequisites cannot borrow future increases.
        for (int n = 1; n <= level; n++)
        {
            if (n > 1) LevelUpApplicator.ApplyLevelUp(c, n - 1, n, FreeplayAdvances.Choices(build, n, c));
            c.Features.ResolveAndGrantFeatures();
            if (!build.Picks.Any(p => p.Level == n && p.Slot == FreeplayOptions.Feature) && FreeplayOptions.DefaultFeature(h.Id, n) is { } standing)
            {
                c.Features.AddChosenFeat(new LeveledFeature { Level = n, Feature = standing });
                c.Features.ResolveAndGrantFeatures();
            }
            foreach (var pick in build.Picks.Where(p => p.Level == n))
            {
                var option = FreeplayOptions.Find(pick.Option);
                var earlier = build.Copy(); earlier.Picks = build.Picks.TakeWhile(p => p != pick).ToList();
                if (!FreeplayOptions.Eligible(earlier, new(n, pick.Slot), c).Any(o => o.Id == option.Id))
                {
                    // An adept benefit whose implement was changed since: the class feature falls back to its default.
                    if (pick.Slot == FreeplayOptions.Feature && FreeplayOptions.DefaultFeature(h.Id, n) is { } fallback)
                        c.Features.AddChosenFeat(new LeveledFeature { Level = n, Feature = fallback });
                    c.Features.ResolveAndGrantFeatures();
                    continue;
                }
                var feature = new LeveledFeature { Level = n, Feature = FreeplayFaithSelections.Feature(option, c, pick.Level, build.SplinterRetrained) };
                if (pick.Slot == FreeplayOptions.Archetype) c.Features.AddFreeArchetypeFeat(feature);
                else c.Features.AddChosenFeat(feature);
                c.Features.ResolveAndGrantFeatures();
            }
        }
        if (FreeplayFlexibility.Today(build, c) is { } today)
        {
            c.Features.AddChosenFeat(new LeveledFeature { Level = today.Level, Feature = FreeplayFaithSelections.Feature(today, c) });
            c.Features.ResolveAndGrantFeatures();
        }
        if (PF2e.RuleEvents.Features.RogueFeatCatalog.Has(c, "scoundrels-surprise"))
            CarriedItemRules.Add(c, new PF2e.Equipment.ItemInstance(new PF2e.Equipment.MiscItemDefinition
            { ItemId = "disguise-kit", ItemName = "Disguise kit", Bulk = 0.1f, Description = "Cosmetics and tools for disguises." }));
        DailyPreparationRules.Prepare(c);
        if (FreeplayEmblazon.Item(c, build.Emblazon) is { } armament)
            EmblazonArmamentRules.Prepare(c, armament, EmblazonArmamentRules.PreparationTime);
        RefreshFreeplayCasting(c, build);
        FreeplayWizardChassis.Prepare(c, build);
        if (deity != null)
        {
            c.Skills.SetProficiency(deity.DivineSkill, ProficiencyLevel.Trained);
            FreeplayFaith.Prepare(c, build);
        }
        if (c.Skills.GetProficiency(Skill.Medicine) >= ProficiencyLevel.Trained) Ungilded.Rules.HealersToolkit.Give(c);
        FreeplaySymbols.Materialize(c, religiousSymbol);
        SpellcastingMaterials.Give(c);
        Ungilded.Rules.HeroFamiliars.Prepare(c, build.Familiar, heal: true);
        Ungilded.Rules.ClassUpkeep.Refresh(c);
        c.Health.Initialize();
        return c;
    }

    public static void PrepareFreeplayCasting(PF2eCharacter c)
    {
        if (c.Spellcasting == null) return;
        string role = FreeplayRoster.ClassId(c.Id);
        if (BulwarkWayfarers.Find(role) is { } spec)
        { WayfarerCasting.Configure(c, spec, fresh: true); return; }
        var casting = c.Spellcasting;
        string[] cantrips = role == TharrId ? MedicCantripIds : FenwickCantripIds;
        foreach (string id in cantrips)
        {
            var spell = PresetSpells.Get(id);
            if (spell != null && !casting.Cantrips.Any(s => s.SpellId == spell.SpellId)) casting.Cantrips.Add(spell);
        }
        RefreshDailyCasting(c);
        var loadout = role == TharrId ? MedicPreparedSpellIds : FenwickPreparedSpellIds;
        var known = loadout.Distinct().Select(PresetSpells.Get).Where(s => s != null).Cast<SpellCastAction>().ToArray();
        var preparations = new List<SpellAction>();
        for (int rank = 1; rank <= casting.HighestSlotRank; rank++)
        {
            var candidates = known.Where(s => s.Spell.SpellLevel <= rank).ToArray();
            if (candidates.Length == 0) continue;
            int unrestricted = casting.GetMaxSlots(rank) - casting.GetSchoolBonusSlots(rank);
            for (int slot = 0; slot < casting.GetMaxSlots(rank); slot++)
            {
                var pool = slot >= unrestricted && casting.SchoolSlotSchool is { } school
                    ? candidates.Where(school.IsCurriculumSpell).ToArray() : candidates;
                if (pool.Length == 0) continue;
                var original = pool[slot % pool.Length];
                var spell = PresetSpells.AtRank(original, rank);
                if (casting.SchoolSlotSchool is { } curriculum && curriculum.IsCurriculumSpell(original)
                    && !curriculum.IsCurriculumSpell(spell))
                    curriculum.CurriculumSpells.Add(new LeveledSpellGrant { SpellRank = rank, Spell = spell });
                casting.LearnSpell(spell); preparations.Add(spell);
            }
        }
        if (!casting.PrepareSpells(preparations)) throw new InvalidOperationException($"Invalid freeplay preparations for {c.Name}.");
        casting.RefillSlots(); casting.RefillFocusPoints();
    }

    public static void RefreshFreeplayCasting(PF2eCharacter c, FreeplayBuild build)
    {
        if (c.Spellcasting == null) return;
        var focus = c.Spellcasting.LeveledSpells.Where(s => s.Spell.IsFocusSpell).ToArray();
        c.Spellcasting.Cantrips.Clear();
        PrepareFreeplayCasting(c);
        foreach (var spell in focus)
            if (!c.Spellcasting.LeveledSpells.Any(s => s.SpellId == spell.SpellId)) c.Spellcasting.LeveledSpells.Add(spell);
        FeatCantrips.Apply(c);
        FreeplaySpellbook.FillSlots(c, build);
        FreeplaySpellbook.Apply(c, build);
        FreeplayPreparation.Apply(c, build);
        Ungilded.Rules.ShatterMind.Teach(c);
        WayfarerCasting.RefreshSignatures(c);
    }
}
