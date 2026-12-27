using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using Ungilded.Content;

namespace Ungilded.Tutorial.Encounters;

/// <summary>Writes down where everyone stands as the fight stops.</summary>
internal sealed partial class WaveFightScript
{
    private void Record(ICharacter? attacker, bool bitten)
    {
        var standing = Standing();
        var friend = Body(S.Friend);
        int nearest = attacker == null ? -1 : standing.IndexOf(attacker);
        var bodies = standing.Select(Body).ToList();
        if (nearest < 0 && bodies.Count > 0)
            nearest = Enumerable.Range(0, bodies.Count).OrderBy(i => Bites(standing[i]) ? 0 : 1).ThenBy(i => MathF.Pow(bodies[i].X - friend.X, 2) + MathF.Pow(bodies[i].Z - friend.Z, 2)).First();
        End = new WaveFightEnd
        {
            Player = Body(S.Player),
            Friend = friend,
            PlayerFell = !Conscious(S.Player),
            FriendFell = !Conscious(S.Friend),
            Bitten = bitten && attacker != null && nearest == standing.IndexOf(attacker),
            Standing = bodies,
            Attacker = nearest,
        };
    }

    private FightBody Body(ICharacter unit)
    {
        var facing = S.Scene.FacingOf(unit);
        // One that faces straight up or down the board looks to the side it last turned to.
        if (unit != S.Player && unit != S.Friend && MathF.Abs(facing.X) < 0.1f) facing = new Godot.Vector2(S.Scene.LooksLeft(unit) ? -1f : 1f, 0f);
        var (x, z) = _fight.OnMap(unit.GridPosition);
        return new FightBody(x, z, facing.X, facing.Y, S.Session.ArtNames.GetValueOrDefault(unit, ""));
    }
}
