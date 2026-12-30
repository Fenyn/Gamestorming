using Godot;

namespace Ungilded.Combat;

/// <summary>The walk between two squares: its feet keep pace with the ground on screen, and it stands while the move waits.</summary>
public partial class BillboardSpriteAnimator
{
    /// <summary>How long a walker may be between two steps before it stands.</summary>
    [Export] public double StandAfterSeconds { get; set; } = 0.08;

    /// <summary>The share of its authored time a monster takes over a square in a fight. The walk clip plays faster to match.</summary>
    [Export(PropertyHint.Range, "0.3,1,0.05")] public float FightStepShare { get; set; } = 0.7f;

    /// <summary>The longest a monster takes over a straight square in a fight, in seconds.</summary>
    [Export(PropertyHint.Range, "0.2,2,0.05")] public float MostStepSeconds { get; set; } = 0.7f;

    /// <summary>How much faster than authored the body's own walk plays. 1 outside fights and for a walk without a pace of its own.</summary>
    private float WalkRate => StepByStep && AuthoredStepSeconds is > 0f and var authored
        ? authored / (HeroPace ? HeroStepSeconds : Mathf.Min(authored * FightStepShare, MostStepSeconds)) : 1f;

    /// <summary>Screen width of a straight square against its length, seen from the corner. The walk pace is measured on it.</summary>
    private const float StraightAcross = 0.7071f;

    /// <summary>Set by an owner that announces each step with <see cref="BeginStep"/>. Without it a walker never waits.</summary>
    public bool StepByStep { get; set; }

    private bool _stepping, _waiting;
    private double _betweenSteps;
    private int _walkFrame;
    private float _stepRate = 1f;

    /// <summary>True while a creature in the middle of a move stands and waits, for a reaction for example.</summary>
    public bool Waiting => _waiting;

    /// <summary>The next step starts. A walker that stood goes on with the picture it stopped at.</summary>
    /// <param name="ground">The step in world X and Z, in squares.</param>
    public void BeginStep(Vector2 ground)
    {
        _stepping = true;
        _betweenSteps = 0;
        if (_waiting)
        {
            _waiting = false;
            EndStop();
            if (!PutAway() && !_enemyActing && _enemyDefinition is { } art && PlayEnemyAnimation(StanceClip(art)) && _enemyAnimation.Animation == WalkOf(art))
            {
                _enemyAnimation.SkipTo(_walkFrame, still: false);
                Texture = _enemyAnimation.Texture;
            }
        }
        FitStep();
        _stepRate = PlayRate(ground) * _walkFit;
    }

    public void EndStep()
    {
        _stepping = false;
        if (_stepsLeft.Count > 0) _stepsLeft.Dequeue();
    }

    /// <summary>A diagonal straight across the screen shows more ground than a straight square does in the same time, so
    /// the walk plays faster. A step away from the camera or towards it keeps the walk's own pace.</summary>
    private float StepRate(Vector2 ground)
    {
        if (StepSeconds <= 0f || _moveClip != "" || ground.IsZeroApprox() || ResolveCamera() is not { } camera) return 1f;
        var right = camera.GlobalBasis.X;
        float across = Mathf.Abs(ground.Normalized().Dot(new Vector2(right.X, right.Z).Normalized()));
        return Mathf.Max(1f, across / StraightAcross);
    }

    private bool WalksOwnClip => _moving && !_isHero && !_atEase && !_gripShown && _moveClip == "" && _enemyDefinition is { } art
        && !art.MoveAnimation.IsEmpty && art.Frames?.HasAnimation(art.MoveAnimation) == true;

    private void TickSteps(double delta)
    {
        if (!StepByStep || _stepping || _waiting || !WalksOwnClip) return;
        _betweenSteps += delta;
        if (_betweenSteps < StandAfterSeconds) return;
        var art = _enemyDefinition!;
        _walkFrame = !_enemyActing && _enemyAnimation.Animation == WalkOf(art) ? _enemyAnimation.FrameIndex : 0;
        _waiting = true;
        if (!_enemyActing && !PlayStop()) PlayEnemyAnimation(StanceClip(art));
    }

    private void ClearSteps()
    {
        _stepping = _waiting = false;
        _betweenSteps = 0;
        _stepRate = 1f;
    }
}
