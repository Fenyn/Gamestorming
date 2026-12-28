using System.Linq;
using System.Text.Json;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private void CheckClericFaith()
    {
        var old = JsonSerializer.Deserialize<FreeplayBuild>("{\"HeroId\":\"tharr\"}")!;
        Check("Old Cleric saves keep Aveline and the healing font", old.Deity == "aveline"
            && PresetCharacters.BuildFreeplay(old, 2).Spellcasting.DivineFont.HasFont(DivineSpellCatalog.HealIdentity));
        var build = new FreeplayBuild { HeroId = "tharr", Deity = "thessora", Font = DivineFontType.Harm,
            LegacyEvilAligned = true, HealingFontSlots = 2, Picks = [new(1, FreeplayOptions.Class, "harming-hands"),
                new(2, FreeplayOptions.Class, "versatile-font"), new(4, FreeplayOptions.Class, "command-undead")] };
        var copied = JsonSerializer.Deserialize<FreeplayBuild>(JsonSerializer.Serialize(build.Copy()))!;
        var hero = PresetCharacters.BuildFreeplay(copied, 6); var font = hero.Spellcasting.DivineFont;
        Check("Thessora builds restore their font split and legacy access", hero.BuildChoices.Deity.DefinitionId == "thessora"
            && hero.Features.ActiveFeatures.OfType<VersatileFontFeature>().Any() && hero.Features.ActiveFeatures.OfType<CommandUndeadFeature>().Any()
            && font.GetPreparedFontSlots(DivineSpellCatalog.HealIdentity) == 2 && font.GetPreparedFontSlots(DivineSpellCatalog.HarmIdentity) == 3);
        Check("Prepared fonts cannot be switched after construction", !font.TryPrepareFontSlots(5, 0));
        Check("Both font-dependent first-level feats become legal with Versatile Font", ClericFeatCatalog.Create("healing-hands").MeetsPrerequisites(hero)
            && ClericFeatCatalog.Create("harming-hands").MeetsPrerequisites(hero));
        var conviction = build.Copy(); conviction.Picks.Add(new(6, FreeplayOptions.Class, "undying-conviction"));
        Check("Command Undead unlocks Undying Conviction's control prerequisite in later feat slots",
            PresetCharacters.BuildFreeplay(conviction, 6).Features.ActiveFeatures.OfType<UndyingConvictionFeature>().Any());
        Check("Thessora grants Arcana and its outside-tradition spells to the spellbook", hero.Skills.GetProficiency(Skill.Arcana) >= ProficiencyLevel.Trained
            && FreeplaySpellbook.Eligible(hero, 1, 0).Any(spell => spell.SpellId == "force-barrage")
            && FreeplaySpellbook.Eligible(hero, 2, 0).Any(spell => spell.SpellId == "embed-message"));
        var granted = build.Copy();
        Check("Outside-tradition deity spells can be assigned and heightened in saved builds",
            FreeplaySpellbook.Assign(granted, hero, 3, 0, "force-barrage")
            && FreeplaySpellbook.BaseId(FreeplaySpellbook.Assigned(PresetCharacters.BuildFreeplay(granted, 6), 3)[0]) == "force-barrage");
        Check("Each Thessora domain grants its executable focus spell", FreeplayFaith.Domains(build).All(domain =>
            PresetCharacters.BuildFreeplay(new() { HeroId = "tharr", Deity = "thessora", Doctrine = "cloistered-cleric", DoctrineDomain = domain }, 3)
                .Spellcasting.LeveledSpells.Any(spell => spell.SpellId == ClericDomainCatalog.Create(domain).InitialSpell.SpellId)));
        var changed = FreeplayFaith.Change(build, "aveline", DivineFontType.Harm, SanctificationType.Unholy, true, 2, 6);
        Check("Changing deity removes incompatible faith feats and alignment", changed.Font == DivineFontType.Heal && !changed.LegacyEvilAligned
            && changed.Picks.All(pick => pick.Option is not ("versatile-font" or "command-undead" or "harming-hands")));

        using var session = new FreeplaySession(new() { Run = new() { Level = 4, Party = [build.Copy()] } }, Rules);
        var initial = session.Heroes.Single().Spellcasting.DivineFont;
        initial.ConsumeSlotFor(DivineSpellCatalog.HealIdentity); initial.ConsumeSlotFor(DivineSpellCatalog.HarmIdentity); session.Capture();
        var json = new JsonSerializerOptions { IncludeFields = true };
        var saved = JsonSerializer.Deserialize<FreeplayProgress>(JsonSerializer.Serialize(session.Progress, json), json)!;
        using var restored = new FreeplaySession(saved, Rules);
        var loaded = restored.Heroes.Single().Spellcasting.DivineFont;
        Check("Font preparations and spent counts survive run JSON and rebuild", loaded.GetRemainingFontSlots(DivineSpellCatalog.HealIdentity) == 1
            && loaded.GetRemainingFontSlots(DivineSpellCatalog.HarmIdentity) == 1 && !loaded.IsFontPreparationOpen);
        restored.Run.Level = 5; restored.Rebuild(); loaded = restored.Heroes.Single().Spellcasting.DivineFont;
        Check("A level-five font gains only its newly earned slot", loaded.GetRemainingFontSlots(DivineSpellCatalog.HealIdentity) == 1
            && loaded.GetRemainingFontSlots(DivineSpellCatalog.HarmIdentity) == 2 && loaded.FontMaxSlots == 5);
        var live = PresetCharacters.BuildFreeplay(build, 4); var liveFont = live.Spellcasting.DivineFont;
        liveFont.ConsumeSlotFor(DivineSpellCatalog.HealIdentity); liveFont.ConsumeSlotFor(DivineSpellCatalog.HarmIdentity);
        PresetCharacters.LevelUpInPlace(live, 5, useScriptedFeats: false);
        Check("In-place level-up also preserves the prepared split and spent slots", liveFont.GetRemainingFontSlots(DivineSpellCatalog.HealIdentity) == 1
            && liveFont.GetRemainingFontSlots(DivineSpellCatalog.HarmIdentity) == 2);
    }
}
