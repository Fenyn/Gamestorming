using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Classes;
using PF2e.Data;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    public void ShowWizardSchool(string heroId)
    {
        var p = Session.Progress; var build = p.PreviewBuild(heroId);
        if (FreeplayRoster.Find(heroId).Class != "Wizard") return;
        CampDetail(FreeplayRoster.Find(heroId).Name, "Arcane school");
        _assembly.Stage.Focus(heroId);
        SetCampBack(() => ShowCharacterFeats(heroId), "Back to loadout");
        var saved = FreeplayWizardChassis.Choice(build);
        var group = new ButtonGroup();
        foreach (string school in FreeplayWizardChassis.Schools)
        {
            var entry = WizardSchoolCatalog.Get(school);
            _assembly.AddChoice(_assembly.Left, entry.DisplayName, entry.Source, school == saved.School ? "Assigned" : "Available",
                school == saved.School, group, () => Guard(() => Preview(WithSchool(school))), FreeplayWizardChassis.SchoolDescription(school));
        }
        Preview(saved);

        FreeplayWizardChoice WithSchool(string school)
        {
            var draft = saved.Copy(); draft.School = school; draft.Branch = null;
            return FreeplayWizardChassis.Choice(new FreeplayBuild { Wizard = draft });
        }

        void Preview(FreeplayWizardChoice draft)
        {
            ClearCampPreview();
            CampHeading(_assembly.Right, FreeplayWizardChassis.SchoolName(draft.School)).TooltipText =
                FreeplayWizardChassis.SchoolDescription(draft.School, draft.Branch);
            AssignButton(heroId, build, saved, draft, "Assign school");
            var entry = WizardSchoolCatalog.Get(draft.School);
            if (entry.RequiresBranch)
            {
                CampHeading(_assembly.Right, "Branch"); var branches = new ButtonGroup();
                foreach (var branch in entry.Branches)
                    _assembly.AddChoice(_assembly.Right, branch.DisplayName, "", "", branch.Id == draft.Branch, branches,
                        () => Guard(() => { var next = draft.Copy(); next.Branch = branch.Id; Preview(next); }),
                        FreeplayWizardChassis.BranchDescription(draft.School, branch.Id));
            }
            if (!entry.HasCurriculum)
                FeatChoice("Wizard feat", FreeplayWizardChassis.SchoolFeatOptions(p.StartingLevel), draft.SchoolFeat,
                    id => { var next = draft.Copy(); next.SchoolFeat = id; Preview(next); });
            var preview = build.Copy(); preview.Wizard = draft;
            CampStats(_assembly.Right, PresetCharacters.BuildFreeplay(preview, p.StartingLevel));
        }
    }

    public void ShowWizardThesis(string heroId)
    {
        var p = Session.Progress; var build = p.PreviewBuild(heroId);
        if (FreeplayRoster.Find(heroId).Class != "Wizard") return;
        CampDetail(FreeplayRoster.Find(heroId).Name, "Arcane thesis");
        _assembly.Stage.Focus(heroId);
        SetCampBack(() => ShowCharacterFeats(heroId), "Back to loadout");
        var saved = FreeplayWizardChassis.Choice(build);
        var group = new ButtonGroup();
        foreach (string thesis in FreeplayWizardChassis.Theses)
            _assembly.AddChoice(_assembly.Left, FreeplayWizardChassis.ThesisName(thesis), "", thesis == saved.Thesis ? "Assigned" : "Available",
                thesis == saved.Thesis, group, () => Guard(() => { var next = saved.Copy(); next.Thesis = thesis; Preview(next); }),
                FreeplayWizardChassis.ThesisDescription(thesis));
        Preview(saved);

        void Preview(FreeplayWizardChoice draft)
        {
            ClearCampPreview();
            CampHeading(_assembly.Right, FreeplayWizardChassis.ThesisName(draft.Thesis)).TooltipText =
                FreeplayWizardChassis.ThesisDescription(draft.Thesis);
            AssignButton(heroId, build, saved, draft, "Assign thesis");
            var preview = build.Copy(); preview.Wizard = draft;
            var hero = PresetCharacters.BuildFreeplay(preview, p.StartingLevel);
            var thesis = FreeplayWizardChassis.Thesis(draft);
            if (thesis == ArcaneThesis.ExperimentalSpellshaping)
            {
                FeatChoice("Spellshape feat", FreeplayWizardChassis.SpellshapeOptions(), draft.SpellshapeFeat,
                    id => { var next = draft.Copy(); next.SpellshapeFeat = id; Preview(next); });
                var daily = FreeplayWizardChassis.DailySpellshapeOptions(p.StartingLevel, build, draft);
                if (daily.Count > 0)
                    FeatChoice("Daily spellshape feat", daily, draft.DailySpellshapeFeat,
                        id => { var next = draft.Copy(); next.DailySpellshapeFeat = id; Preview(next); });
            }
            if (thesis == ArcaneThesis.StaffNexus)
            {
                SpellChoice("Staff cantrip", FreeplayWizardChassis.StaffSpellOptions(hero, cantrip: true),
                    draft.StaffCantrip ?? FreeplayWizardChassis.DefaultStaffCantrip, id => { var next = draft.Copy(); next.StaffCantrip = id; Preview(next); });
                SpellChoice("Staff spell", FreeplayWizardChassis.StaffSpellOptions(hero, cantrip: false),
                    draft.StaffSpell ?? FreeplayWizardChassis.DefaultStaffSpell, id => { var next = draft.Copy(); next.StaffSpell = id; Preview(next); });
                CampHeading(_assembly.Right, "Charge"); var ranks = new ButtonGroup();
                int top = hero.Spellcasting?.HighestSlotRank ?? 0;
                for (int rank = 0; rank <= top; rank++)
                {
                    int chosen = rank;
                    _assembly.AddChoice(_assembly.Right, rank == 0 ? "None" : $"Rank {rank} spell", rank == 0 ? "" : $"{rank} charges", "",
                        rank == draft.StaffChargeRank, ranks, () => Guard(() => { var next = draft.Copy(); next.StaffChargeRank = chosen; Preview(next); }),
                        rank == 0 ? "" : $"Expends your last prepared rank {rank} spell at daily preparations. The staff gains {rank} charges.");
                }
            }
            CampStats(_assembly.Right, hero);
        }
    }

    private void AssignButton(string heroId, FreeplayBuild build, FreeplayWizardChoice saved, FreeplayWizardChoice draft, string label)
    {
        var p = Session.Progress;
        bool assigned = FreeplayWizardChassis.Same(saved, draft);
        Button(_assembly.Right, assigned ? "Assigned" : label, () =>
        {
            if (!p.Heroes.Contains(heroId) || p.Run != null) return;
            p.Builds[heroId] = FreeplayWizardChassis.Change(build, draft);
            Session.PrepareBuilds(); Save(); ShowCharacterFeats(heroId);
        }, disabled: assigned || !p.Heroes.Contains(heroId) || p.Run != null);
    }

    private void FeatChoice(string heading, IReadOnlyList<FreeplayOption> options, string? current, Action<string> choose)
    {
        if (options.Count == 0) return;
        CampHeading(_assembly.Right, heading); var group = new ButtonGroup();
        string? effective = FreeplayWizardChassis.EffectiveOption(current, options);
        foreach (var option in options)
            _assembly.AddChoice(_assembly.Right, option.Name, $"Level {option.Level}", "", option.Id == effective, group,
                () => Guard(() => choose(option.Id)), option.Description);
    }

    private void SpellChoice(string heading, IReadOnlyList<PF2e.Actions.SpellCastAction> spells, string current, Action<string> choose)
    {
        CampHeading(_assembly.Right, heading); var group = new ButtonGroup();
        foreach (var spell in spells)
            _assembly.AddChoice(_assembly.Right, spell.ActionName, "", "", spell.SpellId == current, group,
                () => Guard(() => choose(spell.SpellId)), spell.Description ?? "");
    }
}
