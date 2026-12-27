using System.Collections.Generic;
using Godot;
using PF2e.Core;
using Ungilded.Fx;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

public partial class GodotPresenter3D
{
    private const string BloodDrain = "blood";

    /// <summary>A monster ability that sits on one creature or on one square: a bite that holds, a dodge, a laid trap.
    /// Reactions and free abilities send no ActionUsed, so all of them play as they start.</summary>
    private void PlayMonsterTrick(BattleEvent evt, string id, AbilityVfxLook look, PackedScene scene, UnitVisual3D by)
    {
        if (!TryGet(look.Moment is AbilityVfxMoment.Target or AbilityVfxMoment.Reach ? evt.Target ?? evt.Source : evt.Source, out var on)
            || on == by && by.Presence == TokenPresence.Hidden) return;
        var at = on.Position;
        if (look.Moment == AbilityVfxMoment.Tile)
        {
            if (evt.Extra?.TryGetValue(AbilityEventKeys.Aim, out var aim) != true || aim is not PF2eVec square) return;
            // A creature that joins the fight takes up all the squares named; a spread area is only aimed at one.
            int across = look.Ahead > 0 ? 1 : Mathf.Max(1, Mathf.RoundToInt(Mathf.Sqrt(evt.Get<List<PF2eVec>>(AbilityEventKeys.Tiles)?.Count ?? 1)));
            at = GridSpace.CreatureToWorld(square, across, _height);
            if (look.Ahead <= 0) OpenArrival(square);
        }
        float yaw = 0;
        if (look.Moment == AbilityVfxMoment.Reach)
        {
            var way = HorizontalDirection(evt.Source, evt.Target);
            yaw = Mathf.Atan2(way.X, way.Z);
        }
        var played = PlayStock(scene, on, at, look.Moment == AbilityVfxMoment.Tile ? 1f : null, yaw);
        DrawVeil(look.Family, at, VeilImpactSeconds);
        Weigh(played);
        if (played.Flash.A > 0 && look.Moment != AbilityVfxMoment.Tile) on.TakeSpell(played.Flash, played.FlashSeconds, Vector3.Zero, 0, hurt: false);
        SpellEffectPlayed?.Invoke(played);
        if (SpellVfxCatalog.Drinks(id) && evt.Target != null) DrawOut(BloodDrain, evt.Target, evt.Source!, mouth: true);
    }
}
