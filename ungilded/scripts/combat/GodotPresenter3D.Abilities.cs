using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Core;
using Ungilded.Terrain;
using Ungilded.Fx;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

public partial class GodotPresenter3D
{
    private const float AnswerDelaySeconds = 0.2f;
    private const float CriticalScale = 1.2f;
    private long _blowsOf;
    private int _blows;

    private ActionOccurrence? _lastAction;
    /// <summary>The monster action whose area is already on the board when its ActionUsed comes.</summary>
    private ActionOccurrence? _areaShown;

    private void OnActionCommitted(ActionOccurrence occurrence)
    {
        if (occurrence is { IsReaction: false, Parent: null }) _lastAction = occurrence;
    }

    /// <summary>The ability an ActionUsed is about. The engine's own turns do not name it, so it is the last action
    /// that creature paid for.</summary>
    private string? AbilityOf(BattleEvent evt)
        => evt.Extra?.GetValueOrDefault(SpellCastKeys.Ability) as string
            ?? (evt.Source != null && _lastAction?.Actor == evt.Source ? _lastAction.ActionId : null);

    /// <summary>Plays the look of an ability that is not a blow. False when it has none.</summary>
    private bool PlayAbilityLook(BattleEvent evt, AbilityVfxLook look)
    {
        if (look.Moment is AbilityVfxMoment.Hit or AbilityVfxMoment.Hit2 || _areaShown != null && ReferenceEquals(_areaShown, _lastAction) || _spellLibrary?.For(look.Family) is not { } scene
            || !TryGet(look.Moment is AbilityVfxMoment.Target or AbilityVfxMoment.Reach ? evt.Target ?? evt.Source : evt.Source, out var on)) return false;
        var at = on.Position;
        float yaw = 0;
        if (look.Moment == AbilityVfxMoment.Reach)
        {
            var from = HorizontalDirection(evt.Source, evt.Target);
            yaw = Mathf.Atan2(from.X, from.Z);
        }
        if (look.Moment == AbilityVfxMoment.Aim)
        {
            var way = evt.Extra?.GetValueOrDefault(AbilityEventKeys.Aim) is PF2eVec aim
                ? GridSpace.CreatureToWorld(aim, 1, TerrainHeightMap.Flat) - on.Position : HorizontalDirection(evt.Source, evt.Target);
            way.Y = 0;
            way = way.LengthSquared() > 0.0001f ? way.Normalized() : Vector3.Back;
            yaw = Mathf.Atan2(way.X, way.Z);
            on.Facing = new Vector2(way.X, way.Z);
            at += way * look.Ahead;
        }
        var played = PlayStock(scene, on, at, look.Ahead > 0 ? 1f : null, yaw);
        DrawVeil(look.Family, at, VeilImpactSeconds);
        Weigh(played);
        if (played.Flash.A > 0) on.TakeSpell(played.Flash, played.FlashSeconds, Vector3.Zero, 0, hurt: false);
        SpellEffectPlayed?.Invoke(played);
        if (look.Moment == AbilityVfxMoment.Aim && look.Second != null && _spellLibrary.For(look.Second) is { } answer
            && evt.Target != null && TryGetUnit(evt.Target.UniqueId, out var struck))
            on.GetTree().CreateTimer(AnswerDelaySeconds).Timeout += () => Answer(answer, struck);
        return true;
    }

    private const float FearSpeedMetres = 16f;
    private const string MonsterBolt = "hd-bolt-";

