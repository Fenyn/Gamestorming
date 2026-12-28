using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting;
using PF2e.RuleEvents.Features;
using Ungilded.Data;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

public static class FreeplayFaith
{
    private const string Aveline = "aveline";
    /// <summary>A Cleric needs a domain, so a lesser god is offered only when the game has one of theirs.</summary>
    private static readonly IReadOnlyDictionary<string, LesserGod> Lesser = PresetDeities.Lesser
        .Where(god => god.Domains.Length > 0).ToDictionary(god => god.Id);
    public static IReadOnlyList<string> Available { get; } = [Aveline, .. Lesser.Keys];
    public static LesserGod? God(string? id) => Lesser.GetValueOrDefault(id ?? "");
    public static string Normalize(string? id) => God(id)?.Id ?? Aveline;
    public static DeityDefinition Deity(string id) => God(id)?.Definition ?? PresetDeities.Aveline;
    public static DeityDefinition Deity(FreeplayBuild build) => Deity(build.Deity);
    public static string Name(string id) => God(id)?.Name ?? "Aveline";
    /// <summary>The line under the name in the list of gods.</summary>
    public static string Summary(string id) => God(id) is { } god ? $"{god.StreetName}: {god.StandsFor}" : "";
    public static DivineFontType Font(FreeplayBuild build) => Deity(build).AllowsFont(build.Font) ? build.Font : Deity(build).DefaultFont;
    public static LegacyAlignment Alignment(FreeplayBuild build)
    {
        if (build.Alignment is { } chosen && Deity(build).AllowsFollowerAlignment(chosen)) return chosen;
        return God(build.Deity) == null ? LegacyAlignment.NeutralGood : LegacyAlignment.Neutral;
    }
    public static IReadOnlyList<SanctificationType> Sanctifications(FreeplayBuild build) => God(build.Deity)?.Sanctifications ?? [SanctificationType.Holy];
    public static SanctificationType Sanctification(FreeplayBuild build) => build.Sanctification is { } chosen
        && Sanctifications(build).Contains(chosen) ? chosen : Sanctifications(build)[0];
    public static string StarterWeapon(FreeplayBuild build) => God(build.Deity)?.Weapon ?? "scimitar";
    public static IReadOnlyList<DomainDefinition> SelectedDomains(FreeplayBuild build)
    {
        if (build.SplinterDomains.Count == 0) return Deity(build).Domains.ToArray();
        var ids = ClericDomainCatalog.AllIds.ToHashSet();
        return build.SplinterDomains.Where(ids.Contains).Distinct().Select(ClericDomainCatalog.Create).ToArray();
    }
    public static IReadOnlyList<string> Domains(FreeplayBuild build) => (build.Picks.Any(pick => pick.Option == "splinter-faith"
        && (pick.Level == 1 || build.SplinterRetrained)) && SplinterFaithFeature.ValidateDomains(Deity(build), SelectedDomains(build)) == null
        ? SelectedDomains(build) : Deity(build).Domains).Select(domain => domain.DefinitionId).ToArray();
    public static string Domain(FreeplayBuild build, string? id)
    {
        var domains = Domains(build);
        if (domains.Contains(id ?? "")) return id!;
        string preferred = God(build.Deity)?.Domains[0] ?? "healing";
        return domains.Contains(preferred) ? preferred : domains.FirstOrDefault() ?? Deity(build).Domains[0].DefinitionId;
    }
    public static DeityDefinition SecondaryDeity(FreeplayBuild build)
    {
        string primary = Normalize(build.Deity);
        string? selected = Available.FirstOrDefault(id => id == build.SyncreticDeity && id != primary);
        selected ??= Available.FirstOrDefault(id => id != primary && Deity(id).AllowsFollowerAlignment(Alignment(build)))
            ?? Available.First(id => id != primary);
        return Deity(selected);
    }
    public static DomainDefinition SecondaryDomain(FreeplayBuild build)
    {
        var deity = SecondaryDeity(build);
        return deity.Domains.FirstOrDefault(domain => domain.DefinitionId == build.SyncreticDomain) ?? deity.Domains[0];
    }
    public static int SlotCount(int level) => level >= 15 ? 6 : level >= 5 ? 5 : 4;
    public static int HealingSlots(FreeplayBuild build, PF2eCharacter hero)
    {
        int count = hero.Spellcasting.DivineFont.FontMaxSlots;
        if (!hero.Spellcasting.DivineFont.IsVersatile) return Font(build) == DivineFontType.Heal ? count : 0;
        return Math.Clamp(build.HealingFontSlots ?? (Font(build) == DivineFontType.Heal ? count : 0), 0, count);
    }
    public static void Prepare(PF2eCharacter hero, FreeplayBuild build)
    {
        if (hero.Spellcasting?.DivineFont is not { } font) return;
        int healing = HealingSlots(build, hero);
        if (!font.TryPrepareFontSlots(healing, font.FontMaxSlots - healing))
            throw new InvalidOperationException("Invalid divine font preparations.");
        hero.BuildChoices.PreparedHealingFontSlots = healing;
        hero.BuildChoices.PreparedHarmingFontSlots = font.FontMaxSlots - healing;
        font.CompleteFontPreparation();
    }
    public static FreeplayBuild Change(FreeplayBuild build, string deity, DivineFontType font, SanctificationType sanctification,
        bool evil, int? healingSlots, int level)
    {
        var candidate = build.Copy(); candidate.Deity = Normalize(deity); candidate.Font = font; candidate.Font = Font(candidate);
        candidate.Sanctification = sanctification; candidate.Sanctification = Sanctification(candidate);
        candidate.LegacyEvilAligned = evil; candidate.Alignment = Alignment(candidate); candidate.HealingFontSlots = healingSlots;
        candidate.SyncreticDeity = SecondaryDeity(candidate).DefinitionId;
        candidate.SyncreticDomain = SecondaryDomain(candidate).DefinitionId;
        candidate.DoctrineDomain = Domain(candidate, candidate.DoctrineDomain);
        var result = FreeplayDoctrines.Change(candidate, candidate.Doctrine, candidate.DoctrineDomain, level);
        var hero = PresetCharacters.BuildFreeplay(result, level);
        result.Spells.RemoveAll(pick => !FreeplaySpellbook.Eligible(hero, pick.Rank, pick.Slot)
            .Any(spell => spell.SpellId == pick.SpellId));
        return result;

    }
}
