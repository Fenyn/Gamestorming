using Godot;
using PF2e.Classes;
using PF2e.Spellcasting;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    public void ShowDoctrine(string heroId)
    {
        if (FreeplayRoster.Find(heroId).Class != "Cleric") return;
        var progress = Session.Progress; var build = progress.PreviewBuild(heroId);
        CampDetail(FreeplayRoster.Find(heroId).Name, "Cleric doctrine"); _assembly.Stage.Focus(heroId);
        SetCampBack(() => ShowCharacterFeats(heroId), "Back to loadout");
        var group = new ButtonGroup();
        foreach (string doctrine in FreeplayDoctrines.Available)
            _assembly.AddChoice(_assembly.Left, FreeplayDoctrines.Name(doctrine), "", doctrine == FreeplayDoctrines.Normalize(build.Doctrine) ? "Assigned" : "Available",
                doctrine == FreeplayDoctrines.Normalize(build.Doctrine), group, () => Guard(() => Preview(doctrine, build.DoctrineDomain)), ClericDoctrineCatalog.Description(doctrine));
        Preview(FreeplayDoctrines.Normalize(build.Doctrine), build.DoctrineDomain);

        void Preview(string doctrine, string domain)
        {
            domain = FreeplayFaith.Domain(build, domain);
            ClearCampPreview(); CampHeading(_assembly.Right, FreeplayDoctrines.Name(doctrine)).TooltipText = ClericDoctrineCatalog.Description(doctrine);
            bool assigned = doctrine == FreeplayDoctrines.Normalize(build.Doctrine)
                && (doctrine != "cloistered-cleric" || domain == FreeplayFaith.Domain(build, build.DoctrineDomain));
            Button(_assembly.Right, assigned ? "Assigned" : "Assign doctrine", () =>
            {
                if (!progress.Heroes.Contains(heroId) || progress.Run != null) return;
                progress.Builds[heroId] = FreeplayDoctrines.Change(build, doctrine, domain, progress.StartingLevel);
                Session.PrepareBuilds(); Save(); ShowCharacterFeats(heroId);
            }, tooltip: ClericDoctrineCatalog.Description(doctrine), disabled: assigned || !progress.Heroes.Contains(heroId) || progress.Run != null);
            if (doctrine == "cloistered-cleric")
            {
                CampHeading(_assembly.Right, "Initial domain"); var domains = new ButtonGroup();
                foreach (string id in FreeplayFaith.Domains(build))
                {
                    var selected = ClericDomainCatalog.Create(id);
                    _assembly.AddChoice(_assembly.Right, selected.DisplayName, selected.InitialSpell.ActionName, "", id == domain,
                        domains, () => Guard(() => Preview(doctrine, id)), selected.InitialSpell.Description);
                }
                CampNestedAction(_assembly.Right, Ungilded.Data.ActionDetails.ForSpell(ClericDomainCatalog.Create(domain).InitialSpell) with { IsGranted = true });
            }
            var preview = FreeplayDoctrines.Change(build, doctrine, domain, progress.StartingLevel);
            CampStats(_assembly.Right, PresetCharacters.BuildFreeplay(preview, progress.StartingLevel));
        }
    }
}
