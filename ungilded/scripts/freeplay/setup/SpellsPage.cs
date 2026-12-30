using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Classes;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Prepared;
using Ungilded.Data;

namespace Ungilded.Freeplay.Setup;

/// <summary>Spell slots by rank, and the daily choices of a caster.</summary>
public static class SpellsPage
{
    private const string SignatureHover = "A signature spell can be cast from any higher slot at that slot's rank.";
    private const string PicksHover = "Each level adds two spells of any rank you can cast. Each new rank adds one curriculum spell.";

    public static bool Has(PF2eCharacter hero) => hero.Spellcasting is { } casting && (casting.Cantrips.Count > 0 || casting.LeveledSpells.Count > 0)
        || PF2e.Companions.FamiliarBond.For(hero) != null;

    public static IReadOnlyList<SetupSlotGroup> Groups(SetupState state)
    {
        var hero = state.Hero;
        var casting = hero.Spellcasting;
        var groups = new List<SetupSlotGroup>();
        if (casting == null) return FamiliarSlots.Group(state) is { } only ? [only] : groups;
        for (int rank = 0; rank <= casting.HighestSlotRank; rank++)
        {
            int count = FreeplaySpellbook.Assigned(hero, rank).Count, at = rank;
            if (count == 0) continue;
            groups.Add(new(RankName(rank), Enumerable.Range(0, count).Select(slot => new SpellSlot(state, at, slot)).ToArray()) { Columns = 2 });
        }
        var more = new List<SetupSlot>();
        if (state.Session.CampWizardBook(state.HeroId) is ({ } reader, { } book)) more.Add(new BookSlot(state, reader, book));
        if (hero.Features.ActiveFeatures.OfType<SignatureSpellsFeature>().Any())
            for (int rank = 1; rank <= casting.HighestSlotRank; rank++)
                if (FreeplaySpellbook.Assigned(hero, rank).Count > 0) more.Add(Signature(state, hero, rank));
        if (casting.DivineFont is { IsVersatile: true } font) more.Add(Font(state, hero, font.FontMaxSlots));
        if (state.Roster.Class == "Wizard") more.AddRange(Thesis(state, hero));
        if (more.Count > 0) groups.Add(new("Preparation", more));
        if (FamiliarSlots.Group(state) is { } familiar) groups.Add(familiar);
        var focus = casting.LeveledSpells.Where(s => s.Spell.IsFocusSpell).ToArray();
        if (focus.Length > 0) groups.Add(new("Focus spells", []) { Note = $"{casting.MaxFocusPoints} focus", NoteTone = SetupTone.Muted, Columns = 2,
            Idle = focus.Select(s => new SetupItem(s.SpellId, s.ActionName) { Icon = state.SpellIcon(s.SpellId), Hover = s.Description ?? "", Idle = true }).ToArray() });
        return groups;
    }

    public static string RankName(int rank) => rank == 0 ? "Cantrips" : $"Rank {rank}";

    private const string RankSuffix = " (rank ";

    /// <summary>The spell without its rank, which the heading above it shows.</summary>
    internal static string Name(SpellAction spell) => spell.ActionName.Split(RankSuffix)[0];

    public static SetupDetail Describe(SpellAction spell, int rank, int level)
    {
        var card = ActionDetails.ForAction(spell, rank == 0 ? (level + 1) / 2 : rank);
        return new(Name(spell), card.Description)
        {
            Cost = FeatSlot.CostOf(card), Tags = string.Join(", ", card.Traits),
            Facts = card.Fields.Where(f => f.Group is ActionDetailGroup.Targeting or ActionDetailGroup.Effect && f.Value.Length <= FactLength)
                .Select(f => new SetupFact(f.Label, f.Value)).ToArray(),
        };
    }

    /// <summary>A longer value is a sentence, and the text already holds it.</summary>
    private const int FactLength = 28;

