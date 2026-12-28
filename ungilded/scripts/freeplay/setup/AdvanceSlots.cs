using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;
using Ungilded.Content;

namespace Ungilded.Freeplay.Setup;

/// <summary>The four attribute boosts of a level.</summary>
public sealed class BoostSlot(SetupState state, int level) : SetupSlot(state, $"boosts:{level}")
{
    private const string Boosts = "boosts", Full = "■", Empty = "□", NoBoost = "";
    private static readonly AbilityScore[] Scores = Enum.GetValues<AbilityScore>();

    private readonly FreeplayBuild _build = state.Build;
    private readonly AbilityScore[] _suggested = FreeplayAdvances.Suggested(state.Build, level).Boosts;

    private AbilityScore[]? Chosen => FreeplayAdvances.Boosts(_build, level);
    public override bool Permanent => true;
    public override bool Locked => State.Confirmed(level) && State.Commitment!.Build.Boosts.Any(b => b.Level == level);
    public override bool Ticks => true;
    public override bool Open => Chosen == null;
    public override string Title => "Attributes";
    public override string Note => $"Level {level}";
    public override string? Current => Scores[0].ToString();
    public override SetupItem Row => new(Key, Chosen is { } chosen ? string.Join(" ", chosen.Select(Short)) : "Choose")
        { Lead = Title, Tone = Chosen != null ? SetupTone.Plain : SetupTone.Open };

    private static string Short(AbilityScore score) => score.ToString()[..3].ToUpperInvariant();

    private IReadOnlyList<string> Ticked(SetupDraft draft)
        => draft.Has(Boosts) ? draft.All(Boosts) : Chosen?.Select(score => score.ToString()).ToArray() ?? [];

    private FreeplayBuild With(IEnumerable<string> ticked) => FreeplayAdvances.With(_build, level, ticked.Select(Enum.Parse<AbilityScore>).ToArray());

    public override IReadOnlyList<SetupSection> Choices(SetupDraft draft)
    {
        var ticked = Ticked(draft);
        var first = Ungilded.Presets.PresetCharacters.BuildFreeplay(_build, 1);
        var levels = Enumerable.Range(1, State.Level).Where(FreeplayAdvances.HasBoosts).ToArray();
        var before = FreeplayAdvances.Before(_build, level);
        return [new("", Scores.Select(score =>
        {
            bool on = ticked.Contains(score.ToString());
            var cells = levels.Select(n => n == level ? on ? Full : Empty : FreeplayAdvances.Boosts(_build, n)?.Contains(score) == true ? Full : NoBoost);
            int now = Score(before, score);
            return new SetupItem(score.ToString(), score.ToString())
            {
                Cells = [$"{Score(first, score)}", .. cells, $"{(on ? AbilityBoostRules(now) : now)}"], Tone = SetupTone.Plain,
            };
        }).ToArray()) { Cells = ["Level 1", .. levels.Select(n => $"Level {n}"), "Now"], Note = SetupText.Left(FreeplayAdvances.BoostCount - ticked.Count),
            NoteTone = ticked.Count < FreeplayAdvances.BoostCount ? SetupTone.Open : SetupTone.Muted }];
    }

    /// <summary>A boost adds 2 below 18, and 1 from there.</summary>
    private static int AbilityBoostRules(int score) => score >= 18 ? score + 1 : score + 2;

    private static int Score(PF2eCharacter hero, AbilityScore score) => score switch
    {
        AbilityScore.Strength => hero.Stats.Strength, AbilityScore.Dexterity => hero.Stats.Dexterity, AbilityScore.Constitution => hero.Stats.Constitution,
        AbilityScore.Intelligence => hero.Stats.Intelligence, AbilityScore.Wisdom => hero.Stats.Wisdom, _ => hero.Stats.Charisma,
    };

    public override void Tick(string choice, SetupDraft draft)
    {
        if (Locked) return;
        if (!draft.Has(Boosts)) draft.Set(Boosts, Ticked(draft));
        draft.Toggle(Boosts, choice, FreeplayAdvances.BoostCount);
    }

    public override SetupDetail Detail(string choice, SetupDraft draft)
    {
        var ticked = Ticked(draft);
        bool full = ticked.Count == FreeplayAdvances.BoostCount, same = Chosen != null && ticked.ToHashSet().SetEquals(Chosen.Select(s => s.ToString()));
        return new(choice, "")
        {
            Tags = _suggested.Contains(Enum.Parse<AbilityScore>(choice)) ? "Suggested" : "", Facts = Facts(Enum.Parse<AbilityScore>(choice)),
            Action = Locked ? "Confirmed" : same ? "Chosen" : "Choose", Enabled = !Locked && !same && full,
        };
    }

