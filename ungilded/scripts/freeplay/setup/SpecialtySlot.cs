using System.Collections.Generic;
using System.Linq;
using PF2e.Classes;
using PF2e.Data;
using Ungilded.Content;
using Ungilded.Presets;

namespace Ungilded.Freeplay.Setup;

/// <summary>A class choice of level 1: racket, instinct, doctrine, god, bloodline, school or thesis.</summary>
public sealed class SpecialtySlot(SetupState state, FreeplaySpecialtyKind kind) : SetupSlot(state, $"specialty:{kind}")
{
    private const string Skill = "skill", Kind = "kind", Domain = "domain", Font = "font", Vow = "vow", Branch = "branch", Feat = "feat",
        Spellshape = "spellshape", StaffCantrip = "staff-cantrip", StaffSpell = "staff-spell";

    private readonly FreeplayBuild _build = state.Build;

    public override bool Permanent => true;
    public override bool Locked => State.Confirmed(1);
    public override string Title => Label;
    public override string Note => "Level 1";
    public override string? Current => FreeplaySpecialties.Current(_build, kind).Id;
    public override SetupItem Row => new(Key, FreeplaySpecialties.Name(FreeplaySpecialties.Current(_build, kind)) + Suffix) { Lead = Label };

    private string Label => kind == FreeplaySpecialtyKind.Deity ? "God" : kind.ToString();

    /// <summary>The choice inside the specialty, for the row.</summary>
    private string Suffix
    {
        get
        {
            var picked = Groups(Current!, new SetupDraft()).FirstOrDefault(g => g.Key is Skill or Kind or Branch);
            return picked?.Items.FirstOrDefault(item => item.Ticked == true) is { } item ? $", {item.Text}" : "";
        }
    }

    public override IReadOnlyList<SetupSection> Choices(SetupDraft draft)
    {
        var options = FreeplaySpecialties.Options(kind).ToLookup(option => State.Progress.Unlocked.Contains(option.Key));
        var sections = new List<SetupSection> { new("", options[true].Select(Item).ToArray()) };
        if (options[false].Any()) sections.Add(new("Not learned", options[false].Select(Item).ToArray()));
        return sections;

        SetupItem Item(FreeplaySpecialty option)
        {
            bool open = State.Progress.Unlocked.Contains(option.Key), chosen = option.Id == Current;
            return new(option.Id, FreeplaySpecialties.Name(option))
            {
                Tone = open ? SetupTone.Plain : SetupTone.Dim, Ticked = chosen ? true : null,
                Note = !open ? State.SourceNote(option.Key) : FreeplaySpecialties.Defaults.Contains(option.Key) && !chosen ? "Suggested" : "",
                NoteTone = open ? SetupTone.Muted : SetupTone.Dim,
            };
        }
    }

    public override SetupDetail Detail(string choice, SetupDraft draft)
    {
        var option = new FreeplaySpecialty(kind, choice);
        var build = Apply(option, draft);
        bool open = State.Progress.Unlocked.Contains(option.Key);
        bool same = choice == Current && Same(build);
        var (action, enabled) = Locked ? ("Confirmed", false) : !open ? State.Lesson(option.Key) : same ? ("Chosen", false) : ("Choose", true);
        return new(FreeplaySpecialties.Name(option), FreeplaySpecialties.Description(option, build))
        {
            Groups = open ? Groups(choice, draft) : [], Action = action, Enabled = enabled, Facts = same ? [] : Facts(build),
        };
    }

    private IReadOnlyList<SetupFact> Facts(FreeplayBuild build)
    {
        var next = FreeplayBuildEdit.Settle(build, State.Level);
        var (was, now) = (State.Hero, State.With(next));
        var facts = new List<SetupFact>();
        if (was.Health.MaxHP != now.Health.MaxHP) facts.Add(SetupText.Fact("HP", was.Health.MaxHP, now.Health.MaxHP));
        facts.AddRange(GearReading.Changes(GearReading.Of(was), GearReading.Of(now), GearSlot.Weapon)
            .Select(change => new SetupFact(change.Label, change.Was, change.Now, change.Better == null ? 0 : change.Better.Value ? 1 : -1)));
        var cleared = _build.Picks.Where(pick => !next.Picks.Contains(pick)).Select(pick => FreeplayOptions.Find(pick.Option).Name).ToArray();
        if (cleared.Length > 0) facts.Add(new("Clears", string.Join(", ", cleared), Change: -1));
        return facts;
    }

    public override bool Act(string choice, SetupDraft draft)
    {
        var option = new FreeplaySpecialty(kind, choice);
        if (Locked) return false;
        return State.Progress.Unlocked.Contains(option.Key)
            ? State.Set(FreeplayBuildEdit.Settle(Apply(option, draft), State.Level)) : State.Learn(option.Key);
    }

    private bool Same(FreeplayBuild build) => FreeplaySpecialties.Current(build, kind) == FreeplaySpecialties.Current(_build, kind)
        && (build.MastermindSkill, build.InstinctChoice, build.BloodlineChoice, build.DoctrineDomain, build.Font, FreeplayFaith.Sanctification(build))
            == (_build.MastermindSkill, _build.InstinctChoice, _build.BloodlineChoice, _build.DoctrineDomain, _build.Font, FreeplayFaith.Sanctification(_build))
        && FreeplayWizardChassis.Same(FreeplayWizardChassis.Choice(build), FreeplayWizardChassis.Choice(_build));

