using Godot;

namespace Ungilded.Combat;

/// <summary>A flier rises as it sets off and sinks as it arrives, by <see cref="Data.EnemySpriteDefinition.MoveRisePixels"/>.
/// Its walk pages already hold the raised body, so only the difference to the height it has now is added.</summary>
public partial class BillboardSpriteAnimator
{
    [Export] public double RiseSeconds { get; set; } = 0.22;

    private float _rise;

    private bool OnWalkPage => _enemyDefinition is { MoveRisePixels: > 0 } art && _enemyAnimation.Animation == art.MoveAnimation;

    private float RiseOffset => _enemyDefinition is { MoveRisePixels: > 0 } art
        ? Mathf.Round(art.MoveRisePixels * (Mathf.SmoothStep(0f, 1f, _rise) - (OnWalkPage ? 1f : 0f))) : 0f;

    private void TickRise(double delta)
    {
        if (_enemyDefinition is not { MoveRisePixels: > 0 }) return;
        float before = _rise;
        _rise = Mathf.MoveToward(_rise, OnWalkPage ? 1f : 0f, (float)(delta / RiseSeconds));
        if (_rise != before) ApplyGroundAnchor();
    }
}
