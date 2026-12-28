using System.Linq;
using Godot;

namespace Ungilded.Freeplay;

/// <summary>The map's Prepare screen for a fighter: today's feat of Combat Flexibility.</summary>
public partial class FreeplayDirector
{
    internal void ShowDailyFeat(string heroId, string? selected = null)
    {
        Clear(); PresentRunStats(Session.Run);
        ResetRunBrowseScrolls();
        _heading.Text = "Prepare";
        PrimaryButton("Map", ShowRun);
        var hero = Session.Heroes.FirstOrDefault(h => h.Id == heroId);
        if (!FreeplayFlexibility.Applies(hero)) { _rightColumn.Visible = false; return; }
        var build = Session.Run.Party.First(b => b.HeroId == heroId);
        bool open = Session.PreparationOpenFor(heroId);
        var options = Session.DailyFeats(heroId);
        var today = FreeplayFlexibility.Today(build, hero!.Stats.Level);

        CampHeading(_left, hero.Name);
        CampContext(_left, open ? "Daily preparations" : "Prepared");
        CampHeading(_middle, "Combat Flexibility").TooltipText = FreeplayFlexibility.Hover;
        var lit = options.FirstOrDefault(option => option.Id == selected) ?? today;
        var group = new ButtonGroup();
        foreach (var option in options)
            _assembly.AddChoice(_middle, option.Name, $"Level {option.Level}", option.Id == today?.Id ? "Today" : "", option.Id == lit?.Id, group,
                () => Guard(() => ShowDailyFeat(heroId, option.Id)), option.Description).Name = $"DailyFeat_{option.Id}";

        ClearCampRows(_right);
        if (lit == null) { _rightColumn.Visible = false; return; }
        CampHeading(_right, lit.Name);
        CampContext(_right, lit.Description);
        bool chosen = lit.Id == today?.Id;
        Button(_right, chosen ? "Chosen" : "Choose", () => { if (Session.SetDailyFeat(heroId, lit.Id)) Save(); ShowDailyFeat(heroId, lit.Id); },
            open ? "" : "The feat changes during daily preparations, after a rest.", !open || chosen);
    }
}
