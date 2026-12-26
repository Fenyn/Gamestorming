using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Conditions;
using PF2e.Core;
using Ungilded.Combat;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

/// <summary>The map's hero cards show the conditions the combat chips show (<see cref="ConditionMarks"/>), with the
/// chips' hover, after a reload; the director's refresh draws a dying hero's card with dying first.</summary>
public partial class FreeplaySpike
{
    private async Task CheckHeroCardMarksAsync()
    {
        var progress = new FreeplayProgress();
        var session = new FreeplaySession(progress, Rules);
        session.StartDungeon(4242, 3, 7);
        // At a camp the hero cards stay on screen.
        session.Use(FreeplayNodeKind.Camp);
        var marked = session.Heroes[0];
        using (session.Exploration.Enter())
        {
            marked.Conditions.AddCondition(ConditionDatabase.Instance.Wounded, 1);
            marked.Conditions.AddCondition(ConditionDatabase.Instance.Drained, 1);
            marked.Conditions.AddCondition(ConditionDatabase.Instance.Frightened, 2);
        }
        session.Capture();
        new FreeplaySave(ProjectSettings.GlobalizePath(SavePath)).Write(progress);
        session.Dispose();

        var director = FreeplayScene.Instantiate<FreeplayDirector>();
        director.SavePath = SavePath; AddChild(director);
        await WaitSeconds(.5f);
        var cards = director.HeroCards;
        var card = cards.FirstOrDefault(c => c.MarkKeys.Contains(nameof(Condition.Wounded)));
        Check($"the map card shows the hero's marks after a reload ({string.Join(", ", card?.MarkKeys ?? new List<string>())})",
            cards.Count == 4 && card != null && card.MarkKeys.Contains(nameof(Condition.Drained))
            && card.MarkKeys.Contains(nameof(Condition.Frightened)));
        Check("the map card's hover gives each mark's label and description",
            card != null && card.MarksHover.Contains("Wounded 1: ") && card.MarksHover.Contains("Drained 1: "));
        Check("a hero with no conditions has no marks", cards.Count(c => c.MarkKeys.Count == 0) == 3);

        var downed = director.Session.Heroes[1];
        using (director.Session.Exploration.Enter())
            downed.Health.TakeDamage(new PF2e.Data.DamageResult { TotalDamage = downed.Health.CurrentHP, DamageType = PF2e.Data.DamageType.Slashing });
        director.ShowRun();
        await WaitSeconds(.3f);
        var dying = director.HeroCards[1];
        Check($"the refreshed card of a dying hero reads dying first, then unconscious ({string.Join(", ", dying.MarkKeys)})",
            dying.MarkKeys.Count > 1 && dying.MarkKeys[0] == nameof(Condition.Dying)
            && dying.MarkKeys.Contains(nameof(Condition.Unconscious)));
        if (!Headless) SaveViewportCapture(ShotPath.PathJoin("freeplay_hero_marks.png"), new(1600, 900));
        director.QueueFree();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }
}
