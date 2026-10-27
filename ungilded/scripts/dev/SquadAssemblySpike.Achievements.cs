using System.Linq;
using Godot;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private void CheckFreeplayAchievements(FreeplayRules rules)
    {
        var legacy = new FreeplayProgress { Victories = 10, Points = 7 };
        legacy.Achievements.Add("boss-wild");
        var store = new FreeplaySave(ProjectSettings.GlobalizePath(SavePath) + ".achievements");
        store.Write(legacy);
        var loaded = store.Load();
        var wild = FreeplayAchievements.All.Single(achievement => achievement.Id == "boss-wild");
        var ten = FreeplayAchievements.All.Single(achievement => achievement.Id == "ten-victories");
        Check("old save credits ten victories and repairs earned boss rewards", loaded.Heroes.Contains(ten.HeroId!)
            && loaded.Achievements.Contains(ten.Id) && wild.OptionIds.All(loaded.Unlocked.Contains)
            && loaded.Points == 7 && loaded.Blueprints.Count == 0 && !loaded.Achievements.Contains("boss-iron"));
        int points = loaded.Points, armor = loaded.ArmorBlueprints.Count, unlocks = loaded.Unlocked.Count;
        FreeplayAchievements.Reconcile(loaded); FreeplayAchievements.Reconcile(loaded);
        store.Write(loaded); loaded = store.Load();
        Check("achievement reconciliation and reload do not repeat currency or random rewards", loaded.Points == points
            && loaded.ArmorBlueprints.Count == armor && loaded.Blueprints.Count == 0 && loaded.Unlocked.Count == unlocks);
        var beforeThreshold = new FreeplayProgress { Victories = 9 };
        FreeplayAchievements.Reconcile(beforeThreshold);
        var state = FreeplayAchievements.State(ten, beforeThreshold);
        Check("nine victories show nine of ten without awarding Champion", state.Current == 9 && state.Target == 10 && !state.Earned
            && !beforeThreshold.Heroes.Contains(ten.HeroId!) && !beforeThreshold.Achievements.Contains(ten.Id));
        beforeThreshold.Heroes.Add(ten.HeroId!);
        Check("buying Champion does not complete its effort achievement", !FreeplayAchievements.State(ten, beforeThreshold).Earned);
        var progress = new FreeplayProgress { Victories = 9 };
        var session = new FreeplaySession(progress, rules); session.Start(1871);
        session.Run.Current = new(9201, FreeplayNodeKind.Boss, 1, "forest", "wild"); session.Run.CurrentResolved = false;
        int blueprints = progress.Blueprints.Count + progress.ArmorBlueprints.Count;
        session.ResolveCombat(true);
        Check("a real boss victory advances progress and awards the authored feat rewards", progress.Victories == 10
            && wild.OptionIds.Count > 0 && wild.OptionIds.All(progress.Unlocked.Contains)
            && progress.Heroes.Contains(ten.HeroId!) && progress.Achievements.Contains(wild.Id)
            && progress.Achievements.Contains(ten.Id));
        Check("achievement completion preserves the existing boss currency and single blueprint", progress.Points == 4
            && progress.Blueprints.Count + progress.ArmorBlueprints.Count == blueprints + 1);
        int gold = session.Run.Gold; points = progress.Points; unlocks = progress.Unlocked.Count;
        blueprints = progress.Blueprints.Count + progress.ArmorBlueprints.Count;
        session.ResolveCombat(true); store.Write(progress);
        var resumed = new FreeplaySession(store.Load(), rules); resumed.ResolveCombat(true);
        Check("repeated or reloaded combat completion cannot duplicate achievement rewards", resumed.Progress.Victories == 10
            && resumed.Progress.Points == points && resumed.Run.Gold == gold && resumed.Progress.Unlocked.Count == unlocks
            && resumed.Progress.Blueprints.Count + resumed.Progress.ArmorBlueprints.Count == blueprints);
        var earned = FreeplayAchievements.RecordVictory(resumed.Progress, "wild");
        Check("later victories retain the full counter without earning rewards twice", resumed.Progress.Victories == 11 && earned.Count == 0
            && FreeplayAchievements.State(ten, resumed.Progress).Current == 10);
        var defeated = new FreeplayProgress { Victories = 9 };
        var loss = new FreeplaySession(defeated, rules); loss.Start(1872);
        loss.Run.Current = new(9202, FreeplayNodeKind.Boss, 1, "forest", "iron"); loss.Run.CurrentResolved = false;
        loss.ResolveCombat(false);
        Check("defeat grants no victory progress or boss achievement", defeated.Victories == 9 && !defeated.Achievements.Contains("boss-iron")
            && defeated.Points == 0 && !defeated.Heroes.Contains(ten.HeroId!));
        Check("achievement catalog contains only authored boss and victory rewards", FreeplayAchievements.All.Count == 3
            && FreeplayAchievements.All.All(achievement => achievement.Rewards.Count > 0)
            && FreeplayAchievements.ForOption(FreeplayOptions.Find("inspiring-marshal-stance"))?.Id == "boss-wild"
            && FreeplayAchievements.ForHero(FreeplayRoster.Find(ten.HeroId!))?.Id == ten.Id);
    }
}
