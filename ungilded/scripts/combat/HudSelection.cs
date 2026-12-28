using Godot;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>
/// The units the HUD singles out and the phases that hide parts of it: the hovered unit, the
/// targets, an open reaction prompt with its reactor and trigger, the focused party member, the
/// tutorial pins, the intro and the result. <see cref="HudProjector"/> and the tutorial focus write
/// it; the cards, plates and prompt placement read it.
/// </summary>
public partial class HudSelection : Node
{
    public int? HoveredId { get; set; }
    public int? PlayerTargetId { get; set; }
    public int? ActionTargetId { get; set; }

    /// <summary>The one creature the shown forecast names, or null.</summary>
    public int? PreviewTargetId { get; set; }

    /// <summary>The target of the player's confirmed action, while it plays out.</summary>
    public int? ResolvingTargetId { get; set; }

    /// <summary>The aimed or resolving action affects several creatures, so no single one takes the target card.</summary>
    public bool GroupAim { get; set; }

    /// <summary>The unit that may react while the reaction prompt is open.</summary>
    public int? ReactorId { get; set; }

    /// <summary>The creature that set off the open reaction prompt.</summary>
    public int? ReactionSourceId { get; set; }

    public bool PromptOpen { get; set; }

    /// <summary>The party member the player picked to inspect, or null.</summary>
    public int? FocusedMember { get; set; }

    /// <summary>The hero card a tutorial tip holds up, or null.</summary>
    public ICharacter? PinnedHero { get; set; }

    /// <summary>The creature card a tutorial tip holds up, or null.</summary>
    public ICharacter? PinnedCreature { get; set; }

    public bool IntroPlaying { get; set; }

    /// <summary>True once the encounter result shows.</summary>
    public bool Finished { get; set; }

    public void ClearTargets()
    {
        PlayerTargetId = null;
        ActionTargetId = null;
        PreviewTargetId = null;
        ResolvingTargetId = null;
        GroupAim = false;
    }

    /// <summary>Back to the state a new encounter starts in. The intro flag belongs to the intro;
    /// the pins belong to the tutorial focus, which releases them last.</summary>
    public void Reset()
    {
        HoveredId = null;
        ClearTargets();
        ReactorId = null;
        ReactionSourceId = null;
        PromptOpen = false;
        FocusedMember = null;
        Finished = false;
    }
}
