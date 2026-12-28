using System.Linq;
using Godot;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    public void ShowInstinct(string heroId)
    {
        var p = Session.Progress; var build = p.PreviewBuild(heroId);
        if (FreeplayRoster.Find(heroId).Class != "Barbarian") return;
        CampDetail(FreeplayRoster.Find(heroId).Name, "Barbarian instinct");
        _assembly.Stage.Focus(heroId);
        SetCampBack(() => ShowCharacterFeats(heroId), "Back to loadout");
        var group = new ButtonGroup();
        foreach (string instinct in FreeplayInstincts.Available)
            _assembly.AddChoice(_assembly.Left, RosterFeats.Name(instinct), "", instinct == build.Instinct ? "Assigned" : "Available",
                instinct == build.Instinct, group, () => Guard(() => Preview(instinct)), FreeplayInstincts.Description(instinct));
        Preview(build.Instinct);

        void Preview(string instinct, string? selection = null)
        {
            string choice = FreeplayInstincts.Choice(instinct, selection ?? build.InstinctChoice);
            ClearCampPreview(); CampHeading(_assembly.Right, RosterFeats.Name(instinct)).TooltipText = FreeplayInstincts.Description(instinct);
            var choices = new ButtonGroup();
            bool assigned = instinct == build.Instinct && choice == FreeplayInstincts.Choice(build.Instinct, build.InstinctChoice);
            Button(_assembly.Right, assigned ? "Assigned" : "Assign instinct", () =>
            {
                if (!p.Heroes.Contains(heroId) || p.Run != null) return;
                var replacement = build.Copy(); replacement.Instinct = instinct; replacement.InstinctChoice = choice;
                replacement.Picks.Clear();
                foreach (var pick in build.Picks.OrderBy(pick => pick.Level))
                {
                    var actor = PresetCharacters.BuildFreeplay(replacement, pick.Level);
                    if (FreeplayOptions.Eligible(replacement, new(pick.Level, pick.Slot), actor).Any(option => option.Id == pick.Option)) replacement.Picks.Add(pick);
                }
                p.Builds[heroId] = replacement; Session.PrepareBuilds(); Save(); ShowCharacterFeats(heroId);
            }, tooltip: FreeplayInstincts.Description(instinct), disabled: assigned || !p.Heroes.Contains(heroId) || p.Run != null);
            foreach (string option in FreeplayInstincts.Choices(instinct))
                _assembly.AddChoice(_assembly.Right, FreeplayInstincts.ChoiceName(option), "", "", option == choice, choices,
                    () => Guard(() => Preview(instinct, option)), FreeplayInstincts.ChoiceDescription(instinct, option));
            var preview = build.Copy(); preview.Instinct = instinct; preview.InstinctChoice = choice;
            CampStats(_assembly.Right, PresetCharacters.BuildFreeplay(preview, p.StartingLevel));
        }
    }
}
