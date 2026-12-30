using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Spellcasting;
using PF2e.RuleEvents.Features;
using Ungilded.Data;
using Ungilded.Presets;

namespace Ungilded.Freeplay.Setup;

/// <summary>One feat of the build. Feats that differ in one choice show as one row.</summary>
public sealed class FeatSlot : SetupSlot
{
    private const string Variant = "variant", Domains = "domains";
    private const int SplinterDomains = 4;

    private readonly FreeplaySlot _slot;
    private readonly FreeplayBuild _build, _before;
    private readonly PF2eCharacter _hero;
    private readonly HashSet<string> _eligible, _chosen;
    private readonly FreeplayOption[] _options;
    private readonly FreeplayOption? _pick;

    public FeatSlot(SetupState state, FreeplaySlot slot) : base(state, $"feat:{slot.Level}:{slot.Kind}")
    {
        _slot = slot;
        _build = state.Build;
        _before = FreeplayBuildEdit.Before(_build, slot, state.Level);
        _hero = PresetCharacters.BuildFreeplay(_before, slot.Level);
        _hero.BuildChoices.FaithRetrainingAllowed = true;
        _eligible = FreeplayOptions.Eligible(_before, slot, _hero).Select(option => option.Id).ToHashSet();
        _chosen = _before.Picks.Select(pick => pick.Option).ToHashSet();
        _options = FreeplayOptions.ForSlot(slot).Where(o => o.Heroes.Length == 0 || o.Heroes.Contains(FreeplayRoster.ClassId(state.HeroId))).OrderBy(o => o.Level).ThenBy(o => o.Name).ToArray();
        _pick = _build.Picks.FirstOrDefault(p => p.Level == slot.Level && p.Slot == slot.Kind) is { } pick ? FreeplayOptions.Find(pick.Option) : null;
    }

    public FreeplaySlot Place => _slot;
    /// <summary>The game has no feat for this slot.</summary>
    public bool Bare => _options.Length == 0;
    public override bool Permanent => true;
    public override bool Locked => State.Progress.IsCommitted(State.HeroId, _slot);
    public override bool Filled => _pick != null;
    public override string Title => Label(_slot.Kind);
    public override string Note => $"Level {_slot.Level}";
    public override bool Open => _pick == null && _options.Any(option => Learned(option) && _eligible.Contains(option.Id));
    public override string? Current => _pick != null ? RowOf(_pick) : Suggestion is { } option ? RowOf(option) : _options.FirstOrDefault() is { } first ? RowOf(first) : null;

    private FreeplayOption? Suggestion => FreeplayDefaults.Suggest(State.HeroId,
        _options.Where(option => Learned(option) && _eligible.Contains(option.Id)).ToArray());

    public static string Label(string kind) => kind == FreeplayOptions.Archetype ? "Archetype" : kind;

    public override SetupItem Row => new(Key, _pick?.Name ?? (Open ? "Choose" : "None yet"))
    {
        Lead = Title, Tone = _pick != null ? SetupTone.Plain : Open ? SetupTone.Open : SetupTone.Dim,
        Cost = _pick == null ? null : CostOf(_pick),
    };

    private bool Learned(FreeplayOption option) => State.IsOpen(option.Id);
    private static string RowOf(FreeplayOption option) => FreeplayFamily.Of(option.Id)?.Prefix ?? option.Id;
    private FreeplayOption[] Family(string row) => _options.Where(option => RowOf(option) == row).ToArray();

    public override IReadOnlyList<SetupSection> Choices(SetupDraft draft)
    {
        var rows = _options.GroupBy(RowOf).Select(group => (Row: group.Key, Best: Best(group), Learned: group.Any(Learned)))
            .ToLookup(row => !row.Learned ? 2 : _eligible.Contains(row.Best.Id) || row.Best == _pick ? 0 : 1);
        var suggestion = Suggestion;
        var sections = new List<SetupSection>();
        void Add(string heading, int state)
        {
            if (rows[state].Any()) sections.Add(new(heading, rows[state].Select(row => Item(row.Row, row.Best, state)).ToArray()));
        }
        Add("", 0); Add("Requirement not met", 1); Add(SetupState.LockedWord, 2);
        return sections;

        FreeplayOption Best(IEnumerable<FreeplayOption> family) => family.OrderByDescending(o => o == _pick).ThenByDescending(o => _eligible.Contains(o.Id)).First();

        SetupItem Item(string row, FreeplayOption option, int state) => new(row, FreeplayFamily.Of(option.Id)?.Name ?? option.Name)
        {
            Tone = state == 0 ? SetupTone.Plain : SetupTone.Dim, NoteTone = state == 0 ? SetupTone.Muted : SetupTone.Dim, Cost = CostOf(option),
            Ticked = option == _pick ? true : null,
            Note = state switch
            {
                0 => option == suggestion && option != _pick ? "Suggested" : "",
                1 => _chosen.Contains(option.Id) ? "Taken" : Missing(option).FirstOrDefault() ?? "",
                _ => State.SourceNote(option.Id),
            },
        };
    }

    private IEnumerable<string> Missing(FreeplayOption option) => FreeplayOptionRequirements.Check(option, _hero, _chosen).Where(r => !r.Met).Select(r => r.Label);

    public static SetupCost? CostOf(FreeplayOption option) => CostOf(ActionDetails.ForOption(option).Where((card, n) => n == 0 || card.IsGranted)
        .FirstOrDefault(card => card.Use != ActionUseKind.Passive));