    private static OptionSlot Signature(SetupState state, PF2eCharacter hero, int rank)
    {
        var spells = FreeplaySpellbook.Assigned(hero, rank).DistinctBy(FreeplaySpellbook.BaseId).ToArray();
        string? chosen = hero.Spellcasting.GetSignatureSpell(rank) is { } marked ? FreeplaySpellbook.BaseId(marked) : null;
        bool locked = state.Commitment?.Build.Signatures.Any(s => s.Rank == rank) == true;
        SpellAction Find(string id) => spells.First(s => FreeplaySpellbook.BaseId(s) == id);
        return new(state, $"signature:{rank}", "Signature spell")
        {
            Lead = $"Signature {rank}", Meta = RankName(rank), Hover = SignatureHover, Value = chosen == null ? NoChoice : Name(Find(chosen)), Chosen = chosen,
            Options = () => [new("", spells.Select(s => Item(state, s, rank, FreeplaySpellbook.BaseId(s) == chosen)).ToArray())],
            Describe = id => Describe(Find(id), rank, state.Level) with
                { Action = locked ? "Confirmed" : id == chosen ? "Chosen" : "Choose", Enabled = !locked && id != chosen },
            With = id => { var next = state.Build; FreeplaySpellbook.SetSignature(next, rank, id); return next; },
        };
    }

    private const string NoChoice = "None";

    public static SetupItem Item(SetupState state, SpellAction spell, int rank, bool chosen) => new(FreeplaySpellbook.BaseId(spell), Name(spell))
    {
        Icon = state.SpellIcon(spell.SpellId), Cost = FeatSlot.CostOf(ActionDetails.ForAction(spell, Math.Max(1, rank))), Ticked = chosen ? true : null,
    };

    private static OptionSlot Font(SetupState state, PF2eCharacter hero, int slots)
    {
        string Shares(string healing) => $"Heal {healing}, Harm {slots - int.Parse(healing)}";
        return Plain(state, "font", "Divine font", Enumerable.Range(0, slots + 1).Select(n => n.ToString()), Shares, _ => "",
            FreeplayFaith.HealingSlots(state.Build, hero).ToString(), (build, healing) => build.HealingFontSlots = int.Parse(healing));
    }

    /// <summary>The daily choices of the hero's thesis.</summary>
    private static IEnumerable<SetupSlot> Thesis(SetupState state, PF2eCharacter hero)
    {
        var choice = FreeplayWizardChassis.Choice(state.Build);
        var thesis = FreeplayWizardChassis.Thesis(choice);
        if (thesis == ArcaneThesis.ExperimentalSpellshaping
            && FreeplayWizardChassis.DailySpellshapeOptions(state.Level, state.Build, choice) is { Count: > 0 } daily)
            yield return Plain(state, "spellshape", "Spellshape", daily.Select(o => o.Id), id => daily.First(o => o.Id == id).Name,
                id => daily.First(o => o.Id == id).Description, FreeplayWizardChassis.EffectiveOption(choice.DailySpellshapeFeat, daily) ?? "",
                (build, id) => { var next = FreeplayWizardChassis.Choice(build); next.DailySpellshapeFeat = id; build.Wizard = next; });
        if (thesis == ArcaneThesis.StaffNexus)
            yield return Plain(state, "staff", "Staff charge", Enumerable.Range(0, hero.Spellcasting.HighestSlotRank + 1).Select(n => n.ToString()),
                rank => rank == "0" ? NoChoice : $"Rank {rank} spell",
                rank => rank == "0" ? "" : $"Expends your last prepared rank {rank} spell at daily preparations. The staff gains {rank} charges.",
                choice.StaffChargeRank.ToString(),
                (build, rank) => { var next = FreeplayWizardChassis.Choice(build); next.StaffChargeRank = int.Parse(rank); build.Wizard = next; });
    }

