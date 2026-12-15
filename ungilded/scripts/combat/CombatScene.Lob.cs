using System.Threading.Tasks;
using Godot;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>A flask handed over by a throw outside an action (the rescue draught). It leaves the
/// thrower's hand in front of the body and rises well above both heads, so it reads even between
/// two heroes side by side.</summary>
public partial class CombatScene
{
    /// <summary>Least height the lob's arc rises above the straight line, metres.</summary>
    [Export] public float LobMinApexMetres { get; set; } = 1.4f;

    /// <summary>Least time the lob flies, seconds.</summary>
    [Export] public float LobMinFlightSeconds { get; set; } = 0.6f;

    /// <summary>How far in front of the thrower, toward the target, the flask leaves the hand, metres.</summary>
    [Export] public float LobHandForwardMetres { get; set; } = 0.3f;

    /// <summary>A flask lobbed from <paramref name="thrower"/> to <paramref name="target"/> outside an
    /// action; no rule resolves.</summary>
    public Task PresentLob(ICharacter thrower, ICharacter target)
        => _presenter == null ? Task.CompletedTask
            : InEncounter(() => _presenter.Lob(thrower, target, new LobShape(LobMinApexMetres, LobMinFlightSeconds, LobHandForwardMetres)));
}
