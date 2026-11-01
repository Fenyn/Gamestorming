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

        void Preview(string instinct, string? selection = null, PF2e.Data.DamageType? evolution = null)
        {
            string choice = FreeplayInstincts.Choice(instinct, selection ?? build.InstinctChoice);
            ClearCampPreview(); CampHeading(_assembly.Right, RosterFeats.Name(instinct)).TooltipText = FreeplayInstincts.Description(instinct);
            var choices = new ButtonGroup();
            var secondary = instinct == "elemental" ? FreeplayInstincts.EvolutionDamage(choice, evolution ?? build.ElementalEvolutionDamage) : (PF2e.Data.DamageType?)null;
            bool hasEvolution = instinct == "elemental" && build.Picks.Any(pick => pick.Option == "elemental-evolution");
            bool assigned = instinct == build.Instinct && choice == FreeplayInstincts.Choice(build.Instinct, build.InstinctChoice)
                && (!hasEvolution || secondary == FreeplayInstincts.EvolutionDamage(build.InstinctChoice, build.ElementalEvolutionDamage));
            Button(_assembly.Right, assigned ? "Assigned" : "Assign instinct", () =>
            {
                if (!p.Heroes.Contains(heroId) || p.Run != null) return;
                var replacement = build.Copy(); replacement.Instinct = instinct; replacement.InstinctChoice = choice;
                replacement.ElementalEvolutionDamage = secondary; replacement.Picks.Clear();
                foreach (var pick in build.Picks.OrderBy(pick => pick.Level))
                {
                    var actor = PresetCharacters.BuildFreeplay(replacement, pick.Level);
                    if (FreeplayOptions.Eligible(replacement, new(pick.Level, pick.Slot), actor).Any(option => option.Id == pick.Option)) replacement.Picks.Add(pick);
                }
                p.Builds[heroId] = replacement; Session.PrepareBuilds(); Save(); ShowCharacterFeats(heroId);
            }, tooltip: FreeplayInstincts.Description(instinct), disabled: assigned || !p.Heroes.Contains(heroId) || p.Run != null);
            if (hasEvolution)
            {
                CampHeading(_assembly.Right, "Elemental Evolution");
                var secondaryGroup = new ButtonGroup();
                foreach (var damage in FreeplayInstincts.EvolutionChoices(choice))
                    _assembly.AddChoice(_assembly.Right, damage.ToString(), "Secondary Rage damage", "", damage == secondary, secondaryGroup,
                        () => Guard(() => Preview(instinct, choice, damage)));
                CampHeading(_assembly.Right, "Element");
            }
            foreach (string option in FreeplayInstincts.Choices(instinct))
                _assembly.AddChoice(_assembly.Right, FreeplayInstincts.ChoiceName(instinct, option), "", "", option == choice, choices,
                    () => Guard(() => Preview(instinct, option)), FreeplayInstincts.ChoiceDescription(instinct, option));
            var preview = build.Copy(); preview.Instinct = instinct; preview.InstinctChoice = choice;
            preview.ElementalEvolutionDamage = secondary;
            CampStats(_assembly.Right, PresetCharacters.BuildFreeplay(preview, p.StartingLevel));
        }
    }
}
