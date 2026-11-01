using System.Linq;
using Godot;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    public void ShowCamp()
    {
        Clear(); _runScreen.Visible = false; _assembly.SetActive(true);
        _assembly.Present(Session.Progress, StartingLevelXp, MaximumLevel, Session.Notice);
    }
    private void CampDetail(string title, string subtitle, bool library = false)
    {
        Clear(); _runScreen.Visible = false; _assembly.SetActive(true);
        _assembly.Detail(title, subtitle, library);
        SetCampBack(ShowCamp, "Back to party");
    }
    public void ShowRoster(int slot = -1)
    {
        var p = Session.Progress;
        CampDetail(slot < 0 ? "Character roster" : $"Choose character / slot {slot + 1:00}",
            $"{p.Heroes.Count} classes unlocked     /     {p.Points} points");
        _assembly.Stage.Focus(_selectedHero);
        CampBrowseSections(_assembly.Left, FreeplayRoster.All, hero => p.Heroes.Contains(hero.Id), hero =>
        {
            var access = FreeplayAccess.Hero(hero, p, HeroCost);
            string status = access.Status;
            _assembly.AddRosterRow(hero, status, hero.Id == _selectedHero, () => Guard(() =>
            {
                _selectedHero = hero.Id; _assembly.Stage.Focus(hero.Id);
                ShowRosterSelection(hero.Id, slot);
            }));
        }, hero => !p.Heroes.Contains(hero.Id));
        ShowRosterSelection(_selectedHero, slot);
    }
    private void ShowRosterSelection(string id, int slot)
    {
        ClearCampPreview();
        var p = Session.Progress; var hero = FreeplayRoster.Find(id);
        var character = PresetCharacters.BuildFreeplay(p.PreviewBuild(id), p.StartingLevel);
        CampHeading(_assembly.Right, hero.Name);
        CampContext(_assembly.Right, $"{hero.Class}   /   Level {p.StartingLevel}");
        var access = FreeplayAccess.Hero(hero, p, HeroCost);
        CampAccess(_assembly.Right, access, access.Owned ? null : () =>
        { if (p.BuyHero(id, HeroCost)) { Session.PrepareBuilds(); Save(); } ShowRoster(slot); });
        CampAchievement(_assembly.Right, FreeplayAchievements.ForHero(hero), () => ShowRoster(slot));
        if (access.Owned)
        {
            if (slot >= 0) Button(_assembly.Right, p.Party.Contains(id) ? "In party" : "Add to party",
                () => ReplacePartyMember(slot, id), disabled: p.Party.Contains(id));
            Button(_assembly.Right, "Edit loadout", () => ShowCharacter(id));
        }
        CampStats(_assembly.Right, character);
    }
    public bool ReplacePartyMember(int slot, string heroId)
    {
        var p = Session.Progress;
        if (slot < 0 || slot > p.Party.Count || slot >= 4 || !p.Heroes.Contains(heroId) || p.Party.Contains(heroId)) return false;
        if (slot == p.Party.Count) p.Party.Add(heroId); else p.Party[slot] = heroId;
        _selectedHero = heroId; Save(); ShowCamp(); return true;
    }
    private void ShowReadyChoice(string heroId)
    {
        var p = Session.Progress;
        var slots = FreeplayReadiness.ActionableSlots(p.PreviewBuild(heroId), p.StartingLevel, p.Unlocked);
        if (slots.Count > 0) ShowBuildChoices(heroId, slots[0]);
        else ShowCharacterFeats(heroId);
    }

    public void ShowCharacterFeats(string heroId)
    {
        _selectedHero = heroId;
        var p = Session.Progress; var h = FreeplayRoster.Find(heroId); var build = p.PreviewBuild(heroId);
        var character = PresetCharacters.BuildFreeplay(build, p.StartingLevel);
        CampDetail(h.Name, $"{h.Class}     /     Level {p.StartingLevel}     /     Starting loadout");
        _assembly.Stage.Focus(heroId);
        CharacterNavigation(heroId, "Feats", character);
        if (h.Class == "Rogue") Button(_assembly.Left, $"Racket\n{RosterFeats.Name(build.Racket)}", () => ShowRacket(heroId));
        if (h.Class == "Barbarian") Button(_assembly.Left, $"Instinct\n{RosterFeats.Name(build.Instinct)}", () => ShowInstinct(heroId));
        if (h.Class == "Sorcerer") Button(_assembly.Left, $"Bloodline\n{FreeplayBloodlines.Label(build)}", () => ShowBloodline(heroId));
        if (h.Class == "Wizard") Button(_assembly.Left, $"School\n{FreeplayWizardChassis.Label(build)}", () => ShowWizardSchool(heroId));
        if (h.Class == "Wizard") Button(_assembly.Left, $"Thesis\n{FreeplayWizardChassis.ThesisName(FreeplayWizardChassis.Choice(build).Thesis)}", () => ShowWizardThesis(heroId));
        if (h.Class == "Cleric") Button(_assembly.Left, $"Doctrine\n{FreeplayDoctrines.Name(build.Doctrine)}", () => ShowDoctrine(heroId));
        if (h.Class == "Cleric") Button(_assembly.Left, $"Faith and font\n{FreeplayFaith.Name(build.Deity)}", () => ShowFaith(heroId));
        if (FreeplayEmblazon.HasFeat(character)) Button(_assembly.Left, "Emblazon Armament", () => ShowEmblazon(heroId));
        if (character.Spellcasting != null && character.Features.ActiveFeatures.OfType<PF2e.RuleEvents.Features.MinorMagicFeature>().Any())
            Button(_assembly.Left, $"Minor Magic\n{character.Spellcasting.PrimaryTradition}", () => ShowMinorMagic(heroId));
        CampHeading(_assembly.Left, "Feats & archetypes");
        var feats = new ButtonGroup();
        var actionable = FreeplayReadiness.ActionableSlots(build, p.StartingLevel, p.Unlocked);
        System.Action? initialPreview = null;
        foreach (var slot in FreeplayOptions.Slots(h.Id, p.StartingLevel, build.Instinct))
        {
            var pick = build.Picks.FirstOrDefault(x => x.Level == slot.Level && x.Slot == slot.Kind);
            var option = pick == null ? null : FreeplayOptions.Find(pick.Option);
            bool ready = actionable.Contains(slot);
            bool selected = ready && initialPreview == null;
            void Preview()
            {
                ClearCampPreview();
                CampContext(_assembly.Right, $"Level {slot.Level}   /   {slot.Kind}");
                if (option != null) CampOption(_assembly.Right, option);
                else CampHeading(_assembly.Right, "Unassigned");
                Button(_assembly.Right, option == null ? "Choose feat" : "Change feat", () => ShowBuildChoices(h.Id, slot));
            }
            _assembly.AddChoice(_assembly.Left, option?.Name ?? "Unassigned", $"L{slot.Level} {slot.Kind}",
                option != null ? "" : ready ? "Choose feat" : "No choices", selected, feats,
                () => Guard(Preview), option?.Description ?? (ready ? "" : "No unlocked feats meet this slot's requirements."));
            if (selected) initialPreview = Preview;
        }
        if (initialPreview != null) { initialPreview(); return; }
        CampHeading(_assembly.Right, "Combat stats");
        CharacterCombatStats(_assembly.Right, character);
        _assembly.Right.AddChild(new HSeparator());
        CampFields(_assembly.Right, new("Armor", ArmorName(build)));
        if (Ungilded.Rules.HealersToolkit.Carries(character)) Text(_assembly.Right, "Healer's toolkit");
    }
}
