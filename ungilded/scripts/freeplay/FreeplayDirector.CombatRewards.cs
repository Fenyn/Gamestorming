using System.Collections.Generic;
using Ungilded.Combat;
using Ungilded.UI;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    private CombatResultsView CombatRewards(bool won)
    {
        var reward = Session.PreviewCombatReward(won);
        if (reward == null) return new();
        if (Home != null) return TripRewards(reward);
        var run = Session.Run;
        var progress = Session.Progress;
        var party = Session.Rules.ProjectPartyLevel(run.Level, run.Experience, reward.PartyXp);
        int partyThreshold = Session.Rules.PartyXpRequired(party.Level);
        var roster = FreeplayCombatReward.ProjectLevel(progress.StartingLevel, progress.Experience, reward.RosterXp,
            StartingLevelXp, MaximumLevel, scaling: true);
        var figures = new List<FigureView>
        {
            new("Party XP", $"+{reward.PartyXp}"),
            new("Roster XP", $"+{reward.RosterXp}"),
            new("Unlock points", $"+{reward.Points}"),
            new("Gold", $"+{reward.Gold}")
        };
        var levelChanges = new List<FigureView>();
        if (party.Level != run.Level) levelChanges.Add(new("Party level", party.Level.ToString()) { Before = run.Level.ToString() });
        if (roster.Level != progress.StartingLevel)
            levelChanges.Add(new("Starting level", roster.Level.ToString()) { Before = progress.StartingLevel.ToString() });
        var unlocks = new List<DetailFieldValue>();
        if (reward.Blueprint is { } blueprint) unlocks.Add(new("Blueprint", blueprint.Name));
        foreach (var achievement in reward.Achievements)
        {
            unlocks.Add(new("Achievement", achievement.Name));
            foreach (string unlocked in achievement.Rewards) unlocks.Add(new("Reward", unlocked));
        }
        return new()
        {
            Figures = figures,
            LevelChanges = levelChanges,
            Progress = party.Level >= MaximumLevel ? 1 : (double)party.Experience / partyThreshold,
            ProgressLabel = party.Level >= MaximumLevel ? $"Party level {party.Level} (max)"
                : (party.Level != run.Level ? "Next level" : $"Party level {party.Level}")
                    + $"     {party.Experience} / {partyThreshold} XP",
            Unlocks = unlocks
        };
    }
}