    public static SetupCost? CostOf(ActionDetail? card) => card?.Use switch
    {
        ActionUseKind.Reaction => new(0, Reaction: true),
        _ => card?.CostRange is { } range ? new(range.Least, Most: range.Most) : card?.ActionCost is > 0 and { } cost ? new(cost) : null,
    };

    /// <summary>The option of the lit row, with the variant that is ticked.</summary>
    private FreeplayOption Lit(string row, SetupDraft draft)
    {
        var family = Family(row);
        return family.FirstOrDefault(o => o.Id == draft.One(Variant)) ?? family.FirstOrDefault(o => o == _pick)
            ?? family.FirstOrDefault(o => _eligible.Contains(o.Id)) ?? family[0];
    }

    public override SetupDetail Detail(string choice, SetupDraft draft)
    {
        var option = Lit(choice, draft);
        var family = Family(choice);
        var groups = new List<SetupGroup>();
        if (family.Length > 1 && Learned(option))
            groups.Add(new(Variant, "", family.Select(o => new SetupItem(o.Id, FreeplayFamily.Of(o.Id)!.Variant(o.Id))
            { Ticked = o == option, Hover = o.Description, Tone = _eligible.Contains(o.Id) || o == _pick ? SetupTone.Plain : SetupTone.Dim }).ToArray()));
        string? wrong = null;
        if (FreeplayFaithSelections.RequiresChoice(option.Id) && Learned(option)) groups.Add(Splinter(draft, out wrong));
        bool learned = Learned(option), can = _eligible.Contains(option.Id), changed = groups.Any(g => g.Key == Domains) && draft.Has(Domains);
        var (action, enabled) = Locked ? ("Confirmed", false) : !learned ? (SetupState.LockedWord, false)
            : option == _pick && !changed ? ("Chosen", false) : ("Choose", (can || option == _pick) && wrong == null);
        var cards = ActionDetails.ForOption(option);
        var requirements = FreeplayOptionRequirements.Check(option, _hero, _chosen).Where(r => r.Label != $"Level {option.Level}" || !r.Met).ToList();
        if (_chosen.Contains(option.Id)) requirements.Add(new("Not taken before", false));
        if (wrong != null) requirements.Add(new(wrong, false));
        return new(FreeplayFamily.Of(option.Id)?.Name ?? option.Name, option.Description)
        {
            Cost = CostOf(option), Tags = string.Join(", ", cards[0].Traits), Requirements = requirements, Groups = groups, Action = action, Enabled = enabled,
            Facts = enabled && learned ? Cleared(option) : [],
            Leads = FreeplayOptions.All.Where(o => o.Requires == option.Id && (o.Heroes.Length == 0 || o.Heroes.Contains(FreeplayRoster.ClassId(State.HeroId))))
                .Select(o => $"{o.Name}, level {o.Level}").ToArray(),
        };
    }

    /// <summary>Feats of later slots that need the one this choice replaces.</summary>
    private IReadOnlyList<SetupFact> Cleared(FreeplayOption option)
    {
        if (_pick == null && _build.Picks.All(pick => pick.Option != option.Id)) return [];
        var next = FreeplayBuildEdit.WithPick(_build, _slot, option.Id, State.Level);
        var lost = _build.Picks.Where(pick => (pick.Level, pick.Slot) != (_slot.Level, _slot.Kind) && !next.Picks.Contains(pick))
            .Select(pick => FreeplayOptions.Find(pick.Option).Name).ToArray();
        return lost.Length == 0 ? [] : [new("Clears", string.Join(", ", lost), Change: -1)];
    }

    public override bool Act(string choice, SetupDraft draft)
    {
        if (Locked) return false;
        var option = Lit(choice, draft);
        if (!Learned(option)) return false;
        var build = _build;
        if (FreeplayFaithSelections.RequiresChoice(option.Id)) { build = _build.Copy(); ApplySplinter(build, draft); }
        return State.Set(FreeplayBuildEdit.WithPick(build, _slot, option.Id, State.Level));
    }

    private void ApplySplinter(FreeplayBuild build, SetupDraft draft)
    {
        build.SplinterRetrained |= _slot.Level > 1;
        build.SplinterDomains = Splintered(draft).ToList();
    }

    private IReadOnlyList<string> Splintered(SetupDraft draft)
        => draft.Has(Domains) ? draft.All(Domains) : FreeplayFaith.SelectedDomains(_build).Select(domain => domain.DefinitionId).ToArray();

    private SetupGroup Splinter(SetupDraft draft, out string? wrong)
    {
        if (!draft.Has(Domains)) draft.Set(Domains, Splintered(draft));
        var chosen = Splintered(draft);
        var build = _before.Copy(); ApplySplinter(build, draft);
        var actor = PresetCharacters.BuildFreeplay(build, _slot.Level);
        FreeplayFaithSelections.Configure(actor, build, retraining: true);
        wrong = SplinterFaithFeature.ValidateSelection(actor, chosen.Select(ClericDomainCatalog.Create), _slot.Level, true);
        return new(Domains, "Domains", ClericDomainCatalog.AllIds.Select(ClericDomainCatalog.Create).Select(domain => new SetupItem(domain.DefinitionId, domain.DisplayName)
            { Ticked = chosen.Contains(domain.DefinitionId), Hover = domain.InitialSpell.Description ?? "" }).ToArray()) { Need = SplinterDomains };
    }
}
