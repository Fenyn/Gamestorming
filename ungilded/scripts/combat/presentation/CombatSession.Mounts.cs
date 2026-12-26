using System.Collections.Generic;
using System.Linq;
using PF2e.Companions;
using PF2e.Core;
using PF2e.Mounted;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// Riders at the start of a fight. A mount that belongs to its rider (a bought horse, a graveknight's phantom mount) joins
/// with the rider and has no initiative entry. A mount that is a combatant of its own, such as a goblin dog, keeps its entry
/// and acts on it when it has lost its rider.
/// </summary>
public sealed partial class CombatSession
{
    private readonly List<Companion> _ownedMounts = new();

    /// <summary>Put each rider on its mount, in the mount's space nearest to where the rider was placed.</summary>
    private void SeatRiders(CombatSetup setup)
    {
        foreach (var (rider, mount) in setup.Mounts)
        {
            if (rider.Health?.IsAlive != true || !_team1.Contains(rider) && !_team2.Contains(rider)) continue;
            bool fields = _team1.Contains(mount) || _team2.Contains(mount);
            PF2eVec from = rider.GridPosition, waiting = mount.GridPosition;
            Grid.RemoveCreature(rider);
            if (fields) Grid.RemoveCreature(mount);
            if (FreeSquareNear(from, mount.TileWidth) is not { } spot)
            {
                Grid.PlaceCreature(rider, from);
                if (fields) Grid.PlaceCreature(mount, waiting);
                continue;
            }
            if (!fields) JoinMount(rider, mount);
            Grid.PlaceCreature(mount, spot);
            MountedRules.Restore(Grid, rider, mount);
        }
    }

    private void JoinMount(ICharacter rider, ICharacter mount)
    {
        var profile = RidingControl.ProfileFor(rider);
        profile.PanicsInBattle = _team1.Contains(rider) && Freeplay.FreeplayMounts.Panics(mount);
        var companion = CompanionRules.For(mount) ?? CompanionRules.Bind(rider, mount, profile);
        _ownedMounts.Add(companion);
        if (_team1.Contains(rider))
        {
            _team1.Add(mount);
            _allies.Add(mount);
            _aiControlled.Add(mount);
        }
        else
        {
            _team2.Add(mount);
            Letters.Add(mount);
        }
        if (mount.Health != null) mount.Health.OnDeath += RemoveCombatant;
        _runner.Watch(mount);
        companion.Ended += OnFamiliarEnded;
    }

    /// <summary>Attach the owned mounts to the turn order, before the fight starts.</summary>
    private IEnumerable<ICharacter> JoinMounts()
    {
        foreach (var companion in _ownedMounts) companion.Attach(_turnManager);
        return _ownedMounts.Select(companion => companion.Creature);
    }

    /// <summary>End every ride. The heroes outlive the fight, and a ride belongs to its board.</summary>
    private void ReleaseMounts()
    {
        foreach (var rider in _team1.Concat(_team2).Where(MountedRules.IsRiding).ToArray()) MountedRules.Dismount(rider);
        foreach (var companion in _ownedMounts)
        {
            companion.Ended -= OnFamiliarEnded;
            if (companion.Creature.Health != null) companion.Creature.Health.OnDeath -= RemoveCombatant;
            companion.Dispose();
        }
        _ownedMounts.Clear();
    }
}
