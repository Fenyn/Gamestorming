using Godot;
using PF2e.Core;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>Creatures that join a fight show up inside the effect that brings them, whichever of the two comes first.</summary>
public partial class GodotPresenter3D
{
    private const float LongestArrivalWaitSeconds = 3f;

    private PF2eVec? _openedAt;
    private (UnitVisual3D Token, PF2eVec Square, float UnseenSeconds)? _waiting;

    /// <summary>Shows a newcomer. A steed is called first and joins after its effect opens. A split jelly joins at once, and its
    /// effect waits until the Strike that cut it has played.</summary>
    public void ShowArrival(ICharacter newcomer, float unseenSeconds)
    {
        if (!TryGet(newcomer, out var token)) return;
        bool opened = _openedAt is { } square && square.Equals(newcomer.GridPosition);
        _openedAt = null;
        if (opened)
        {
            token.Appear(unseenSeconds);
            return;
        }
        RevealArrival();
        token.Visible = false;
        _waiting = (token, newcomer.GridPosition, unseenSeconds);
        token.GetTree().CreateTimer(LongestArrivalWaitSeconds).Timeout += () =>
        {
            if (_waiting?.Token == token) RevealArrival();
        };
    }

    /// <summary>Once an ability has played, with or without an effect of its own, a newcomer that used it is in sight and a creature
    /// that dispersed is out of it.</summary>
    private void SettlePresence(ICharacter? actor)
    {
        if (!TryGet(actor, out var token)) return;
        if (_waiting?.Token == token) RevealArrival();
        if (PF2e.Utilities.DispersalRules.IsDispersed(actor)) token.SetSeenToDisperse(true);
    }

    private void OpenArrival(PF2eVec square)
    {
        if (_waiting is { } waiting && waiting.Square.Equals(square)) RevealArrival();
        else _openedAt = square;
    }

    /// <summary>Fade in the newcomer that still waits for an effect.</summary>
    public void ShowWaiting() => RevealArrival();

    private void RevealArrival(bool faded = true)
    {
        if (_waiting is not { } waiting) return;
        _waiting = null;
        if (!GodotObject.IsInstanceValid(waiting.Token)) return;
        waiting.Token.Visible = true;
        if (faded) waiting.Token.Appear(waiting.UnseenSeconds);
    }
}
