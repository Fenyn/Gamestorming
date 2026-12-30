using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Freeplay.Setup;

/// <summary>The choices of a hero, level by level.</summary>
public static class BuildPage
{
    /// <summary>Finished levels fold into one row when the list has more rows than <paramref name="fit"/>.</summary>
    /// <param name="opened">A finished level to keep open.</param>
    public static IReadOnlyList<SetupSlotGroup> Groups(SetupState state, int fit, int? opened)
    {
        int level = state.Level;
        var levels = Enumerable.Range(1, level).Select(n => (Level: n, Slots: Slots(state, n))).Where(l => l.Slots.Count > 0).ToArray();
        bool fold = levels.Sum(l => l.Slots.Count + 1) > fit;
        var groups = levels.Select(l =>
        {
            int left = l.Slots.Count(slot => slot.Open);
            bool confirmed = state.Confirmed(l.Level);
            string note = left > 0 ? SetupText.Left(left) : confirmed ? "Confirmed" : "Done";
            var slots = fold && left == 0 && l.Level != opened ? [new LevelSlot(state, l.Level, l.Slots)] : l.Slots;
            if (slots is [LevelSlot]) return new SetupSlotGroup("", slots);
            return new SetupSlotGroup($"Level {l.Level}", slots) { Note = note, NoteTone = left > 0 ? SetupTone.Open : SetupTone.Muted };
        }).ToList();
        if (DailyFeat(state) is { } daily) groups.Add(new("Daily preparations", [daily]));
        var later = Enumerable.Range(level + 1, System.Math.Max(0, state.Session.Rules.MaxLevel - level)).Select(n => (Level: n, Names: Future(state, n)))
            .Where(l => l.Names.Count > 0).Select(l => new SetupItem($"future:{l.Level}", string.Join(", ", l.Names))
                { Lead = $"Level {l.Level}", Tone = SetupTone.Dim, Idle = true }).ToArray();
        if (later.Length > 0) groups.Add(new("", []) { Idle = later });
        return groups;
    }

    /// <summary>Combat Flexibility: a choice for each day, so confirming the build leaves it open.</summary>
    private static OptionSlot? DailyFeat(SetupState state)
    {
        if (!FreeplayFlexibility.Applies(state.Hero)) return null;
        var options = FreeplayFlexibility.Options(state.Build, state.Level, state.Progress.OpenFor(state.HeroId));
        var today = FreeplayFlexibility.Today(state.Build, state.Level);
        FreeplayOption Find(string id) => options.First(option => option.Id == id);
        return new(state, "daily-feat", "Combat Flexibility")
        {
            Lead = "Daily feat", Hover = FreeplayFlexibility.Hover, Value = today?.Name ?? "None", Chosen = today?.Id,
            Options = () => [new("", options.Select(option => new SetupItem(option.Id, option.Name)
                { Cost = FeatSlot.CostOf(option), Ticked = option.Id == today?.Id ? true : null }).ToArray())],
            Describe = id => new(Find(id).Name, Find(id).Description)
                { Cost = FeatSlot.CostOf(Find(id)), Tags = $"Level {Find(id).Level}", Action = id == today?.Id ? "Chosen" : "Choose", Enabled = id != today?.Id },
            With = id => { var next = state.Build; next.DailyFeat = id; return next; },
        };
    }

    /// <summary>The lowest finished level the hero has not confirmed, when no earlier one waits. The player's own hero has none. A confirmed level returns when a slot in it is filled later.</summary>
    public static int? Confirmable(SetupState state)
    {
        if (state.HeroId == OwnHero.Id) return null;
        for (int level = 1; level <= state.Level; level++)
        {
            var slots = Slots(state, level);
            if (state.Confirmed(level) && !slots.Any(slot => slot.Filled && !slot.Locked)) continue;
            return !state.Confirmed(level) && slots.Any(slot => slot.Open) ? null : level;
        }
        return null;
    }

    public static IReadOnlyList<SetupSlot> Slots(SetupState state, int level)
    {
        var slots = new List<SetupSlot>();
        if (level == 1) slots.AddRange(FreeplaySpecialties.Of(state.HeroId).Select(kind => new SpecialtySlot(state, kind)));
        slots.AddRange(FreeplayOptions.Slots(state.HeroId, state.Level, state.Build.Instinct).Where(slot => slot.Level == level)
            .Select(slot => new FeatSlot(state, slot)).Where(slot => !slot.Bare));
        if (level > 1 && FreeplayAdvances.HasSkillIncrease(state.Hero, level)) slots.Add(new SkillSlot(state, level));
        if (level > 1 && FreeplayAdvances.HasBoosts(level)) slots.Add(new BoostSlot(state, level));
        return slots;
    }

    private static List<string> Future(SetupState state, int level)
    {
        var names = FreeplayOptions.Slots(state.HeroId, level, state.Build.Instinct).Where(slot => slot.Level == level).Select(slot => FeatSlot.Label(slot.Kind)).ToList();
        if (FreeplayAdvances.HasSkillIncrease(state.Hero, level)) names.Add("Skill increase");
        if (FreeplayAdvances.HasBoosts(level)) names.Add("Attributes");
        return names;
    }

    /// <summary>A finished level folded into one row.</summary>
    private sealed class LevelSlot(SetupState state, int level, IReadOnlyList<SetupSlot> slots) : SetupSlot(state, KeyOf(level))
    {
        public override SetupItem Row => new(Key, string.Join(", ", slots.Select(slot => slot.Row.Text))) { Lead = Title, Note = Note, Tone = SetupTone.Muted };
        public override string Title => $"Level {level}";
        public override string Note => State.Confirmed(level) ? "Confirmed" : "Done";
        public override string? Current => slots[0].Key;
        public override IReadOnlyList<SetupSection> Choices(SetupDraft draft) => [new("", slots.Select(slot => slot.Row).ToArray())];
        public override SetupDetail Detail(string choice, SetupDraft draft)
        {
            var slot = slots.First(s => s.Key == choice);
            var detail = slot.Current is { } current ? slot.Detail(current, new()) : new SetupDetail(slot.Title, "");
            return detail with { Groups = [], Action = "Open", Enabled = true };
        }
        public override bool Act(string choice, SetupDraft draft) => true;
    }

    private const string Folded = "level:";
    private static string KeyOf(int level) => $"{Folded}{level}";

    /// <summary>The level a folded row stands for.</summary>
    public static int? LevelOf(string key) => key.StartsWith(Folded) ? int.Parse(key[Folded.Length..]) : null;
}
