using System.Linq;
using Godot;

namespace Ungilded.Combat;

/// <summary>The second colouring of a body while an effect lasts, such as a shell that hardens black. The shader
/// swaps the colours, so every clip shows it. It spreads from the back of the body and draws back the same way.</summary>
public partial class BillboardSpriteAnimator
{
    /// <summary>Seconds the colour takes to cross the body.</summary>
    [Export] public double CoatSeconds { get; set; } = 0.2;

    private bool _coatActive, _coatShown;
    private float _coat;

    /// <summary>The effect that recolours this body, or empty.</summary>
    public string CoatEffect => _enemyDefinition?.CoatEffect ?? "";

    /// <summary>How much of the body has the second colouring, 0 to 1.</summary>
    public float Coat => _coat;

    /// <summary>The effect is on the creature. The colour waits for the ability's clip to reach it.</summary>
    public void SetCoat(bool active)
    {
        if (_coatActive == active) return;
        if (!active) _coatShown = false;
        _coatActive = active;
        if (_enemyDefinition?.CoatFrames == null || Frozen || !_enemyAnimation.Swap(Pages(_enemyAnimation.Animation))) return;
        ApplyEnemyTexture();
    }

    /// <summary>The pages a clip is drawn from: the second set while the effect lasts, once its own clip has begun.</summary>
    private SpriteFrames? Pages(StringName clip)
        => _coatActive && _coatShown && _enemyDefinition?.CoatFrames is { } coat && coat.HasAnimation(clip) ? coat : _enemyDefinition?.Frames;

    private void ConfigureCoat()
    {
        _coatActive = _coatShown = false;
        _coat = 0;
        SetLit("coat", 0f);
        if (_enemyDefinition is not { CoatEffect: not "" } definition) return;
        // The shader compares and draws linear colours; a uniform array takes no colour conversion of its own.
        SetLit("coat_from", definition.CoatFrom.Select(Linear).ToArray());
        SetLit("coat_to", definition.CoatTo.Select(Linear).ToArray());
        SetLit("coat_count", Mathf.Min(definition.CoatFrom.Length, definition.CoatTo.Length));
    }

    private void ConfigureUnlitColours()
    {
        var colours = _enemyDefinition?.UnlitColours ?? System.Array.Empty<Color>();
        if (colours.Length > 0) SetLit("unlit_colours", colours.Select(Linear).ToArray());
        SetLit("unlit_count", Mathf.Min(colours.Length, 4));
    }

    private static Vector3 Linear(Color colour)
    {
        var linear = colour.SrgbToLinear();
        return new Vector3(linear.R, linear.G, linear.B);
    }

    private void TickCoat(double delta)
    {
        if (CoatEffect == "") return;
        bool winding = _enemyActing && _actionClip is { } clip && clip.Keys.Contains(CoatEffect) && _enemyAnimation.FrameIndex < clip.ImpactFrame - 1;
        float goal = _coatActive && _coatShown && !winding ? 1 : 0;
        if (_coat == goal) return;
        _coat = Mathf.MoveToward(_coat, goal, (float)(delta / CoatSeconds));
        SetLit("coat", _coat);
    }
}