    /// <summary>A monster's breath, wave or roar over the squares it takes in, before anyone saves against it.</summary>
    private async Task PlayMonsterArea(BattleEvent evt)
    {
        if (evt.Get<string>(AbilityEventKeys.Id) is not { } id || SpellVfxCatalog.AbilityLook(id) is not { } look
            || look.Moment is not (AbilityVfxMoment.Aim or AbilityVfxMoment.Around or AbilityVfxMoment.Burst or AbilityVfxMoment.Line or AbilityVfxMoment.Trail)
            || _spellLibrary?.For(look.Family) is not { } scene || !TryGet(evt.Source, out var by) || !GodotObject.IsInstanceValid(_popupLayer)) return;
        // Something set off by another creature's action must not use up that action's own effect.
        if (_lastAction?.Actor == evt.Source) _areaShown = _lastAction;
        if (look.Moment == AbilityVfxMoment.Trail)
        {
            _inTheWay = evt.Get<List<ICharacter>>(AbilityEventKeys.Targets)?.ToList() ?? new();
            return;
        }
        int width = evt.Source!.TileWidth;
        var tiles = evt.Get<List<PF2eVec>>(AbilityEventKeys.Tiles) ?? new();
        PF2eVec? aimed = evt.Extra?.GetValueOrDefault(AbilityEventKeys.Aim) is PF2eVec square ? square : null;
        var at = by.Position;
        float scale = 1, stretch = 1, yaw = 0;
        if (look.Moment == AbilityVfxMoment.Around) scale = (look.Ahead + width * 0.5f) / (look.Ahead + 0.5f);
        else if (look.Moment == AbilityVfxMoment.Burst)
        {
            // The rules aim a burst at the corner where four squares meet.
            if (aimed is not { } corner) return;
            at = new Vector3(corner.x, _height.CenterY(corner), corner.y);
            // Nothing flies to a corner of its own space.
            if (HorizontalGap(by.Position, at) > width * 0.75f) await FlyMonsterBolt(by, at, "acid");
            if (!GodotObject.IsInstanceValid(by) || !GodotObject.IsInstanceValid(_popupLayer)) return;
        }
        else
        {
            var way = (aimed is { } toward ? GridSpace.CreatureToWorld(toward, look.Moment == AbilityVfxMoment.Line && PartnerAt(evt.Source, toward) ? width : 1, TerrainHeightMap.Flat) - by.Position
                : HorizontalDirection(evt.Source, evt.Target)) * new Vector3(1, 0, 1);
            way = way.LengthSquared() > 0.0001f ? way.Normalized() : Vector3.Back;
            yaw = Mathf.Atan2(way.X, way.Z);
            by.Facing = new Vector2(way.X, way.Z);
            float edge = (width - 1) * 0.5f;
            if (look.Moment == AbilityVfxMoment.Aim) at += way * (look.Ahead + edge);
            else
            {
                at += way * (edge + 0.5f);
                // Walls and the partner cut a line short.
                float run = tiles.Count == 0 ? look.Ahead : tiles.Max(tile => (new Vector3(tile.x + 0.5f, 0, tile.y + 0.5f) - at * new Vector3(1, 0, 1)).Dot(way)) + 0.5f;
                stretch = Mathf.Clamp(run / look.Ahead, 0.1f, 1.5f);
            }
        }
        // The party hears a creature it has not found, and must not see from where.
        if (by.Presence != TokenPresence.Hidden)
        {
            var played = PlayStock(scene, by, at, scale, yaw, stretch);
            DrawVeil(look.Family, at, VeilImpactSeconds);
            Weigh(played);
            SpellEffectPlayed?.Invoke(played);
        }
        if (look.Second != null && _spellLibrary.For(look.Second) is { } answer)
            foreach (var caught in evt.Get<List<ICharacter>>(AbilityEventKeys.Targets) ?? new())
                if (TryGetUnit(caught.UniqueId, out var struck))
                    by.GetTree().CreateTimer(AnswerDelaySeconds + struck.Position.DistanceTo(by.Position) / FearSpeedMetres).Timeout += () => Answer(answer, struck);
        await Delay(AbilityEffectSeconds);
    }

    /// <summary>Whom the present trample has still to reach.</summary>
    private List<ICharacter> _inTheWay = new();

