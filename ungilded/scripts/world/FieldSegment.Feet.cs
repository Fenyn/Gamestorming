using Godot;
using Ungilded.Combat;

namespace Ungilded.World;

public partial class FieldSegment : IStandsFigures
{
    /// <summary>Seconds the figures take from one way of standing to the other as a staged scene starts or ends.</summary>
    [Export] public float FeetSeconds { get; set; } = 0.6f;

    public float FeetShare { get; private set; }

    private string _feetScreen = "";

    /// <summary>Staged scenes and rooms with a view of their own were composed with figures that turn round their middle.</summary>
    private void KeepFeet(double delta)
    {
        float wanted = _scene != null || RoomViews.ContainsKey(ActiveScreen) ? 0f : 1f;
        FeetShare = _feetScreen == ActiveScreen ? Mathf.MoveToward(FeetShare, wanted, (float)delta / Mathf.Max(FeetSeconds, 0.01f)) : wanted;
        _feetScreen = ActiveScreen;
    }
}
