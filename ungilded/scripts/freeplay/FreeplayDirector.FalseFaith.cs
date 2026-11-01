using System.Linq;
using Godot;
using PF2e.Utilities;
using Ungilded.UI;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    public void ShowFalseFaith(string heroId)
    {
        if (Session.Progress.Run == null || Session.Heroes.FirstOrDefault(h => h.Id == heroId) is not { } hero || !FalseFaithRules.HasFeature(hero)) return;
        CampDetail(hero.Name, "False Faith"); _assembly.Stage.Focus(heroId); SetCampBack(ShowRun, "Back to run");
        var selected = FalseFaithRules.ActiveDeityId(hero) ?? FreeplaySymbols.Deities.First(d => d.DefinitionId != FalseFaithRules.DroskarId).DefinitionId;
        var group = new ButtonGroup();
        foreach (var deity in FreeplaySymbols.Deities)
            _assembly.AddChoice(_assembly.Left, deity.DisplayName, deity.DefinitionId == FalseFaithRules.DroskarId ? "True faith" : "Alternate faith",
                deity.DefinitionId == FalseFaithRules.ActiveDeityId(hero) ? "Prepared" : "", deity.DefinitionId == selected, group,
                () => { selected = deity.DefinitionId; Preview(); });
        Preview();
        void Preview()
        {
            ClearCampPreview(); CampHeading(_assembly.Right, FreeplaySymbols.Name(selected));
            CampFields(_assembly.Right, new DetailFieldValue("Prayer", "1 h"),
                new DetailFieldValue("Prepared", FreeplaySymbols.Name(FalseFaithRules.ActiveDeityId(hero))),
                new DetailFieldValue("Prayers", FreeplaySymbols.Name(hero.BuildChoices.DivinePrayerDeityId)),
                new DetailFieldValue("Divine focus", FreeplaySymbols.Name(hero.BuildChoices.DivineFocusDeityId)));
            if (selected != FalseFaithRules.DroskarId)
                Button(_assembly.Right, "Pray · 1 h", () => { Session.UseFalseFaith(heroId, selected); Save(); ShowFalseFaith(heroId); },
                    "Droskar answers prayers addressed to this deity. Replaces the previous alternate faith.", !Session.CanUseFalseFaith(heroId, selected));
            bool allowed = ReligiousSymbolRules.PermitsDeity(hero, selected);
            Button(_assembly.Right, "Use symbol and prayers", () => { Session.SelectDivinePresentation(heroId, selected, true, true); Save(); ShowFalseFaith(heroId); },
                "Hold this deity's wooden symbol in the off hand and name the deity when casting divine spells.", !allowed || !FreeplaySymbols.CanEquip(hero, selected));
            Button(_assembly.Right, "Use prayers only", () => { Session.SelectDivinePresentation(heroId, selected, false, true); Save(); ShowFalseFaith(heroId); },
                "Name this deity when casting divine spells. A spell that requires a religious symbol still needs one.", !allowed);
        }
    }
}
