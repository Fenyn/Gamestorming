using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Classes;
using PF2e.Data;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

public enum FreeplaySpecialtyKind { Racket, Instinct, Doctrine, Deity, Bloodline, School, Thesis }

/// <summary>A class choice made at level 1. <see cref="Key"/> is its id in <see cref="FreeplayProgress.Unlocked"/>.</summary>
public sealed record FreeplaySpecialty(FreeplaySpecialtyKind Kind, string Id)
{
    public string Key => $"{Kind.ToString().ToLowerInvariant()}:{Id}";
}

public static class FreeplaySpecialties
{
    private static readonly Dictionary<string, FreeplaySpecialtyKind[]> ByClass = new()
    {
        ["Rogue"] = [FreeplaySpecialtyKind.Racket],
        ["Barbarian"] = [FreeplaySpecialtyKind.Instinct],
        ["Cleric"] = [FreeplaySpecialtyKind.Doctrine, FreeplaySpecialtyKind.Deity],
        ["Sorcerer"] = [FreeplaySpecialtyKind.Bloodline],
        ["Wizard"] = [FreeplaySpecialtyKind.School, FreeplaySpecialtyKind.Thesis],
    };

    public static readonly IReadOnlyList<FreeplaySpecialty> All = Enum.GetValues<FreeplaySpecialtyKind>().SelectMany(Options).ToArray();

    /// <summary>What every hero can take from the start.</summary>
    public static readonly IReadOnlySet<string> Defaults = ByClass.Values.SelectMany(kinds => kinds)
        .Select(kind => Current(new FreeplayBuild(), kind).Key).ToHashSet();

    public static IReadOnlyList<FreeplaySpecialtyKind> Of(string heroId)
        => ByClass.GetValueOrDefault(FreeplayRoster.Find(heroId).Class) ?? [];

    public static IEnumerable<FreeplaySpecialty> Options(FreeplaySpecialtyKind kind) => (kind switch
    {
        FreeplaySpecialtyKind.Racket => FreeplayRackets.Available,
        FreeplaySpecialtyKind.Instinct => FreeplayInstincts.Available,
        FreeplaySpecialtyKind.Doctrine => FreeplayDoctrines.Available,
        FreeplaySpecialtyKind.Deity => FreeplayFaith.Available,
        FreeplaySpecialtyKind.Bloodline => FreeplayBloodlines.Available,
        FreeplaySpecialtyKind.School => FreeplayWizardChassis.Schools,
        _ => (IEnumerable<string>)FreeplayWizardChassis.Theses,
    }).Select(id => new FreeplaySpecialty(kind, id));

    public static FreeplaySpecialty Current(FreeplayBuild build, FreeplaySpecialtyKind kind) => new(kind, kind switch
    {
        FreeplaySpecialtyKind.Racket => build.Racket,
        FreeplaySpecialtyKind.Instinct => build.Instinct,
        FreeplaySpecialtyKind.Doctrine => FreeplayDoctrines.Normalize(build.Doctrine),
        FreeplaySpecialtyKind.Deity => FreeplayFaith.Normalize(build.Deity),
        FreeplaySpecialtyKind.Bloodline => build.Bloodline,
        FreeplaySpecialtyKind.School => FreeplayWizardChassis.Choice(build).School,
        _ => FreeplayWizardChassis.Choice(build).Thesis,
    });

    public static IEnumerable<FreeplaySpecialty> Current(FreeplayBuild build) => Of(build.HeroId).Select(kind => Current(build, kind));

    public static string Name(FreeplaySpecialty option) => option.Kind switch
    {
        FreeplaySpecialtyKind.Doctrine => FreeplayDoctrines.Name(option.Id),
        FreeplaySpecialtyKind.Deity => FreeplayFaith.Name(option.Id),
        FreeplaySpecialtyKind.Bloodline => FreeplayBloodlines.Name(option.Id),
        FreeplaySpecialtyKind.School => FreeplayWizardChassis.SchoolName(option.Id),
        FreeplaySpecialtyKind.Thesis => FreeplayWizardChassis.ThesisName(option.Id),
        _ => RosterFeats.Name(option.Id),
    };

    public static string Description(FreeplaySpecialty option, FreeplayBuild build) => option.Kind switch
    {
        FreeplaySpecialtyKind.Racket => FreeplayRackets.Description(option.Id),
        FreeplaySpecialtyKind.Instinct => FreeplayInstincts.Description(option.Id),
        FreeplaySpecialtyKind.Doctrine => ClericDoctrineCatalog.Description(option.Id),
        FreeplaySpecialtyKind.Deity => FreeplayFaith.Summary(option.Id),
        FreeplaySpecialtyKind.Bloodline => FreeplayBloodlines.Description(option.Id),
        FreeplaySpecialtyKind.School => FreeplayWizardChassis.SchoolDescription(option.Id, FreeplayWizardChassis.Choice(build).Branch),
        _ => FreeplayWizardChassis.ThesisDescription(option.Id),
    };

    /// <summary>A copy of <paramref name="build"/> with the specialty and its first sub-choices. Picks are not checked here.</summary>
    public static FreeplayBuild With(FreeplayBuild build, FreeplaySpecialty option)
    {
        var next = build.Copy();
        if (Current(build, option.Kind) == option) return next;
        switch (option.Kind)
        {
            case FreeplaySpecialtyKind.Racket: next.Racket = option.Id; break;
            case FreeplaySpecialtyKind.Instinct:
                (next.Instinct, next.InstinctChoice) = (option.Id, FreeplayInstincts.Choice(option.Id, "")); break;
            case FreeplaySpecialtyKind.Doctrine: next.Doctrine = option.Id; break;
            case FreeplaySpecialtyKind.Deity:
                (next.Deity, next.Font, next.Sanctification, next.HealingFontSlots) = (option.Id, DivineFontType.Heal, null, null);
                next.DoctrineDomain = FreeplayFaith.Domain(next, next.DoctrineDomain); break;
            case FreeplaySpecialtyKind.Bloodline:
                (next.Bloodline, next.BloodlineChoice) = (option.Id, FreeplayBloodlines.Choice(option.Id, null)); break;
            case FreeplaySpecialtyKind.School:
                next.Wizard = FreeplayWizardChassis.Choice(build); (next.Wizard.School, next.Wizard.Branch) = (option.Id, null);
                next.Wizard = FreeplayWizardChassis.Choice(next); break;
            default:
                next.Wizard = FreeplayWizardChassis.Choice(build); next.Wizard.Thesis = option.Id; break;
        }
        return next;
    }
}
