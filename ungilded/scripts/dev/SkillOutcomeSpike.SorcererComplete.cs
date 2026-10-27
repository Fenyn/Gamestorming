using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Threading.Tasks;
using Godot;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting;
using Ungilded.Autoload;
using Ungilded.Data;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

/// <summary>Sorcerer feat coverage by source level. Each feat level is its own method.</summary>
public partial class SkillOutcomeSpike
{
    private async Task CheckCompletedSorcererRange()
    {
        CheckSorcererLevelOneSource();
        foreach (int level in new[] { 2, 4, 6 }) CheckSorcererFeatLevel(level);
        CheckSorcererBloodlinesPickable();
        CheckFlickDefaultChassis();
        await CheckSorcererBloodRisingReaction();
    }

    /// <summary>Every Remaster sorcerer feat of this level is registered in Core at its level and offered to Flick.</summary>
    private void CheckSorcererFeatLevel(int level)
    {
        var source = FeatLookup.ClassFeats("sorcerer", level).Where(feat => feat.Level == level).ToArray();
        Check($"Sorcerer source has level-{level} feats", source.Length > 0);
        foreach (var feat in source.Where(feat => IsRemaster(feat.Slug)))
        {
            bool registered = SorcererFeatCatalog.Ids.Contains(feat.Slug);
            Check($"{feat.Slug}: Sorcerer catalog entry", registered);
            if (!registered) continue;
            Check($"{feat.Slug}: source level {level}", SorcererFeatCatalog.Create(feat.Slug).LevelRequirement == level);
            string optionId = feat.Slug switch { "steady-spellcasting" => "steady-spellcasting-flick", _ => feat.Slug };
            Check($"{feat.Slug}: Flick freeplay option at level {level}", FreeplayOptions.All.Any(option => option.Id == optionId
                && option.Heroes.Contains("flick") && option.Level == level));
        }
    }

