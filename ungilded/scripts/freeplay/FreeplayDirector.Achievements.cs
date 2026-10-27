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
        var achievements = FreeplayAchievements.All;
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
            if (achievement.HeroId != null) Button(_assembly.Right, "View character", () =>
            {
                _selectedHero = achievement.HeroId; ShowRoster();
                SetCampBack(() => ShowAchievements(achievement.Id), "Back to achievements");
            });
            if (achievement.OptionIds.Count > 0) Button(_assembly.Right, "View feats", () =>
            {
                var option = FreeplayOptions.Find(achievement.OptionIds[0]);
                ShowUnlockChoices(option.Slot, option.Id);
                SetCampBack(() => ShowAchievements(achievement.Id), "Back to achievements");
            });
        }
    }

    private void CampAchievement(Node parent, FreeplayAchievement? achievement, Action back)
    {
        if (achievement == null) return;
        Button(parent, "View achievement", () =>
        {
            ShowAchievements(achievement.Id);
            SetCampBack(back, "Back");
        }, achievement.Name);
    }
}