    private static OptionSlot Plain(SetupState state, string key, string title, IEnumerable<string> ids, Func<string, string> name, Func<string, string> text,
        string chosen, Action<FreeplayBuild, string> put) => new(state, key, title)
    {
        Lead = title, Value = name(chosen), Chosen = chosen,
        Options = () => [new("", ids.Select(id => new SetupItem(id, name(id)) { Ticked = id == chosen ? true : null }).ToArray())],
        Describe = id => new(name(id), text(id)) { Action = id == chosen ? "Chosen" : "Choose", Enabled = id != chosen },
        With = id => { var next = state.Build; put(next, id); return next; },
    };

    /// <summary>One spell slot. A known spell is confirmed for good; a prepared spell can change before every trip.</summary>
    private sealed class SpellSlot : SetupSlot
    {
        private readonly int _rank, _slot;
        private readonly PF2eCharacter _hero;
        private readonly List<SpellAction> _assigned;
        private readonly Lazy<List<SpellCastAction>> _options;

        public SpellSlot(SetupState state, int rank, int slot) : base(state, $"spell:{rank}:{slot}")
        {
            (_rank, _slot, _hero) = (rank, slot, state.Hero);
            _assigned = FreeplaySpellbook.Assigned(_hero, rank);
            _options = new(() => FreeplaySpellbook.Eligible(_hero, _rank, _slot));
        }

        private SpellAction Spell => _assigned[_slot];
        private bool Prepared => _hero.Spellcasting.IsPreparedCaster;
        private bool Gift => _options.Value.Count == 0;
        public override bool Permanent => !Prepared;
        public override bool Locked => Gift || State.Commitment?.Build.Spells.Any(s => s.Rank == _rank && s.Slot == _slot) == true;
        public override string Title => _rank == 0 ? "Cantrip" : Prepared ? "Prepared spell" : "Known spell";
        public override string Note => _rank == 0 ? "" : RankName(_rank);
        public override string? Current => FreeplaySpellbook.BaseId(Spell);
        public override SetupItem Row => new(Key, Name(Spell)) { Icon = State.SpellIcon(Spell.SpellId) };

        private IReadOnlyList<SpellCastAction> Learnable => _rank < 0 ? [] : State.Session.CampGrantableSpells(State.HeroId)
            .Where(s => _rank == 0 ? s.Spell.IsCantrip : !s.Spell.IsCantrip && s.Spell.SpellLevel <= _rank).ToArray();

        public override IReadOnlyList<SetupSection> Choices(SetupDraft draft)
        {
            var known = _options.Value.Cast<SpellAction>().ToList();
            if (known.All(s => FreeplaySpellbook.BaseId(s) != Current)) known.Insert(0, Spell);
            var sections = new List<SetupSection> { new("", known.OrderByDescending(s => _rank == 0 ? 0 : BaseRank(s)).ThenBy(s => s.ActionName).Select(Known).ToArray()) };
            var learnable = Learnable;
            if (learnable.Count > 0) sections.Add(new("Not in spellbook", learnable.Select(s => Item(State, s, _rank, false)
                with { Tone = SetupTone.Dim, Note = RankNote(s), NoteTone = SetupTone.Dim }).ToArray()));
            return sections;
        }

        private SetupItem Known(SpellAction spell)
        {
            string id = FreeplaySpellbook.BaseId(spell);
            int held = _assigned.Where((s, i) => i != _slot && FreeplaySpellbook.BaseId(s) == id).Count();
            return Item(State, spell, _rank, id == Current) with { Note = held > 0 ? "Prepared" : RankNote(spell) };
        }

        private static int BaseRank(SpellAction spell) => (FreeplayPreparation.Resolve(FreeplaySpellbook.BaseId(spell)) ?? spell).Spell.SpellLevel;
        private string RankNote(SpellAction spell) => _rank > 0 && BaseRank(spell) is var rank && rank < _rank ? RankName(rank) : "";

        private SpellAction Find(string id) => _options.Value.FirstOrDefault(s => FreeplaySpellbook.BaseId(s) == id)
            ?? (id == Current ? Spell : Learnable.First(s => FreeplaySpellbook.BaseId(s) == id));

        private bool InBook(string id) => id == Current || _options.Value.Any(s => FreeplaySpellbook.BaseId(s) == id);

