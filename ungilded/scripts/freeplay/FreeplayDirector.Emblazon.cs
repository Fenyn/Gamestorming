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
        var progress = Session.Progress; bool inRun = progress.Run != null; var build = progress.PreviewBuild(heroId);
        var actor = inRun ? Session.Heroes.FirstOrDefault(h => h.Id == heroId) : PresetCharacters.BuildFreeplay(build, progress.StartingLevel);
        if (actor == null || !FreeplayEmblazon.HasFeat(actor)) return;
        CampDetail(actor.Name, "Emblazon Armament"); _assembly.Stage.Focus(heroId);
        SetCampBack(() => { if (inRun) ShowRun(); else ShowCharacterFeats(heroId); }, inRun ? "Back to run" : "Back to loadout");
        var choices = FreeplayEmblazon.Choices(actor).ToArray(); var group = new ButtonGroup();
        if (!inRun) _assembly.AddChoice(_assembly.Left, "None", "", build.Emblazon == "" ? "Assigned" : "", build.Emblazon == "", group,
            () => Guard(() => Preview("")));
        foreach (var choice in choices)
            _assembly.AddChoice(_assembly.Left, choice.Item.ItemName, RosterFeats.Name(choice.Slot),
                EmblazonArmamentRules.IsReligiousSymbol(choice.Item) ? "Emblazoned" : "", choice.Slot == build.Emblazon, group,
                () => Guard(() => Preview(choice.Slot)));
        Preview(choices.Any(choice => choice.Slot == build.Emblazon) ? build.Emblazon : inRun ? choices.FirstOrDefault().Slot ?? "" : "");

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
            bool busy = inRun && (Session.Run.Defeated || Session.Run.Drafts.Count > 0 || Session.Run.Current != null && !Session.Run.CurrentResolved);
            Button(_assembly.Right, inRun ? "Emblazon · 10 min" : slot == build.Emblazon ? "Assigned" : "Assign armament", () =>
            {
                if (inRun) { Session.EmblazonArmament(heroId, slot); Save(); ShowRun(); return; }
                if (progress.Run != null || !progress.Heroes.Contains(heroId)) return;
                var replacement = build.Copy(); replacement.Emblazon = slot; progress.Builds[heroId] = replacement;
                Session.PrepareBuilds(); Save(); ShowCharacterFeats(heroId);
            }, disabled: busy || inRun && item == null || !inRun && (slot == build.Emblazon || !progress.Heroes.Contains(heroId)));
        }
    }
}