    private FreeplayBuild Apply(FreeplaySpecialty option, SetupDraft draft)
    {
        var next = FreeplaySpecialties.With(_build, option);
        if (draft.One(Skill) is { } skill) next.MastermindSkill = System.Enum.Parse<PF2e.Data.Skill>(skill);
        if (draft.One(Kind) is { } choice)
            if (kind == FreeplaySpecialtyKind.Instinct) next.InstinctChoice = choice; else next.BloodlineChoice = choice;
        if (draft.One(Domain) is { } domain) next.DoctrineDomain = domain;
        if (draft.One(Font) is { } font) (next.Font, next.HealingFontSlots) = (System.Enum.Parse<DivineFontType>(font), null);
        if (draft.One(Vow) is { } vow) next.Sanctification = System.Enum.Parse<SanctificationType>(vow);
        if (kind is not (FreeplaySpecialtyKind.School or FreeplaySpecialtyKind.Thesis)) return next;
        var wizard = FreeplayWizardChassis.Choice(next);
        wizard.Branch = draft.One(Branch) ?? wizard.Branch;
        wizard.SchoolFeat = draft.One(Feat) ?? wizard.SchoolFeat;
        wizard.SpellshapeFeat = draft.One(Spellshape) ?? wizard.SpellshapeFeat;
        wizard.StaffCantrip = draft.One(StaffCantrip) ?? wizard.StaffCantrip;
        wizard.StaffSpell = draft.One(StaffSpell) ?? wizard.StaffSpell;
        next.Wizard = wizard;
        return next;
    }

    private IReadOnlyList<SetupGroup> Groups(string choice, SetupDraft draft)
    {
        var build = Apply(new(kind, choice), draft);
        var wizard = FreeplayWizardChassis.Choice(build);
        var groups = new List<SetupGroup>();
        void Add(string key, string heading, IEnumerable<(string Id, string Name, string Hover)> options, string? chosen)
        {
            var items = options.Select(o => new SetupItem(o.Id, o.Name) { Ticked = o.Id == chosen, Hover = o.Hover }).ToArray();
            if (items.Length > 1) groups.Add(new(key, heading, items));
        }
        void AddFeats(string key, string heading, IReadOnlyList<FreeplayOption> options, string? chosen)
            => Add(key, heading, options.Select(o => (o.Id, o.Name, o.Description)), FreeplayWizardChassis.EffectiveOption(chosen, options));
        switch (kind)
        {
            case FreeplaySpecialtyKind.Racket when choice == "mastermind":
                Add(Skill, "Knowledge skill", FreeplayRackets.KnowledgeSkills.Select(s => (s.ToString(), s.ToString(), "")), build.MastermindSkill.ToString()); break;
            case FreeplaySpecialtyKind.Instinct:
                Add(Kind, choice == "dragon" ? "Dragon" : "Animal", FreeplayInstincts.Choices(choice)
                    .Select(c => (c, FreeplayInstincts.ChoiceName(c), FreeplayInstincts.ChoiceDescription(choice, c))), build.InstinctChoice); break;
            case FreeplaySpecialtyKind.Bloodline:
                Add(Kind, "Kind", FreeplayBloodlines.Choices(choice)
                    .Select(c => (c, FreeplayBloodlines.ChoiceName(choice, c), FreeplayBloodlines.ChoiceDescription(choice, c))), FreeplayBloodlines.Choice(choice, build.BloodlineChoice)); break;
            case FreeplaySpecialtyKind.Doctrine when choice == "cloistered-cleric":
                Add(Domain, "Domain", FreeplayFaith.Domains(build).Select(id => PF2e.Spellcasting.ClericDomainCatalog.Create(id))
                    .Select(d => (d.DefinitionId, d.DisplayName, d.InitialSpell.Description ?? "")), FreeplayFaith.Domain(build, build.DoctrineDomain)); break;
            case FreeplaySpecialtyKind.Deity:
                Add(Font, "Divine font", FreeplayFaith.Deity(build).AllowedFonts.Select(f => (f.ToString(), f.ToString(), "")), FreeplayFaith.Font(build).ToString());
                Add(Vow, "Sanctification", FreeplayFaith.Sanctifications(build).Select(s => (s.ToString(), s.ToString(), "")), FreeplayFaith.Sanctification(build).ToString()); break;
            case FreeplaySpecialtyKind.School:
                var school = WizardSchoolCatalog.Get(choice);
                if (school.RequiresBranch) Add(Branch, "Branch", school.Branches
                    .Select(b => (b.Id, b.DisplayName, FreeplayWizardChassis.BranchDescription(choice, b.Id))), wizard.Branch);
                if (!school.HasCurriculum) AddFeats(Feat, "Wizard feat", FreeplayWizardChassis.SchoolFeatOptions(State.Level), wizard.SchoolFeat);
                break;
            case FreeplaySpecialtyKind.Thesis:
                var thesis = FreeplayWizardChassis.Thesis(wizard);
                if (thesis == ArcaneThesis.ExperimentalSpellshaping)
                    AddFeats(Spellshape, "Spellshape feat", FreeplayWizardChassis.SpellshapeOptions(), wizard.SpellshapeFeat);
                if (thesis != ArcaneThesis.StaffNexus) break;
                Add(StaffCantrip, "Staff cantrip", FreeplayWizardChassis.StaffSpellOptions(State.Hero, cantrip: true)
                    .Select(s => (s.SpellId, s.ActionName, s.Description ?? "")), wizard.StaffCantrip ?? FreeplayWizardChassis.DefaultStaffCantrip);
                Add(StaffSpell, "Staff spell", FreeplayWizardChassis.StaffSpellOptions(State.Hero, cantrip: false)
                    .Select(s => (s.SpellId, s.ActionName, s.Description ?? "")), wizard.StaffSpell ?? FreeplayWizardChassis.DefaultStaffSpell);
                break;
        }
        return groups;
    }
}
