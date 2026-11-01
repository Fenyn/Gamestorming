using System.Linq;
using Godot;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    public void ShowBloodline(string heroId)
    {
        var p = Session.Progress; var build = p.PreviewBuild(heroId);
        if (FreeplayRoster.Find(heroId).Class != "Sorcerer") return;
        CampDetail(FreeplayRoster.Find(heroId).Name, "Sorcerer bloodline");
        _assembly.Stage.Focus(heroId);
        SetCampBack(() => ShowCharacterFeats(heroId), "Back to loadout");
        string current = new SorcererChoice(build.Bloodline, build.BloodlineChoice).BloodlineId;
        var group = new ButtonGroup();
        foreach (string bloodline in FreeplayBloodlines.Available)
            _assembly.AddChoice(_assembly.Left, FreeplayBloodlines.Name(bloodline), "", bloodline == current ? "Assigned" : "Available",
                bloodline == current, group, () => Guard(() => Preview(bloodline)), FreeplayBloodlines.Description(bloodline));
        Preview(current);

        void Preview(string bloodline, string? selection = null)
        {
            string choice = FreeplayBloodlines.Choice(bloodline, selection ?? build.BloodlineChoice);
            ClearCampPreview();
            CampHeading(_assembly.Right, FreeplayBloodlines.Name(bloodline)).TooltipText = FreeplayBloodlines.Description(bloodline);
            bool assigned = bloodline == current && choice == FreeplayBloodlines.Choice(build.Bloodline, build.BloodlineChoice);
            Button(_assembly.Right, assigned ? "Assigned" : "Assign bloodline", () =>
            {
                if (!p.Heroes.Contains(heroId) || p.Run != null) return;
                var replacement = build.Copy(); replacement.Bloodline = bloodline; replacement.BloodlineChoice = choice;
                replacement.Picks.Clear();
                foreach (var pick in build.Picks.OrderBy(pick => pick.Level))
                {
                    var actor = PresetCharacters.BuildFreeplay(replacement, pick.Level);
                    if (FreeplayOptions.Eligible(replacement, new(pick.Level, pick.Slot), actor).Any(option => option.Id == pick.Option)) replacement.Picks.Add(pick);
                }
                p.Builds[heroId] = replacement; Session.PrepareBuilds(); Save(); ShowCharacterFeats(heroId);
            }, tooltip: FreeplayBloodlines.Description(bloodline), disabled: assigned || !p.Heroes.Contains(heroId) || p.Run != null);
            var choices = new ButtonGroup();
            foreach (string option in FreeplayBloodlines.Choices(bloodline))
                _assembly.AddChoice(_assembly.Right, FreeplayBloodlines.ChoiceName(bloodline, option), "", "", option == choice, choices,
                    () => Guard(() => Preview(bloodline, option)), FreeplayBloodlines.ChoiceDescription(bloodline, option));
            var preview = build.Copy(); preview.Bloodline = bloodline; preview.BloodlineChoice = choice;
            CampStats(_assembly.Right, PresetCharacters.BuildFreeplay(preview, p.StartingLevel));
        }
    }
}
