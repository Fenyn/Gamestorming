using System.Linq;
using System.Text.Json;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private void CheckAnticipateAmbushTravel()
    {
        var build = new FreeplayBuild { HeroId = "elara", Picks = [new(6, FreeplayOptions.Class, "anticipate-ambush")] };
        var run = new FreeplayRun { Level = 6, StartingLevel = 6, Party = [build] }; run.GenerateFrontier();
        var progress = new FreeplayProgress { Run = run }; var session = new FreeplaySession(progress, Rules);
        Check("Anticipate Ambush is granted through a legal rogue build", RogueFeatCatalog.Has(session.Heroes[0], "anticipate-ambush"));
        Check("Anticipate Ambush can be enabled before travel", session.SetAnticipateAmbush("elara", true));
        var saved = JsonSerializer.Deserialize<FreeplayProgress>(JsonSerializer.Serialize(progress))!;
        var restored = new FreeplaySession(saved, Rules);
        Check("Anticipate Ambush survives run JSON and character reconstruction", AnticipateAmbushRules.Active(restored.Heroes[0])
            && ExplorationActivityRules.Get(restored.Heroes[0]) == ExplorationActivity.AnticipateAmbush);
        var node = restored.Run.Frontier[0];
        Check("Travel uses Anticipate Ambush's doubled time", restored.Travel(node.Id) && restored.Run.Hours == node.Hours * 2);
        Check("Exploration cannot be changed after entering an unresolved node", !restored.SetAnticipateAmbush("elara", false));
        restored.Run.CurrentResolved = true; restored.Run.Continue();
        Check("Anticipate Ambush can be turned off between nodes", restored.SetAnticipateAmbush("elara", false));
        int hours = restored.Run.Hours; var next = restored.Run.Frontier.First(); restored.Travel(next.Id);
        Check("Turning Anticipate Ambush off restores ordinary travel time", restored.Run.Hours - hours == next.Hours);
    }
}
