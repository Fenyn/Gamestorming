using System.Linq;
using Godot;
using PF2e.Utilities;
using Ungilded.Presets;
using Ungilded.UI;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    public void ShowEmblazon(string heroId)
    {
        if (Session.Progress.Run == null) return;
        var build = Session.Progress.PreviewBuild(heroId);
        var actor = Session.Heroes.FirstOrDefault(h => h.Id == heroId);
        if (actor == null || !FreeplayEmblazon.HasFeat(actor)) return;
        CampDetail(actor.Name, "Emblazon Armament"); _assembly.Stage.Focus(heroId);
        SetCampBack(ShowRun, "Back to run");
        var choices = FreeplayEmblazon.Choices(actor).ToArray(); var group = new ButtonGroup();
        foreach (var choice in choices)
            _assembly.AddChoice(_assembly.Left, choice.Item.ItemName, RosterFeats.Name(choice.Slot),
                EmblazonArmamentRules.IsReligiousSymbol(choice.Item) ? "Emblazoned" : "", choice.Slot == build.Emblazon, group,
                () => Guard(() => Preview(choice.Slot)));
        Preview(choices.Any(choice => choice.Slot == build.Emblazon) ? build.Emblazon : choices.FirstOrDefault().Slot ?? "");

        void Preview(string slot)
        {
            ClearCampPreview(); var item = FreeplayEmblazon.Item(actor, slot);
            CampHeading(_assembly.Right, item?.ItemName ?? "None");
            if (item != null)
            {
                CampFields(_assembly.Right, new("Preparation", "10 min"), new("Duration", "1 year"),
                    new("Effect", slot == "shield" ? "+1 status Hardness for followers of your deity" : "+1 status damage for followers of your deity"));
                if (item.Emblazon is { } mark)
                    CampFields(_assembly.Right, new DetailFieldValue("Symbol", mark.DeityId), new DetailFieldValue("Remaining", $"{mark.RemainingSeconds / 86400:0.#} days"));
            }
            bool busy = Session.Run.Defeated || Session.Run.Drafts.Count > 0 || Session.Run.Current != null && !Session.Run.CurrentResolved;
            Button(_assembly.Right, "Emblazon · 10 min", () => { Session.EmblazonArmament(heroId, slot); Save(); ShowRun(); },
                disabled: busy || item == null);
        }
    }
}
