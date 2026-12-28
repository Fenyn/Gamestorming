using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

/// <summary>What a hero has confirmed. <see cref="Build"/> holds the confirmed choices only; its gear is not read.</summary>
public sealed class FreeplayCommitment
{
    /// <summary>The highest level confirmed.</summary>
    public int Level { get; set; }
    public FreeplayBuild Build { get; set; } = new();
}

public static class FreeplayLock
{
    public static bool Allows(FreeplayCommitment? commitment, FreeplayBuild build)
        => commitment == null || !Restore(commitment.Build, build.Copy());

    /// <summary>Put confirmed choices back into a build. True when the build had changed one.</summary>
    public static bool Restore(FreeplayBuild locked, FreeplayBuild build)
    {
        bool changed = RestoreSpecialty(locked, build);
        changed |= RestoreWizard(locked, build);
        changed |= Put(build.Picks, locked.Picks, pick => (pick.Level, pick.Slot));
        changed |= Put(build.SkillIncreases, locked.SkillIncreases, increase => increase.Level);
        changed |= Put(build.Spells, locked.Spells, spell => (spell.Rank, spell.Slot));
        changed |= Put(build.Signatures, locked.Signatures, signature => signature.Rank);
        foreach (var boosts in locked.Boosts)
        {
            if (build.Boosts.Any(b => b.Level == boosts.Level && b.Abilities.SequenceEqual(boosts.Abilities))) continue;
            build.Boosts.RemoveAll(b => b.Level == boosts.Level); build.Boosts.Add(boosts); changed = true;
        }
        return changed;
    }

    /// <summary>Confirm a build's choices up to <paramref name="level"/>, and its spells known.</summary>
    /// <param name="hero">The hero built from <paramref name="build"/>.</param>
    public static FreeplayCommitment Take(FreeplayCommitment? previous, FreeplayBuild build, PF2eCharacter hero, int level)
    {
        level = Math.Max(level, previous?.Level ?? 0);
        if (FreeplayPreparation.Applies(hero)) build.WizardBook = FreeplayPreparation.Book(build, hero).Copy();
        if (KnowsSpells(hero))
        {
            build.Spells = Enumerable.Range(0, hero.Spellcasting.HighestSlotRank + 1).SelectMany(rank => FreeplaySpellbook.Assigned(hero, rank)
                .Select((spell, slot) => (spell, slot)).Where(s => !WayfarerCasting.IsGift(hero, s.spell))
                .Select(s => new FreeplaySpellPick(rank, s.slot, FreeplaySpellbook.BaseId(s.spell)))).ToList();
        }
        var locked = build.Copy();
        locked.Picks.RemoveAll(pick => pick.Level > level);
        locked.Boosts.RemoveAll(boosts => boosts.Level > level);
        locked.SkillIncreases.RemoveAll(increase => increase.Level > level);
        if (!KnowsSpells(hero)) locked.Spells.Clear();
        return new() { Level = level, Build = locked };
    }

    /// <summary>Whether the hero knows a fixed set of spells, which is a permanent choice. Prepared spells are a daily one.</summary>
    public static bool KnowsSpells(PF2eCharacter hero) => hero.Spellcasting is { IsPreparedCaster: false };

    private static bool RestoreSpecialty(FreeplayBuild locked, FreeplayBuild build)
    {
        bool splinter = locked.Picks.Any(pick => FreeplayFaithSelections.RequiresChoice(pick.Option));
        if (splinter && !(locked.SplinterDomains.SequenceEqual(build.SplinterDomains) && locked.SplinterRetrained == build.SplinterRetrained))
        {
            FreeplayFaithSelections.Apply(build, locked);
            RestoreSpecialty(locked, build);
            return true;
        }
        if (Specialty(build).Equals(Specialty(locked))) return false;
        (build.Racket, build.MastermindSkill, build.Instinct, build.InstinctChoice, build.Bloodline, build.BloodlineChoice)
            = (locked.Racket, locked.MastermindSkill, locked.Instinct, locked.InstinctChoice, locked.Bloodline, locked.BloodlineChoice);
        (build.Doctrine, build.DoctrineDomain, build.Deity, build.Font, build.Sanctification)
            = (locked.Doctrine, locked.DoctrineDomain, locked.Deity, locked.Font, locked.Sanctification);
        return true;
    }

    private static object Specialty(FreeplayBuild b) => (b.Racket, b.MastermindSkill, b.Instinct, b.InstinctChoice, b.Bloodline,
        b.BloodlineChoice, b.Doctrine, b.DoctrineDomain, b.Deity, b.Font, b.Sanctification);

    private static bool RestoreWizard(FreeplayBuild locked, FreeplayBuild build)
    {
        if (FreeplayRoster.Find(locked.HeroId).Class != "Wizard") return false;
        bool changed = false;
        var (was, now) = (FreeplayWizardChassis.Choice(locked), FreeplayWizardChassis.Choice(build));
        var kept = now.Copy();
        (kept.School, kept.Branch, kept.Thesis, kept.SchoolFeat, kept.SpellshapeFeat, kept.StaffCantrip, kept.StaffSpell)
            = (was.School, was.Branch, was.Thesis, was.SchoolFeat, was.SpellshapeFeat, was.StaffCantrip, was.StaffSpell);
        if (!FreeplayWizardChassis.Same(kept, now)) { build.Wizard = kept; changed = true; }
        if (locked.WizardBook is not { } book) return changed;
        if (build.WizardBook == null) { build.WizardBook = book.Copy(); return true; }
        foreach (var (from, to) in new[] { (book.Cantrips, build.WizardBook.Cantrips), (book.Spells, build.WizardBook.Spells), (book.Learned, build.WizardBook.Learned) })
            foreach (string id in from.Where(id => !to.Contains(id)).ToList()) { to.Add(id); changed = true; }
        return changed;
    }

    /// <summary>Put each confirmed entry back in its place.</summary>
    private static bool Put<T, TKey>(List<T> build, List<T> locked, Func<T, TKey> place) where TKey : notnull
    {
        bool changed = false;
        foreach (var entry in locked.Where(entry => !build.Contains(entry)).ToList())
        {
            int at = build.FindIndex(other => place(other).Equals(place(entry)));
            if (at < 0) build.Add(entry); else build[at] = entry;
            changed = true;
        }
        return changed;
    }
}