        public override SetupDetail Detail(string choice, SetupDraft draft)
        {
            bool known = InBook(choice), same = choice == Current;
            return Describe(Find(choice), _rank, State.Level) with
            {
                Action = Gift ? "Class spell" : Locked ? "Confirmed" : same ? Prepared ? "Prepared" : "Chosen" : !known ? "Add to spellbook" : Prepared ? "Prepare" : "Choose",
                Enabled = !Locked && !same,
            };
        }

        public override bool Act(string choice, SetupDraft draft)
        {
            if (Locked || choice == Current) return false;
            if (!InBook(choice))
            {
                if (!State.Session.CampAddToSpellbook(State.HeroId, choice)) return false;
                State.Refresh();
                return true;
            }
            var build = State.Build;
            return FreeplaySpellbook.Assign(build, _hero, _rank, _slot, choice) && State.Set(build);
        }
    }

    /// <summary>A wizard's spellbook: what is in it, and the free picks left.</summary>
    private sealed class BookSlot(SetupState state, PF2eCharacter hero, FreeplayWizardBook book) : SetupSlot(state, "book")
    {
        private readonly SpellbookTally _tally = FreeplayPreparation.Tally(book, hero);
        private readonly SpellCastAction[] _in = book.Cantrips.Concat(book.Spells).Concat(book.Learned).Select(FreeplayPreparation.Resolve).OfType<SpellCastAction>().ToArray();
        private int Picks => _tally.CantripsRemaining + _tally.GeneralRemaining;
        private bool Kept(string id) => State.Commitment?.Build.WizardBook is { } locked && FreeplayPreparation.Contains(locked, id) || book.Learned.Contains(id);

        public override string Title => "Spellbook";
        public override string Note => Picks > 0 ? SetupText.Left(Picks) : "";
        public override bool Open => Picks > 0;
        public override string? Current => _in.FirstOrDefault()?.SpellId;
        public override SetupItem Row => new(Key, $"{_in.Length} spells")
            { Lead = Title, Hover = PicksHover, Note = Picks > 0 ? SetupText.Left(Picks) : "", NoteTone = SetupTone.Open };

        public override IReadOnlyList<SetupSection> Choices(SetupDraft draft)
        {
            var school = hero.Spellcasting.SchoolSlotSchool;
            var sections = _in.GroupBy(Rank).OrderBy(g => g.Key).Select(g => new SetupSection(RankName(g.Key), g.OrderBy(s => s.ActionName)
                .Select(s => Item(State, s, g.Key, false) with { Note = PreparedSpellbook.IsCurriculum(school, s) ? "Curriculum" : "" }).ToArray())).ToList();
            var free = State.Session.CampGrantableSpells(State.HeroId);
            if (free.Count > 0) sections.Add(new("Not in spellbook", free.Select(s => Item(State, s, Rank(s), false)
                with { Tone = SetupTone.Dim, Note = RankName(Rank(s)), NoteTone = SetupTone.Dim }).ToArray()));
            return sections;
        }

        private static int Rank(SpellAction spell) => spell.Spell.IsCantrip ? 0 : spell.Spell.SpellLevel;
        private SpellAction Find(string id) => FreeplayPreparation.Resolve(id)!;
        private bool Holds(string id) => _in.Any(s => s.SpellId == id);

        public override SetupDetail Detail(string choice, SetupDraft draft)
        {
            var spell = Find(choice);
            bool holds = Holds(choice), locked = Kept(choice);
            return Describe(spell, Rank(spell), State.Level) with { Action = locked ? "Confirmed" : holds ? "Remove" : "Add to spellbook", Enabled = !locked };
        }

        public override bool Act(string choice, SetupDraft draft)
        {
            if (Kept(choice) || !(Holds(choice) ? State.Session.CampRemoveFromSpellbook(State.HeroId, choice) : State.Session.CampAddToSpellbook(State.HeroId, choice))) return false;
            State.Refresh();
            return true;
        }
    }
}
