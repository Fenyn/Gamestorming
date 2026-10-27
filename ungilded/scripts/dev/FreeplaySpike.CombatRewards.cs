using System.Linq;
using System.Text.Json;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private void CheckPartyLevelCurve()
    {
        int[] winsPerLevel = [1, 2, 3, 4, 6, 8, 10, 13, 16];
        for (int level = 1; level < Rules.MaxLevel; level++)
        {
            var session = new FreeplaySession(new FreeplayProgress { StartingLevel = level }, Rules);
            session.Start(1701);
            int required = winsPerLevel[level - 1];
            Check($"party level {level} threshold matches {required} ordinary wins", Rules.PartyXpRequired(level) == required * 80);
            for (int win = 1; win <= required; win++)
            {
                session.Run.Current = new(9950 + win, FreeplayNodeKind.Battle, 1, "forest", "");
                session.Run.CurrentResolved = false;
                session.ResolveCombat(true);
                Check($"party level {level} advances only on win {required}, current win {win}",
                    session.Run.Level == (win == required ? level + 1 : level));
            }
            Check($"party level {level + 1} starts with no excess XP after exact ordinary wins", session.Run.Experience == 0);
        }
        var boss = new FreeplaySession(new FreeplayProgress { StartingLevel = 3 }, Rules);
        boss.Start(1701);
        boss.Run.Experience = 200;
        boss.Run.Current = new(9991, FreeplayNodeKind.Boss, 1, "forest", "iron");
        boss.Run.CurrentResolved = false;
        boss.ResolveCombat(true);
        Check("boss victory contributes two normal wins and carries excess XP", boss.Run.Level == 4 && boss.Run.Experience == 120);
        var custom = Rules with { PartyWinsPerLevel = new[] { 1, 3, 6 } };
        Check("party curve can be tuned without changing payout amounts", custom.PartyXpRequired(2) == 240
            && custom.ProjectPartyLevel(2, 0, 160) == (2, 160));
    }

    private void CheckCombatRewardPreviews()
    {
        foreach (var (boss, level, partyXp, rosterXp) in new[] { (false, 1, 0, 0), (false, 1, 80, 1180),
            (true, 1, 0, 1150), (true, 10, 140, 12000) })
        {
            var progress = new FreeplayProgress { StartingLevel = level, Experience = rosterXp, Points = 7, Victories = 9 };
            var session = new FreeplaySession(progress, Rules);
            session.Start(1701);
            session.Run.Experience = partyXp;
            session.Run.Current = new(9901, boss ? FreeplayNodeKind.Boss : FreeplayNodeKind.Battle, 1, "forest", boss ? "iron" : "");
            session.Run.CurrentResolved = false;
            var json = new JsonSerializerOptions { IncludeFields = true };
            string before = JsonSerializer.Serialize(progress, json);
            var reward = session.PreviewCombatReward(true)!;
            var repeat = session.PreviewCombatReward(true)!;
            Check($"reward preview leaves all progress unchanged for boss={boss} level={level}", before == JsonSerializer.Serialize(progress, json)
                && reward.Gold == repeat.Gold && reward.Blueprint == repeat.Blueprint);
            Check($"reward preview follows battle payouts for boss={boss} level={level}", reward.PartyXp == (boss ? 160 : 80)
                && reward.RosterXp == (boss ? 100 : 40) && reward.Points == (boss ? 4 : 1)
                && reward.Gold == (boss ? 40 : 15) + session.Run.Threat * 5);
            var party = Rules.ProjectPartyLevel(level, partyXp, reward.PartyXp);
            var roster = FreeplayCombatReward.ProjectLevel(level, rosterXp, reward.RosterXp, Rules.StartingLevelXp, Rules.MaxLevel, scaling: true);
            session.ResolveCombat(true);
            Check($"awarded currency matches the preview for boss={boss} level={level}", progress.Points == 7 + reward.Points
                && session.Run.Gold == reward.Gold && session.Run.BankedExperience == reward.RosterXp);
            Check($"awarded progression matches the preview for boss={boss} level={level}", session.Run.Level == party.Level
                && session.Run.Experience == party.Experience && progress.StartingLevel == roster.Level && progress.Experience == roster.Experience);
            Check($"awarded achievements and blueprint match the preview for boss={boss} level={level}", reward.Achievements.Count > 0
                && reward.Achievements.All(achievement => progress.Achievements.Contains(achievement.Id))
                && (!boss || reward.Blueprint is { } bp && (bp.Armor ? progress.ArmorBlueprints : progress.Blueprints).Contains(bp.Id)));
            int points = progress.Points;
            session.ResolveCombat(true);
            Check($"resolved combat has no further reward preview for boss={boss} level={level}",
                session.PreviewCombatReward(true) == null && progress.Points == points);
        }
        var defeatProgress = new FreeplayProgress();
        var defeat = new FreeplaySession(defeatProgress, Rules);
        defeat.Start(1701);
        defeat.Run.Current = new(9902, FreeplayNodeKind.Battle, 1, "forest", "");
        defeat.Run.CurrentResolved = false;
        Check("defeat has no XP or currency payout preview", defeat.PreviewCombatReward(false) == null);
        defeat.ResolveCombat(false);
        Check("defeat awards no XP or currency", defeatProgress.Points == 0 && defeatProgress.Experience == 0
            && defeat.Run.Experience == 0 && defeat.Run.Gold == 0);
    }
}
