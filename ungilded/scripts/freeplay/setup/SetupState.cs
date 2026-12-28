using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using Ungilded.Presets;
using Ungilded.UI;

namespace Ungilded.Freeplay.Setup;

/// <summary>The hero being set up, and the save behind the party screen. Built heroes are kept until their build changes.</summary>
public sealed class SetupState(FreeplaySession session, ItemIconCatalog items, SpellIconCatalog spells)
{
    private readonly Dictionary<string, PF2eCharacter> _built = new();
    private readonly Dictionary<string, int> _open = new();

    public event Action? Changed;

    public FreeplaySession Session => session;
    public FreeplayProgress Progress => session.Progress;
    public FreeplayHeroState Standing => session.HeroState;
    public string HeroId { get; set; } = session.Progress.Party.FirstOrDefault() ?? "player";

    public FreeplayHero Roster => FreeplayRoster.Find(HeroId);
    public FreeplayBuild Build => Progress.PreviewBuild(HeroId);
    public int Level => Standing.Level(HeroId);
    public PF2eCharacter Hero => HeroOf(HeroId);
    public int Points => Progress.Points;
    public FreeplayCommitment? Commitment => Progress.Commitments.GetValueOrDefault(HeroId);

    private const string ShieldIcon = "steel-shield";

    /// <summary>The same save, turned to another hero.</summary>
    public SetupState For(string heroId) => new(session, items, spells) { HeroId = heroId };

    public Texture2D? ItemIcon(string id) => items.Icons.GetValueOrDefault(FreeplayEquipment.IsShieldSelection(id) ? ShieldIcon : id);
    public Texture2D? SpellIcon(string id) => spells.ForSpell(id);

    public PF2eCharacter HeroOf(string heroId) => _built.TryGetValue(heroId, out var hero) ? hero
        : _built[heroId] = PresetCharacters.BuildFreeplay(Progress.PreviewBuild(heroId), Standing.Level(heroId));

    /// <summary>The hero as another build would make them.</summary>
    public PF2eCharacter With(FreeplayBuild build) => PresetCharacters.BuildFreeplay(build, Standing.Level(build.HeroId));

    public bool Confirmed(int level) => Commitment is { } commitment && commitment.Level >= level;

    /// <summary>How many choices a hero can make now and has not made.</summary>
    public int OpenChoices(string heroId)
    {
        if (_open.TryGetValue(heroId, out int count)) return count;
        var build = Progress.PreviewBuild(heroId);
        int level = Standing.Level(heroId);
        count = FreeplayReadiness.UnassignedChoices(build, level, Progress.Unlocked);
        for (int n = 2; n <= level; n++)
        {
            if (FreeplayAdvances.HasBoosts(n) && FreeplayAdvances.Boosts(build, n) == null) count++;
            if (FreeplayAdvances.HasSkillIncrease(HeroOf(heroId), n) && FreeplayAdvances.SkillIncrease(build, n) == null) count++;
        }
        return _open[heroId] = count;
    }

    /// <summary>Save a build. False when it touches a confirmed choice or uses something locked.</summary>
    public bool Set(FreeplayBuild build)
    {
        if (!Progress.SetBuild(build)) return false;
        Refresh();
        return true;
    }

    public bool Learn(string key)
    {
        if (!Progress.Buy(key, session.Rules)) return false;
        Refresh();
        return true;
    }

    /// <summary>Drop what was read from the save, and have the save written.</summary>
    public void Refresh()
    {
        _built.Clear();
        _open.Clear();
        Changed?.Invoke();
    }

    /// <summary>The price or the story source of a locked option, for the end of its row.</summary>
    public string SourceNote(string key)
    {
        var source = FreeplayUnlocks.Source(key, session.Rules, session.Progress);
        return source.Points is { } points ? $"{points} points" : source.StoryLabel;
    }

    /// <summary>The button of a locked option.</summary>
    public (string Action, bool Enabled) Lesson(string key) => FreeplayUnlocks.Source(key, session.Rules, session.Progress).Points is { } points
        ? ($"Learn · {points} points", Points >= points) : ("Not learned", false);
}
