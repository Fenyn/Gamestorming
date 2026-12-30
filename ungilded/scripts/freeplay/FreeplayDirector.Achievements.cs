using System.Linq;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    public void ShowAchievements(string? selectedId = null)
    {
        var p = Session.Progress;
        var achievements = FreeplayAchievements.For(p);
        int earned = achievements.Count(a => FreeplayAchievements.State(a, p).Earned);
        OpenLibrary();
        _library.Open("Achievements", $"Victories {p.Victories}     Earned {earned} / {achievements.Count}", achievements.Select(a =>
        {
            var state = FreeplayAchievements.State(a, p);
            return new LibraryLine(a.Id, a.Name, $"{state.Current} / {state.Target}", !state.Earned);
        }).ToArray(), selectedId, id =>
        {
            var achievement = achievements.First(a => a.Id == id);
            var state = FreeplayAchievements.State(achievement, p);
            return new(achievement.Name, "", [new("Status", state.Earned ? "Earned" : "In progress"), new("Progress", $"{state.Current} / {state.Target}"), new("Goal", achievement.Goal)],
                [new("Unlocks", string.Join("\n", achievement.Rewards))]);
        });
    }
}