    /// <summary>What a boost to one attribute changes at this level.</summary>
    private IReadOnlyList<SetupFact> Facts(AbilityScore score)
    {
        var was = FreeplayAdvances.Before(_build, level);
        var now = FreeplayAdvances.Before(_build, level);
        var raised = AbilityBoostRules(Score(was, score));
        Raise(now, score, raised);
        now.Health.RecalculateMaxHP();
        var facts = new List<SetupFact> { SetupText.Fact("Score", Score(was, score), raised) };
        void Add(string label, int a, int b, bool signed = true) { if (a != b) facts.Add(SetupText.Fact(label, a, b, signed ? SetupText.Signed : null)); }
        Add("Modifier", Modifier(Score(was, score)), Modifier(raised));
        Add("HP", was.Health.MaxHP, now.Health.MaxHP, signed: false);
        facts.AddRange(GearReading.Changes(GearReading.Of(was), GearReading.Of(now), GearSlot.Weapon)
            .Select(change => new SetupFact(change.Label, change.Was, change.Now, change.Better == false ? -1 : 1)));
        foreach (var save in Enum.GetValues<SavingThrow>()) Add(save.ToString(), StatsCalculator.CalculateSave(was, save), StatsCalculator.CalculateSave(now, save));
        Add("Perception", StatsCalculator.CalculatePerception(was), StatsCalculator.CalculatePerception(now));
        if (was.Spellcasting != null) Add("Spell DC", StatsCalculator.CalculateSpellDC(was), StatsCalculator.CalculateSpellDC(now), signed: false);
        return facts;
    }

    private static int Modifier(int score) => (int)Math.Floor((score - 10) / 2.0);

    private static void Raise(PF2eCharacter hero, AbilityScore score, int value)
    {
        switch (score)
        {
            case AbilityScore.Strength: hero.Stats.Strength = value; break;
            case AbilityScore.Dexterity: hero.Stats.Dexterity = value; break;
            case AbilityScore.Constitution: hero.Stats.Constitution = value; break;
            case AbilityScore.Intelligence: hero.Stats.Intelligence = value; break;
            case AbilityScore.Wisdom: hero.Stats.Wisdom = value; break;
            default: hero.Stats.Charisma = value; break;
        }
    }

    public override bool Act(string choice, SetupDraft draft)
        => !Locked && Ticked(draft).Count == FreeplayAdvances.BoostCount && State.Set(FreeplayBuildEdit.Settle(With(Ticked(draft)), State.Level));
}

/// <summary>The skill increase of a level.</summary>
public sealed class SkillSlot(SetupState state, int level) : SetupSlot(state, $"skill:{level}")
{
    private static readonly Skill[] Skills = Enum.GetValues<Skill>().ToArray();

    private readonly FreeplayBuild _build = state.Build;
    private readonly PF2eCharacter _hero = FreeplayAdvances.Before(state.Build, level);
    private readonly Skill? _suggested = FreeplayAdvances.Suggested(state.Build, level).Skill;

    private Skill? Chosen => FreeplayAdvances.SkillIncrease(_build, level);
    public override bool Permanent => true;
    public override bool Locked => State.Confirmed(level) && State.Commitment!.Build.SkillIncreases.Any(s => s.Level == level);
    public override bool Open => Chosen == null;
    public override string Title => "Skill increase";
    public override string Note => $"Level {level}";
    public override string? Current => (Chosen ?? _suggested ?? Skills[0]).ToString();
    public override SetupItem Row => new(Key, Chosen?.ToString() ?? "Choose") { Lead = Title, Tone = Chosen != null ? SetupTone.Plain : SetupTone.Open };

    public override IReadOnlyList<SetupSection> Choices(SetupDraft draft) => [new("", Skills.Select(skill => new SetupItem(skill.ToString(), skill.ToString())
    {
        Marks = Ranks(_hero.Skills.GetProficiency(skill)), Note = SetupText.Signed(SkillCalculator.CalculateSkillBonus(_hero, skill)),
        Tone = skill == Chosen ? SetupTone.Up : FreeplayAdvances.CanIncrease(_hero, skill, level) ? SetupTone.Plain : SetupTone.Dim,
    }).ToArray()) { Columns = 2 }];

    private static int Ranks(ProficiencyLevel rank) => rank switch
        { ProficiencyLevel.Trained => 1, ProficiencyLevel.Expert => 2, ProficiencyLevel.Master or ProficiencyLevel.Legendary => 3, _ => 0 };

    public override SetupDetail Detail(string choice, SetupDraft draft)
    {
        var skill = Enum.Parse<Skill>(choice);
        bool can = FreeplayAdvances.CanIncrease(_hero, skill, level);
        var was = _hero.Skills.GetProficiency(skill);
        var next = can ? was == ProficiencyLevel.Untrained ? ProficiencyLevel.Trained : was + 2 : was;
        int bonus = SkillCalculator.CalculateSkillBonus(_hero, skill);
        int gain = ProficiencyCalculator.GetBonus(next, level) - ProficiencyCalculator.GetBonus(was, level);
        return new(choice, "")
        {
            Tags = skill == _suggested ? "Suggested" : "",
            Facts = can ? [new("Rank", was.ToString(), next.ToString(), 1), SetupText.Fact("Bonus", bonus, bonus + gain, SetupText.Signed)]
                : [new("Rank", was.ToString()), new("Bonus", SetupText.Signed(bonus))],
            Requirements = can ? [] : [new($"Level {(was == ProficiencyLevel.Expert ? 7 : 15)}", false)],
            Action = Locked ? "Confirmed" : skill == Chosen ? "Chosen" : "Choose", Enabled = !Locked && can && skill != Chosen,
        };
    }

    public override bool Act(string choice, SetupDraft draft)
        => !Locked && State.Set(FreeplayBuildEdit.Settle(FreeplayAdvances.With(_build, level, Enum.Parse<Skill>(choice)), State.Level));
}
