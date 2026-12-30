using Godot;
using Ungilded.Data;

namespace Ungilded.Combat;

/// <summary>How heroes cross the board in a fight: all at one pace, in a run where the art has one that keeps what the hands hold,
/// and in the walk played faster where it has none.</summary>
public partial class BillboardSpriteAnimator
{
    /// <summary>True for a hero in a fight. Set by the unit that owns the sprite.</summary>
    public bool HeroPace { get; set; }

    /// <summary>Seconds a hero takes over a straight square in a fight. The party runs at 3.6 m/s in the field.</summary>
    [Export(PropertyHint.Range, "0.1,1,0.01")] public float HeroStepSeconds { get; set; } = 1f / 3.6f;

    /// <summary>The most times a second a hero's walk plays, two steps each. A walk that would need more slides a little,
    /// because faster legs only flicker.</summary>
    [Export(PropertyHint.Range, "1,6,0.1")] public float MostWalkLoops { get; set; } = 3.5f;

    private const string SideView = "_side";

    /// <summary>The run a hero crosses the board in, or null where the walk has to do.</summary>
    private StringName? FightRunOf(EnemySpriteDefinition art)
    {
        if (!HeroPace || _atEase || art.EaseRunSpeed <= 0f) return null;
        if (!_sheathed && HasClip(art.ReadyRunAnimation) && !(_handsEmpty && HasClip(EmptyWalkOf(art))))
        {
            var run = WithTorch(art, art.ReadyRunAnimation);
            if (run == art.ReadyRunAnimation) run = WithOffHand(art, run);
            if (!HoldsLight || art.HandPixel(run, 0) != null) return run;
        }
        // The field run has no place for a light, and shows every weapon put away.
        var field = art.ViewClip(art.EaseRunAnimation, SideView);
        return art.FightsBareHanded && !HoldsLight && HasClip(field) ? field : null;
    }

    /// <summary>Seconds over a straight square at which <paramref name="art"/>'s run keeps a planted foot in place.</summary>
    private static float RunStepSeconds(EnemySpriteDefinition art) => StraightAcross / art.EaseRunSpeed;

    /// <summary>How fast the walk or run plays over a step.</summary>
    private float PlayRate(Vector2 ground)
    {
        float rate = StepRate(ground) * WalkRate;
        return HeroPace && _enemyDefinition is { } art && ClipSeconds(WalkOf(art)) is > 0f and var loop ? Mathf.Min(rate, MostWalkLoops * loop) : rate;
    }
}
