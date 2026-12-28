using PF2e.ActionSystem;
using PF2e.Actions;
using PF2e.Companions;
using PF2e.Core;

namespace Ungilded.Rules;

/// <summary>Directing the eidolon with the ordinary commands, and Act Together. The player readies Act Together, takes any
/// action with either body, and the other body then has one free single action. The menu follows whose turn it is to act.</summary>
public sealed partial class EidolonLink
{
    public const string TandemPoolId = "Eidolon-ActTogether";
    private const int LongestTandemPart = 3;

    private readonly EncounterEvents? _events;
    private ICharacter? _partner, _handOff;

    /// <summary>True while the menu commands the eidolon, so the ordinary commands are its own actions.</summary>
    public bool Directed { get; private set; }

    /// <summary>The player readied Act Together and nobody has acted yet.</summary>
    public bool TandemReady { get; private set; }

    /// <summary>The summoner whose eidolon <paramref name="creature"/> is, or null.</summary>
    public static ICharacter? MasterOf(ICharacter? creature)
        => creature != null && CompanionRules.For(creature) is { Profile.ShareActionBudget: true, Master: { } master } ? master : null;

    /// <summary>The menu now commands <paramref name="creature"/>.</summary>
    public static void MarkActing(ICharacter? turnOwner, ICharacter? creature)
    {
        if (turnOwner != null && For(turnOwner) is { } link) link.Directed = ReferenceEquals(creature, link.Eidolon);
    }

    /// <summary>The body Act Together wants the menu on now, once per change. Null to leave the menu where it is.</summary>
    public static ICharacter? TakeHandOff(ICharacter? turnOwner)
    {
        if (turnOwner == null || For(turnOwner) is not { } link) return null;
        var next = link._handOff;
        link._handOff = null;
        return next;
    }

    /// <summary>Ready Act Together, or put it away again before anyone acts. True when it is ready.</summary>
    public bool ToggleTandem() => TandemReady = !TandemReady && Companion.CanActTogether && CanAct;

    private bool EidolonActs(TraitCollection? traits) => Directed || traits?.HasTraitById(EidolonTraitId) == true;

    private void OnActionCommitted(ActionOccurrence occurrence)
    {
        if (occurrence.Parent != null || occurrence.IsReaction || occurrence.Actor != Owner && occurrence.Actor != Eidolon) return;
        if (occurrence.Action is not { IsFreeAction: false, ActionCostCount: > 0 and <= LongestTandemPart } action) return;
        bool eidolon = occurrence.Actor == Eidolon || action.Traits?.HasTraitById(EidolonTraitId) == true;
        var performer = eidolon ? Eidolon : Owner;
        if (_partner != null)
        {
            if (performer == _partner) { _partner = null; _handOff = Owner; }
            return;
        }
        if (!TandemReady) return;
        TandemReady = false;
        if (!Companion.UseActTogether()) return;
        WayfarerFeature.State(Owner).ActTogetherUsed = true;
        _partner = _handOff = eidolon ? Owner : Eidolon;
        Owner.Actions?.AddActionPool(new ActionPool(TandemPoolId, "Act Together", 1, priority: 10)
        {
            ExpiresAtEndOfTurn = true, RemoveWhenEmpty = true, MostActionsPerActivity = 1,
            CustomRestriction = traits => EidolonActs(traits) != eidolon,
        });
    }

    private void EndTandem()
    {
        TandemReady = false;
        _partner = _handOff = null;
        Owner.Actions?.RemoveActionPool(TandemPoolId);
    }
}
