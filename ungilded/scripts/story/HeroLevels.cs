using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.CharacterComponents;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;
using Ungilded.Freeplay;

namespace Ungilded.Story;

/// <summary>One feat taken at one level. The names are Freeplay's, whose option list the story shares.</summary>
public sealed class LevelPick
{
    public int Level { get; set; }
    public string Slot { get; set; } = "";
    public string Option { get; set; } = "";
}

public sealed class LevelSave
{
    public int Level { get; set; } = 1;
    public int Waiting { get; set; }
    public List<LevelPick> Picks { get; set; } = new();
}

/// <summary>The levels one story hero has gained and the ones still waiting for choices. The level table says what
/// each level asks for. From level 3 the engine picks the skill to raise, and at level 5 the ability boosts.</summary>
public sealed class HeroLevels
{
    /// <summary>In the order the page asks. A skill feat can open an archetype, so it comes first.</summary>
    private static readonly (LevelGrant Grant, string Slot)[] Feats =
    {
        (LevelGrant.ClassFeat, FreeplayOptions.Class), (LevelGrant.SkillFeat, FreeplayOptions.Skill),
        (LevelGrant.FreeArchetypeFeat, FreeplayOptions.Archetype), (LevelGrant.GeneralFeat, FreeplayOptions.General),
    };

    private readonly PF2eCharacter _hero;
    private readonly List<LevelPick> _taken = new();

    public HeroLevels(PF2eCharacter hero) => _hero = hero;

    public int Waiting { get; private set; }
    public int Level => _hero.Stats.Level;

    /// <summary>Leave enough levels waiting to bring the hero to <paramref name="level"/>. A second call for the same level
    /// changes nothing. The player takes the levels in the party menu.</summary>
    /// <returns>True when a new level waits.</returns>
    public bool Reach(int level)
    {
        int waiting = Math.Min(level, LevelUpSchedule.MaxLevel) - Level;
        if (waiting <= Waiting) return false;
        Waiting = waiting;
        return true;
    }

    /// <summary>The feats the next level gives, without the ones that have nothing to choose from.</summary>
    public IReadOnlyList<string> Slots()
    {
        var grants = LevelUpSchedule.GetGrants(Level + 1, _hero.Stats.CharacterClass);
        return Feats.Where(f => grants.HasFlag(f.Grant)).Select(f => f.Slot).Where(s => Options(s, Array.Empty<LevelPick>()).Count > 0).ToList();
    }

    /// <summary>What the hero can take in <paramref name="slot"/>, the newest feats first.</summary>
    /// <param name="picks">What the player has already chosen for this level.</param>
    public IReadOnlyList<FreeplayOption> Options(string slot, IEnumerable<LevelPick> picks)
    {
        var build = new FreeplayBuild
        {
            HeroId = _hero.Id,
            Picks = _taken.Concat(picks).Select(p => new FreeplayPick(p.Level, p.Slot, p.Option)).ToList(),
        };
        int level = Level;
        // Requirements read the hero's level, and the feat belongs to the next one.
        _hero.Stats.Level = level + 1;
        try
        {
            return FreeplayOptions.Eligible(build, new(level + 1, slot), _hero)
                .Where(o => _hero.Features.ActiveFeatures.All(f => f.DisplayName != o.Name))
                .OrderByDescending(o => o.Level).ThenBy(o => o.Name).ToList();
        }
        finally
        {
            _hero.Stats.Level = level;
        }
    }

    public void Take(IReadOnlyList<LevelPick> picks)
    {
        Raise(picks);
        Waiting--;
    }

    public LevelSave Capture() => new() { Level = Level, Waiting = Waiting, Picks = _taken.ToList() };

    /// <summary>Bring a hero who starts the run up to the saved level.</summary>
    public void Restore(LevelSave saved)
    {
        while (Level < saved.Level) Raise(saved.Picks.Where(p => p.Level == Level + 1 && FreeplayOptions.All.Any(o => o.Id == p.Option)).ToList());
        Waiting = saved.Waiting;
    }

    /// <summary>Damage taken stays taken. The new HP comes on top.</summary>
    private void Raise(IReadOnlyList<LevelPick> picks)
    {
        int hp = _hero.Health.CurrentHP, missing = _hero.Health.MaxHP - hp, next = Level + 1;
        LevelUpApplicator.ApplyLevelUp(_hero, Level, next);
        _hero.Features.ResolveAndGrantFeatures();
        foreach (var pick in picks)
        {
            var feat = new LeveledFeature { Level = next, Feature = FreeplayOptions.Find(pick.Option).Factory() };
            if (pick.Slot == FreeplayOptions.Archetype) _hero.Features.AddFreeArchetypeFeat(feat);
            else _hero.Features.AddChosenFeat(feat);
        }
        _hero.Features.ResolveAndGrantFeatures();
        _hero.Health.RecalculateMaxHP();
        _hero.Health.SetCurrentHP(hp <= 0 ? 0 : Math.Max(1, _hero.Health.MaxHP - missing));
        _taken.AddRange(picks);
    }
}
