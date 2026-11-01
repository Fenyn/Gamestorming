using System.Linq;
using Godot;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    private void ShowRetraining(string? heroId = null)
    {
        foreach (var column in new[] { _left, _middle, _right }) ClearCampRows(column);
        ResetRunBrowseScrolls();
        CampHeading(_left, "Retraining");
        var builds = Session.Run.Party.Where(b => b.Picks.Count > 0).ToArray();
        var selected = builds.FirstOrDefault(b => b.HeroId == heroId) ?? builds.FirstOrDefault();
        var people = new ButtonGroup();
        foreach (var build in builds)
            _assembly.AddChoice(_left, FreeplayRoster.Find(build.HeroId).Name, FreeplayOptions.Find(build.Picks[^1].Option).Name,
                "", build == selected, people, () => Guard(() => ShowRetraining(build.HeroId)));
        if (selected == null) { CampContext(_middle, "No assigned feats"); return; }
        var pick = selected.Picks[^1];
        var candidate = selected.Copy(); candidate.Picks.RemoveAt(candidate.Picks.Count - 1);
        var hero = PresetCharacters.BuildFreeplay(candidate, pick.Level);
        hero.BuildChoices.FaithRetrainingAllowed = true;
        var slot = new FreeplaySlot(pick.Level, pick.Slot);
        var eligible = FreeplayOptions.Eligible(candidate, slot, hero).Select(o => o.Id).ToHashSet();
        var chosen = candidate.Picks.Where(p => p.Level <= pick.Level).Select(p => p.Option).ToHashSet();
        var options = FreeplayOptions.ForSlot(slot).Where(o => o.Heroes.Length == 0 || o.Heroes.Contains(selected.HeroId))
            .OrderBy(o => o.Level).ThenBy(o => o.Name).ToArray();
        CampContext(_middle, $"Level {pick.Level} / {pick.Slot}");
        var group = new ButtonGroup();
        CampBrowseSections(_middle, options, option => option.Id == pick.Option || eligible.Contains(option.Id), option =>
            _assembly.AddChoice(_middle, option.Name, $"Level {option.Level}", option.Id == pick.Option ? "Assigned"
                : eligible.Contains(option.Id) ? "Available" : "Requires", option.Id == pick.Option, group,
                () => Guard(() => Preview(option)), option.Description, option.Id == pick.Option));
        var initial = options.FirstOrDefault(o => o.Id == pick.Option) ?? options.FirstOrDefault();
        if (initial != null) Preview(initial);
        void Preview(FreeplayOption option)
        {
            ClearCampRows(_right);
            GetNode<ScrollContainer>("%Right").ScrollVertical = 0;
            CampHeading(_right, option.Name);
            CampContext(_right, "This expedition");
            CampFields(_right, new("This slot", option.Id == pick.Option ? "Assigned" : eligible.Contains(option.Id) ? "Available" : "Unavailable"));
            var missing = FreeplayOptionRequirements.Check(option, hero, chosen).Where(r => !r.Met)
                .Select(r => r.Label == $"Level {option.Level}" ? $"Level {option.Level}+ feat slot" : r.Label).ToList();
            if (chosen.Contains(option.Id)) missing.Add("Already assigned in an earlier slot");
            CampRequirements(_right, missing);
            bool reselectMagic = option.Id == pick.Option && option.Id == "minor-magic";
            bool reselectEvolution = option.Id == pick.Option && option.Id == "elemental-evolution";
            bool reselectFaith = option.Id == pick.Option && FreeplayFaithSelections.RequiresChoice(option.Id);
            Button(_right, reselectFaith ? "Change selection" : reselectMagic ? "Change cantrips" : reselectEvolution ? "Change damage type" : option.Id == pick.Option ? "Assigned" : "Retrain", () =>
            {
                if (option.Id == pick.Option && !reselectMagic && !reselectEvolution && !reselectFaith || !eligible.Contains(option.Id)) return;
                void Retrain(FreeplayMinorMagicChoice? magic)
                { if (Session.Retrain(selected.HeroId, option.Id, magic)) { Save(); ShowRun(); } }
                if (option.Id == "minor-magic") ShowMinorMagicSelection(selected.HeroId, selected.MinorMagic,
                    Retrain, () => { ShowRun(); ShowRetraining(selected.HeroId); });
                else if (option.Id == "elemental-evolution") ShowEvolutionSelection(selected, damage =>
                { if (Session.Retrain(selected.HeroId, option.Id, null, damage)) { Save(); ShowRun(); } }, () => { ShowRun(); ShowRetraining(selected.HeroId); });
                else if (FreeplayFaithSelections.RequiresChoice(option.Id)) ShowFaithFeatSelection(candidate, option.Id, pick.Level, true,
                    choice => { if (Session.Retrain(selected.HeroId, option.Id, null, null, choice)) { Save(); ShowRun(); } },
                    () => { ShowRun(); ShowRetraining(selected.HeroId); });
                else Retrain(null);
            }, "Replace the most recent feat on one character. This consumes the retraining visit.",
                option.Id == pick.Option && !reselectMagic && !reselectEvolution && !reselectFaith || !eligible.Contains(option.Id));
            CampFields(_right, new("Starting loadouts", Session.Progress.Unlocked.Contains(option.Id) ? "Unlocked" : "Locked"));
            CampContext(_right, "Starting loadout unlocks").TooltipText = "Starting loadout unlocks do not restrict expedition feat choices or retraining.";
            _right.AddChild(new HSeparator());
            CampOption(_right, option);
        }
    }
}