    /// <summary>One stride of a creature that runs others down.</summary>
    private void PlayStride(BattleEvent evt, UnitVisual3D by)
    {
        if (SpellVfxCatalog.AbilityLook(evt.Get<string>(AbilityEventKeys.Id)) is not { Moment: AbilityVfxMoment.Trail } look
            || by.Presence == TokenPresence.Hidden || _spellLibrary?.For(look.Family) is not { } scene || !GodotObject.IsInstanceValid(_popupLayer)) return;
        PF2eVec from = evt.Path![0], to = evt.Path[1];
        Weigh(PlayStock(scene, by, by.Position, yaw: Mathf.Atan2(to.x - from.x, to.y - from.y)));
        if (look.Second == null || _spellLibrary.For(look.Second) is not { } trodden) return;
        int width = evt.Source!.TileWidth;
        foreach (var under in _inTheWay.Where(c => Meets(to.x, width, c.GridPosition.x, c.TileWidth) && Meets(to.y, width, c.GridPosition.y, c.TileWidth)).ToList())
        {
            _inTheWay.Remove(under);
            if (TryGetUnit(under.UniqueId, out var struck)) Answer(trodden, struck);
        }
    }

    private static bool Meets(int a, int aWidth, int b, int bWidth) => a < b + bWidth && b < a + aWidth;

    private static float HorizontalGap(Vector3 a, Vector3 b) => new Vector2(a.X - b.X, a.Z - b.Z).Length();

    private bool PartnerAt(ICharacter source, PF2eVec square)
        => _units.Values.Any(unit => unit.Character != source && unit.Character.GridPosition.Equals(square) && unit.Character.TileWidth == source.TileWidth);

    private void Answer(PackedScene scene, UnitVisual3D struck)
    {
        if (!GodotObject.IsInstanceValid(struck) || !GodotObject.IsInstanceValid(_popupLayer)) return;
        var shown = PlayStock(scene, struck, struck.Position);
        Weigh(shown);
        struck.TakeSpell(shown.Flash, shown.FlashSeconds, Vector3.Zero, 0, hurt: false);
    }

    private async Task FlyMonsterBolt(UnitVisual3D by, Vector3 to, string element)
    {
        if (_spellLibrary?.LinkFor(MonsterBolt + element) is not { } bolt) return;
        var mouth = by.Position + Vector3.Up * by.GlowBodyHeight * HandHeightFraction;
        var shot = bolt.Instantiate<SpellBoltFx>();
        shot.EndOffset = to + Vector3.Up * BoltGroundClearance - mouth;
        shot.Position = mouth;
        _popupLayer.AddChild(shot);
        await Delay(shot.ArrivalSeconds, paced: false);
    }

    /// <summary>The look of the ability whose blow dealt this damage, for heroes and engine turns alike.</summary>
    private bool PlayBlow(UnitVisual3D on, BattleEvent evt, bool crit)
    {
        if (evt.Damage == null) return false;
        var action = evt.Outcomes.OfType<DamageOutcome>().FirstOrDefault(outcome => ReferenceEquals(outcome.Damage, evt.Damage))?.Action;
        AbilityVfxLook? look = null;
        // A Strike made inside an ability belongs to it; a reaction does not belong to what set it off.
        for (; action != null; action = action.IsReaction ? null : action.Parent)
            if ((look = SpellVfxCatalog.AbilityLook(action.ActionId)) != null) break;
        // An area ability already showed on everything it covers.
        if (look != null && look.Moment is not (AbilityVfxMoment.Hit or AbilityVfxMoment.Hit2))
            return true;
        if (look is not { Moment: AbilityVfxMoment.Hit or AbilityVfxMoment.Hit2 }) return false;

        _blows = _blowsOf == action!.Id ? _blows + 1 : 0;
        _blowsOf = action.Id;
        string family = look.Moment == AbilityVfxMoment.Hit2 && _blows % 2 == 1 && look.Second != null ? look.Second : look.Family;
        if (_spellLibrary?.For(family) is not { } scene) return false;
        var way = HorizontalDirection(evt.Source, evt.Target);
        var played = PlayStock(scene, on, on.Position, UnitSizeFactor(on) * (crit ? CriticalScale : 1f), Mathf.Atan2(way.X, way.Z));
        DrawVeil(family, on.Position, VeilImpactSeconds * 0.5f);
        Weigh(played);
        bool killed = on.Character.Health?.IsDead == true;
        on.TakeSpell(played.Flash, played.FlashSeconds, killed ? Vector3.Zero : way * played.Shove, played.HoldSeconds, hurt: !killed);
        _spellStruck.Add(evt.Damage);
        SpellEffectPlayed?.Invoke(played);
        return true;
    }
}
