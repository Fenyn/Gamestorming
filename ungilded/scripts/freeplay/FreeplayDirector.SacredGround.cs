using System.Linq;
using Godot;
using PF2e.Utilities;
using Ungilded.UI;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    public void ShowSacredGround(string heroId)
    {
        if (Session.Progress.Run == null || Session.Heroes.FirstOrDefault(hero => hero.Id == heroId) is not { } caster) return;
        var available = SacredGroundActivity.AvailableKinds(caster);
        if (available == SacredGroundKind.None) return;
        var selected = available;
        CampDetail(caster.Name, "Sacred Ground"); _assembly.Stage.Focus(heroId); SetCampBack(ShowRun, "Back to run");
        var group = new ButtonGroup();
        foreach (var kind in new[] { SacredGroundKind.Vitality, SacredGroundKind.Void, SacredGroundKind.Both })
            if ((available & kind) == kind)
                _assembly.AddChoice(_assembly.Left, kind == SacredGroundKind.Both ? "Vitality and void" : kind.ToString(),
                    kind == SacredGroundKind.Vitality ? "Living creatures" : kind == SacredGroundKind.Void ? "Undead and void healing" : "Both healing types",
                    "", selected == kind, group, () => { selected = kind; Preview(); });
        Preview();
        void Preview()
        {
            ClearCampPreview(); CampHeading(_assembly.Right, "Sacred Ground");
            CampFields(_assembly.Right, new DetailFieldValue("Prayer", "1 min"), new DetailFieldValue("Remain", "10 min"),
                new DetailFieldValue("Area", "30 ft burst"), new DetailFieldValue("Recovery", $"{caster.StatProvider.Level} HP"));
            foreach (var hero in Session.Heroes.Where(hero => SacredGroundActivity.Heals(selected, hero)))
                CampFields(_assembly.Right, new DetailFieldValue(hero.Name, $"{hero.Health.CurrentHP}/{hero.Health.MaxHP} HP"));
            Button(_assembly.Right, "Pray and remain · 11 min", () => { Session.UseSacredGround(heroId, selected); Save(); ShowRun(); },
                "Pray continuously for 1 minute, then remain for 10 minutes. Once per 10 minutes. This cannot damage creatures.",
                disabled: !Session.CanUseSacredGround(heroId, selected));
        }
    }
}
