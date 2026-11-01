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
        CampDetail(FreeplayRoster.Find(initial.HeroId).Name, optionId == "syncretism" ? "Syncretism" : "Splinter Faith");
        SetCampBack(back, "Back"); _assembly.Stage.Focus(initial.HeroId);
        if (optionId == "syncretism")
        {
            var group = new ButtonGroup();
            foreach (string deity in FreeplayFaith.Available.Where(id => id != FreeplayFaith.Normalize(choice.Deity)))
                _assembly.AddChoice(_assembly.Left, FreeplayFaith.Name(deity), "Secondary deity", "",
                    deity == FreeplayFaith.SecondaryDeity(choice)?.DefinitionId, group,
                    () => Guard(() => { choice.SyncreticDeity = deity; choice.SyncreticDomain = ""; PreviewSyncretism(); }));
            PreviewSyncretism();
        }
        else
        {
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
        }

        void PreviewSyncretism()
        {
            ClearCampPreview();
            var secondary = FreeplayFaith.SecondaryDeity(choice);
            if (secondary == null) return;
            CampHeading(_assembly.Right, secondary.DisplayName);
            CampFields(_assembly.Right, new("Favored weapon", secondary.FavoredWeapon.ItemName));
            foreach (var obligation in new[] { ("Edicts", secondary.Edicts), ("Anathema", secondary.Anathema) })
            {
                var label = CampContext(_assembly.Right, obligation.Item1);
                label.TooltipText = obligation.Item2; label.MouseFilter = Control.MouseFilterEnum.Stop;
            }
            var alignments = new ButtonGroup();
            foreach (var alignment in Enum.GetValues<LegacyAlignment>().Where(alignment =>
                FreeplayFaith.Deity(choice).AllowsFollowerAlignment(alignment) && secondary.AllowsFollowerAlignment(alignment)
                && (retraining || alignment == FreeplayFaith.Alignment(initial))))
                _assembly.AddChoice(_assembly.Right, AlignmentLabel(alignment), "Alignment", "",
                    alignment == FreeplayFaith.Alignment(choice), alignments,
                    () => Guard(() => { choice.Alignment = alignment; PreviewSyncretism(); }));
            if (FreeplayDoctrines.Normalize(choice.Doctrine) == "cloistered-cleric")
            {
                CampHeading(_assembly.Right, "Secondary domain"); var domains = new ButtonGroup();
                foreach (var domain in secondary.Domains)
                    _assembly.AddChoice(_assembly.Right, domain.DisplayName, domain.InitialSpell.ActionName, "",
                        domain.DefinitionId == FreeplayFaith.SecondaryDomain(choice)?.DefinitionId, domains,
                        () => Guard(() => { choice.SyncreticDomain = domain.DefinitionId; PreviewSyncretism(); }));
                if (FreeplayFaith.SecondaryDomain(choice) is { } chosen)
                    CampNestedAction(_assembly.Right, ActionDetails.ForSpell(chosen.InitialSpell) with { IsGranted = true });
            }
            var actor = SelectionActor();
            var errors = new SyncretismFeature().GetPrerequisiteErrors(actor).ToArray();
            CampRequirements(_assembly.Right, errors);
            Button(_assembly.Right, "Confirm selection", () => confirm(choice), disabled: errors.Length > 0);
        }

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
