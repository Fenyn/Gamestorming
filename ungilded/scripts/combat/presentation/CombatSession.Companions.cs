using System.Collections.Generic;
using System.Linq;
using PF2e.Companions;
using PF2e.Core;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// Creatures on the board without an initiative entry of their own: each party member's familiar,
/// which stands beside its master from the start, and spell summons, which arrive mid-fight. A
/// familiar is a team 1 ally that never decides the encounter. A summon stays out of the team lists;
/// the session only watches its health so its hits and death are presented.
/// </summary>
public sealed partial class CombatSession
{
    private readonly List<FamiliarBond> _familiarBonds = new();
    private readonly HashSet<ICharacter> _summons = new();

    /// <summary>The encounter's runtime, for views that read encounter-owned Core state.</summary>
    public EncounterRuntime? Runtime => _runtime;

    /// <summary>The familiars on this board.</summary>
    public IReadOnlyList<FamiliarBond> Familiars => _familiarBonds;

    /// <summary>True for a familiar, an eidolon or an owned mount: a team member with no initiative entry.</summary>
    private bool IsCompanionToken(ICharacter c)
        => _familiarBonds.Any(b => b.Creature == c) || _eidolons.Any(e => e.Eidolon == c) || _ownedMounts.Any(m => m.Creature == c);

    /// <summary>True when <paramref name="c"/> fights in this encounter.</summary>
    public bool Fields(ICharacter? c) => c != null && (_team1.Contains(c) || _team2.Contains(c) || _summons.Contains(c));

    /// <summary>Put every party familiar that can join on a free square beside its master.</summary>
    private void PlaceFamiliars()
    {
        foreach (var master in _team1.OfType<PF2eCharacter>().ToArray())
        {
            if (FamiliarBond.For(master) is not { CanJoinEncounter: true } bond) continue;
            var creature = bond.Creature;
            if (FreeSquareNear(master.GridPosition, creature.TileWidth) is not { } spot) continue;
            Grid.PlaceCreature(creature, spot);
            _familiarBonds.Add(bond);
            _team1.Add(creature);
            _allies.Add(creature);
            _aiControlled.Add(creature);
            if (creature.Health != null) creature.Health.OnDeath += RemoveCombatant;
            _runner.Watch(creature);
            bond.Companion.Ended += OnFamiliarEnded;
        }
    }

    /// <summary>Attach the placed familiars to the turn order as companions (what
    /// <see cref="EncounterCompanions.StartEncounterWithFamiliars"/> does), so the existing fixed-order
    /// and scout-warning starts keep working. Call before the encounter starts.</summary>
    private List<ICharacter> JoinFamiliars()
        => FamiliarBond.PrepareForEncounter(_turnManager, _familiarBonds.Select(b => b.Master).ToList());

    /// <summary>Dismissed, recalled out of play or dead: the familiar leaves the board.</summary>
    private void OnFamiliarEnded(Companion companion, CompanionEndReason reason) => RemoveCombatant(companion.Creature);

    private void ReleaseFamiliars()
    {
        foreach (var bond in _familiarBonds)
            if (bond.Companion != null) bond.Companion.Ended -= OnFamiliarEnded;
        _familiarBonds.Clear();
    }

    /// <summary>A combatant that left the board and came back (a re-manifested eidolon).</summary>
    public event System.Action<ICharacter>? CombatantRestored;

    private void OnEidolonUnmanifested(Ungilded.Rules.EidolonLink link) => RemoveCombatant(link.Eidolon);

    /// <summary>The link has placed the eidolon and registered it; the session takes it back.</summary>
    private void OnEidolonManifested(Ungilded.Rules.EidolonLink link)
    {
        if (!_removed.Remove(link.Eidolon)) return;
        CombatantRestored?.Invoke(link.Eidolon);
    }

    /// <summary>Watch a summoned creature so its damage and death reach the presenter.</summary>
    public void AdoptSummon(ICharacter creature)
    {
        if (_summons.Add(creature)) _runner.Watch(creature);
    }

    /// <summary>A creature that just died stays watched: the runner is still to record its death, and it throws when the watch ends first.</summary>
    public void ReleaseSummon(ICharacter creature)
    {
        if (_summons.Remove(creature) && creature.Health?.CurrentHP > 0) _runner.Unwatch(creature);
    }

    private static readonly PF2eVec[] Beside = { new(1, 0), new(0, 1), new(-1, 0), new(0, -1) };

    /// <summary>A free square beside <paramref name="origin"/>, the four sides first, then out to 3 squares.</summary>
    private PF2eVec? FreeSquareNear(PF2eVec origin, int width)
    {
        foreach (var step in Beside)
            if (Grid.CanCreatureFit(origin + step, width) && Grid.GetGroundOccupant(origin + step) == null) return origin + step;
        for (int radius = 1; radius <= 3; radius++)
            for (int dx = -radius; dx <= radius; dx++)
                for (int dy = -radius; dy <= radius; dy++)
                {
                    var pos = origin + new PF2eVec(dx, dy);
                    if (Grid.CanCreatureFit(pos, width) && Grid.GetGroundOccupant(pos) == null) return pos;
                }
        return null;
    }
}