    /// <summary>Each Remaster bloodline builds Flick with its tradition, skills, focus spell, gift cantrip and one Focus Point.</summary>
    private void CheckSorcererBloodlinesPickable()
    {
        var remaster = SorcererBloodlineCatalog.Ids.Where(id => SorcererBloodlineCatalog.Get(id).Remaster).OrderBy(id => id).ToArray();
        Check("Freeplay offers the eleven Remaster bloodlines", remaster.Length == 11 && FreeplayBloodlines.Available.SequenceEqual(remaster));
        foreach (string id in remaster)
        {
            string choice = FreeplayBloodlines.Choice(id, null);
            var hero = Ungilded.Presets.PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "flick", Bloodline = id, BloodlineChoice = choice }, 3);
            var bloodline = SorcererBloodlineFeature.Get(hero);
            Check($"{id}: bloodline feature with its sub-choice", bloodline?.Bloodline.Id == id && (bloodline.Choice?.Id ?? "") == choice);
            if (bloodline == null) continue;
            Check($"{id}: spellcasting takes the bloodline tradition", hero.Spellcasting.PrimaryTradition == bloodline.Tradition
                && bloodline.Tradition != SpellcastingTradition.None);
            Check($"{id}: bloodline skills are trained", bloodline.Skills.All(skill => hero.Skills.GetProficiency(skill) >= ProficiencyLevel.Trained));
            Check($"{id}: one Focus Point", hero.Spellcasting.MaxFocusPoints == 1);
            string focus = bloodline.Bloodline.InitialFocusSpellId;
            Check($"{id}: initial focus spell {focus}", !PF2e.Spellcasting.Catalog.SpellCatalog.Has(focus)
                || hero.Spellcasting.LeveledSpells.Any(s => s.Spell.IsFocusSpell && s.SpellId == focus));
            string? cantrip = bloodline.Bloodline.GetGiftSpellId(0, bloodline.Choice);
            Check($"{id}: gift cantrip {cantrip} is known", cantrip == null || !PF2e.Spellcasting.Catalog.SpellCatalog.Has(cantrip)
                || hero.Spellcasting.Cantrips.Any(s => Ungilded.Presets.WayfarerCasting.IsGift(hero, s)));
            Check($"{id}: Sorcerous Potency and Signature Spells at level 3", hero.Features.ActiveFeatures.OfType<SorcerousPotencyFeature>().Count() == 1
                && hero.Features.ActiveFeatures.OfType<SignatureSpellsFeature>().Any() && hero.Spellcasting.SignatureSpells.Count == 2);
        }
    }

    /// <summary>The authored Flick is an elemental (fire) sorcerer with Core Elemental Toss and no host copy.</summary>
    private void CheckFlickDefaultChassis()
    {
        var flick = Ungilded.Presets.PresetCharacters.BuildWayfarer(Ungilded.Presets.BulwarkWayfarers.Find("flick")!, 3);
        var bloodline = SorcererBloodlineFeature.Get(flick);
        Check("Flick defaults to the elemental bloodline with fire influence", bloodline?.Bloodline.Id == "elemental" && bloodline.Choice?.Id == "fire");
        Check("Flick's Elemental Toss is the Core focus spell", flick.Spellcasting.LeveledSpells.Count(s => s.SpellId == "elemental-toss") == 1
            && flick.Features.GetAllGrantedActions().All(action => action.ActionId != "elemental-toss"));
        Check("Flick knows Ignition once, as the gift cantrip", flick.Spellcasting.Cantrips.Count(s => s.SpellId.Contains("ignition")) == 1
            && flick.Spellcasting.Cantrips.Any(s => Ungilded.Presets.WayfarerCasting.IsGift(flick, s)));
        Check("Flick's gift spells fill ranks 1 and 2", new[] { 1, 2 }.All(rank => flick.Spellcasting.LeveledSpells
            .Any(s => s.Spell.SpellLevel == rank && Ungilded.Presets.WayfarerCasting.IsGift(flick, s))));
        Check("Flick's spontaneous source uses signature spells", flick.Spellcasting.Sources[0].UsesSignatureSpells);
    }

    /// <summary>Every Remaster level-1 sorcerer feat in the pack has a catalog entry with Core types and a Flick option.</summary>
    private void CheckSorcererLevelOneSource()
    {
        var source = FeatLookup.ClassFeats("sorcerer", 1).Where(feat => feat.Level == 1).ToArray();
        var remaster = source.Where(feat => IsRemaster(feat.Slug)).ToArray();
        var legacy = source.Where(feat => !IsRemaster(feat.Slug)).Select(feat => feat.Slug).ToArray();
        Check("Sorcerer source has eight level-one feats", source.Length == 8);
        Check("Sorcerer level-one legacy feats match the catalog's skip list",
            legacy.OrderBy(slug => slug).SequenceEqual(SorcererFeatCatalog.LegacyLevel1.OrderBy(slug => slug)));
        foreach (var feat in remaster)
        {
            bool registered = SorcererFeatCatalog.Ids.Contains(feat.Slug);
            Check($"{feat.Slug}: Sorcerer catalog entry", registered);
            if (!registered) continue;
            var feature = SorcererFeatCatalog.Create(feat.Slug);
            Check($"{feat.Slug}: Core feature and granted action types", feature.GetType().Assembly == typeof(BaseAction).Assembly
                && feature.GrantedActions.All(action => action.GetType().Assembly == typeof(BaseAction).Assembly));
            Check($"{feat.Slug}: source level 1", feature.LevelRequirement == 1);
            if (feat.Slug == "familiar") continue;
            string optionId = feat.Slug == "widen-spell" ? "widen-spell-flick" : feat.Slug;
            Check($"{feat.Slug}: Flick freeplay option at level 1", FreeplayOptions.All.Any(option => option.Id == optionId
                && option.Heroes.Contains("flick") && option.Level == 1));
        }
        Check("Steady Spellcasting keeps its saved Flick option", FreeplayOptions.Find("steady-spellcasting-flick").Factory() is SteadySpellcastingFeature);
        Check("Widen Spell for Flick is the Core feature", FreeplayOptions.Find("widen-spell-flick").Factory() is WidenSpellFeature);
    }

    private async Task CheckSorcererBloodRisingReaction()
    {
        using var arena = new Arena();
        arena.Actor.Features.GrantFeature(SorcererBloodlineCatalog.Create("elemental", "fire"));
        arena.Actor.Features.GrantFeature(new BloodRisingFeature());
        arena.Target.Spellcasting?.Sources.Add(new PF2e.Spellcasting.SpellcastingSource { Tradition = SpellcastingTradition.Primal, CastingType = SpellcastingType.Innate });
        var spell = new SpellCastAction { SpellId = "probe", ActionName = "Probe", Spell = new PF2e.Spellcasting.SpellDefinition { SpellLevel = 2 } };
        spell.CastingSource = new PF2e.Spellcasting.SpellcastingSource { Tradition = SpellcastingTradition.Primal };
        int hp = arena.Target.Health.CurrentHP;
        var cast = new SpellContext { Caster = arena.Target, SourceAction = spell, Spell = spell.Spell, Targets = new List<ICharacter> { arena.Actor }, CastLevel = 2 };
        Check("A spell-cast reaction check lets an uncountered spell proceed", await ReactionManager.CheckSpellCastReactions(cast));
        Check("Blood Rising spends the reactor's reaction", !arena.Actor.Actions.ReactionAvailable);
        Check("Blood Rising's Elemental Fury damages the caster by the spell's rank", hp - arena.Target.Health.CurrentHP == 2);
    }

    private static bool IsRemaster(string slug)
    {
        string root = ProjectSettings.GetSetting(DataManager.PackPathSetting, DataManager.DefaultPackPath).AsString();
        string classFeats = Path.Combine(string.IsNullOrWhiteSpace(root) ? DataManager.DefaultPackPath : root, "feats", "class");
        string? file = Directory.EnumerateFiles(classFeats, slug + ".json", SearchOption.AllDirectories).FirstOrDefault();
        if (file == null) return false;
        using var doc = JsonDocument.Parse(File.ReadAllText(file));
        return doc.RootElement.GetProperty("system").GetProperty("publication").GetProperty("remaster").GetBoolean();
    }
}
