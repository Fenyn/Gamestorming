using System;
using System.Linq;
using Godot;
using Ungilded.UI;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    public void ShowAchievements(string? selectedId = null)
    {
        var p = Session.Progress;
        var achievements = FreeplayAchievements.For(p);
        int earned = achievements.Count(a => FreeplayAchievements.State(a, p).Earned);
        CampDetail("Achievements", $"{earned} / {achievements.Count} earned", true);
        CampHeading(_assembly.Left, "Progress");
        CampFields(_assembly.Left, new("Victories", p.Victories.ToString()), new DetailFieldValue("Earned", $"{earned} / {achievements.Count}"));
        CampContext(_assembly.Middle, "Milestones");
        var selected = achievements.FirstOrDefault(a => a.Id == selectedId) ?? achievements.FirstOrDefault();
        var group = new ButtonGroup();
        foreach (var achievement in achievements)
        {
            var state = FreeplayAchievements.State(achievement, p);
            _assembly.AddChoice(_assembly.Middle, achievement.Name, $"{state.Current} / {state.Target}",
                state.Earned ? "Earned" : "In progress", achievement == selected, group,
                () => Guard(() => Preview(achievement)), acquired: state.Earned);
        }
        if (selected != null) Preview(selected);
        void Preview(FreeplayAchievement achievement)
        {
            var state = FreeplayAchievements.State(achievement, p);
            ClearCampPreview();
            CampHeading(_assembly.Right, achievement.Name);
            CampFields(_assembly.Right, new("Status", state.Earned ? "Earned" : "In progress"),
                new("Progress", $"{state.Current} / {state.Target}"), new("Goal", achievement.Goal));
            _assembly.Right.AddChild(new HSeparator());
            CampFields(_assembly.Right, new("Unlocks", string.Join("\n", achievement.Rewards)));
        }
    }
}
