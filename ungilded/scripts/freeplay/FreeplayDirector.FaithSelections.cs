using System;
using System.Linq;
using Godot;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting;
using Ungilded.Data;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    private void ShowFaithFeatSelection(FreeplayBuild initial, string optionId, int level, bool retraining,
        Action<FreeplayBuild> confirm, Action back)
    {
        var choice = initial.Copy();
        if (optionId == "splinter-faith") choice.SplinterRetrained = retraining || choice.SplinterRetrained;
        var selected = FreeplayFaith.SelectedDomains(choice).Select(domain => domain.DefinitionId).ToList();
        CampDetail(FreeplayRoster.Find(initial.HeroId).Name, "Splinter Faith");
        SetCampBack(back, "Back"); _assembly.Stage.Focus(initial.HeroId);
        foreach (string id in ClericDomainCatalog.AllIds)
        {
            var domain = ClericDomainCatalog.Create(id);
            var toggle = new CheckButton { Text = domain.DisplayName, ButtonPressed = selected.Contains(id), TooltipText = domain.InitialSpell.Description };
            _assembly.Left.AddChild(toggle);
            toggle.Toggled += enabled => Guard(() =>
            {
                if (enabled && !selected.Contains(id)) selected.Add(id);
                else if (!enabled) selected.Remove(id);
                PreviewSplinter(domain);
            });
        }
        PreviewSplinter(null);

        void PreviewSplinter(DomainDefinition? preview)
        {
            ClearCampPreview();
            choice.SplinterDomains = selected.ToList();
            CampHeading(_assembly.Right, "Domains");
            CampFields(_assembly.Right, new("Selected", $"{selected.Count} / 4"));
            var actor = SelectionActor();
            string? error = SplinterFaithFeature.ValidateSelection(actor, selected.Select(ClericDomainCatalog.Create), level, retraining);
            if (error != null) CampRequirements(_assembly.Right, [error]);
            if (preview != null) CampNestedAction(_assembly.Right, ActionDetails.ForSpell(preview.InitialSpell) with { IsGranted = true });
            Button(_assembly.Right, "Confirm selection", () => confirm(choice), disabled: error != null);
        }

        PF2e.Core.PF2eCharacter SelectionActor()
        {
            var baseBuild = choice.Copy(); baseBuild.Picks.RemoveAll(pick => pick.Option == optionId);
            var actor = PresetCharacters.BuildFreeplay(baseBuild, level);
            FreeplayFaithSelections.Configure(actor, choice, retraining);
            return actor;
        }
    }
}
