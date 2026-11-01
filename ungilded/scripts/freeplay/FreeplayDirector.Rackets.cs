using System.Linq;
using Godot;
using Ungilded.Presets;
using PF2e.Data;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    public void ShowRacket(string heroId)
    {
        var p = Session.Progress; var build = p.PreviewBuild(heroId);
        if (FreeplayRoster.Find(heroId).Class != "Rogue") return;
        CampDetail(FreeplayRoster.Find(heroId).Name, "Rogue racket");
        SetCampBack(() => ShowCharacterFeats(heroId), "Back to loadout");
        var group = new ButtonGroup();
        foreach (string racket in FreeplayRackets.Available)
            _assembly.AddChoice(_assembly.Left, RosterFeats.Name(racket), "", racket == build.Racket ? "Assigned" : "Available",
                racket == build.Racket, group, () => Guard(() => Preview(racket)), FreeplayRackets.Description(racket));
        Preview(build.Racket);

        void Preview(string racket, Skill? knowledge = null)
        {
            Skill chosenSkill = knowledge ?? build.MastermindSkill;
            ClearCampPreview(); CampHeading(_assembly.Right, RosterFeats.Name(racket));
            CampContext(_assembly.Right, FreeplayRackets.Description(racket));
            if (racket == "mastermind")
            {
                var skills = new ButtonGroup();
                foreach (var skill in FreeplayRackets.KnowledgeSkills)
                    _assembly.AddChoice(_assembly.Right, skill.ToString(), "Knowledge skill", "", skill == chosenSkill, skills,
                        () => Guard(() => Preview(racket, skill)));
            }
            bool assigned = racket == build.Racket && (racket != "mastermind" || chosenSkill == build.MastermindSkill);
            Button(_assembly.Right, assigned ? "Assigned" : "Assign racket", () =>
            {
                if (!p.Heroes.Contains(heroId) || p.Run != null) return;
                var replacement = build.Copy(); replacement.Racket = racket; replacement.MastermindSkill = chosenSkill; replacement.Picks.Clear();
                foreach (var pick in build.Picks.OrderBy(pick => pick.Level))
                {
                    var actor = PresetCharacters.BuildFreeplay(replacement, pick.Level);
                    if (FreeplayOptions.Eligible(replacement, new(pick.Level, pick.Slot), actor).Any(option => option.Id == pick.Option)) replacement.Picks.Add(pick);
                }
                p.Builds[heroId] = replacement; Session.PrepareBuilds(); Save(); ShowCharacterFeats(heroId);
            }, disabled: assigned || !p.Heroes.Contains(heroId) || p.Run != null);
            var preview = build.Copy(); preview.Racket = racket; preview.MastermindSkill = chosenSkill;
            CampStats(_assembly.Right, PresetCharacters.BuildFreeplay(preview, p.StartingLevel));
        }
    }
}
