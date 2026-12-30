using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.Utilities;
using Ungilded.Terrain;
using Ungilded.Fx;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

public partial class GodotPresenter3D
{
    private const float AnswerDelaySeconds = 0.2f;
    /// <summary>A little longer than the board takes to look at who can be seen.</summary>
    private const float TokenRefreshSeconds = 0.3f;
    private const float CriticalScale = 1.2f;
    /// <summary>The Strike rolled last, by its name on the stat block.</summary>
    private string? _strike;
    private ICharacter? _strikeBy;
    private long _blowsOf;
    private int _blows;

    private ActionOccurrence? _lastAction;
    /// <summary>The monster action whose area is already on the board when its ActionUsed comes.</summary>
    private ActionOccurrence? _areaShown;

    private void OnActionCommitted(ActionOccurrence occurrence)
    {
        if (occurrence is { IsReaction: false, Parent: null }) _lastAction = occurrence;
        if (occurrence.ActionId == SpellVfxCatalog.CutFree) _limbsBefore = LimbsHolding;
    }

    /// <summary>How many tongues and strands held someone when a Cut Free began. The rules say only in the log whether the cut worked.</summary>
    private int _limbsBefore;

    private int LimbsHolding => _units.Values.Sum(unit => LimbRules.LimbsOn(unit.Character).Count);

    private const string ReloadId = "reload";

    /// <summary>The ability an ActionUsed is about. The engine's own turns do not name it, so it is the last action
    /// that creature paid for.</summary>
    private string? AbilityOf(BattleEvent evt)
        => evt.Extra?.GetValueOrDefault(SpellCastKeys.Ability) as string
            ?? (evt.Source != null && _lastAction?.Actor == evt.Source ? _lastAction.ActionId : null);

    /// <summary>Plays the look of an ability that is not a blow. False when it has none.</summary>
    private bool PlayAbilityLook(BattleEvent evt, AbilityVfxLook look)
    {
        if (look == SpellVfxCatalog.AbilityLook(SpellVfxCatalog.CutFree) && LimbsHolding >= _limbsBefore) return true;
        // It comes out of a jump somewhere else.
        if (look is { Moment: AbilityVfxMoment.Self, Second: { } exit } && _spellLibrary?.For(exit) is { } arrival && TryGet(evt.Source, out var jumper))
        {
            Answer(arrival, jumper);
            return true;
        }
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
        var played = PlayStock(scene, on, at, look.Ahead > 0 ? 1f : null, yaw, source: look.Moment == AbilityVfxMoment.Aim ? SourceOf(on, mouth: true) : null);
        played.User = evt.Source?.UniqueId;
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

    /// <summary>One id can stand for several shapes. A name such as "All-Made-One (Fire)" picks the row id-fire, and an area set
    /// down away from its user picks the row id-far.</summary>
    private AbilityVfxLook? ShapeLook(BattleEvent evt, string id)
    {
        if (evt.Description is { } text && text.EndsWith(')') && text.LastIndexOf('(') is >= 0 and var from
            && SpellVfxCatalog.AbilityLook(id + "-" + text[(from + 1)..^1].ToLowerInvariant()) is { } named) return named;
        return evt.Extra?.GetValueOrDefault(AbilityEventKeys.Aim) is PF2eVec aim && TryGet(evt.Source, out var by)
            && HorizontalGap(by.Position, new Vector3(aim.x, 0, aim.y)) > evt.Source!.TileWidth * 0.75f ? SpellVfxCatalog.AbilityLook(id + "-far") : null;
    }

    private static DamageType? DamageKind(BattleEvent evt) => evt.Extra?.GetValueOrDefault(AbilityEventKeys.Damage) as DamageType?;

    /// <summary>The look an ability shows as it starts, or null when it only shows on what it hits.</summary>
    private AbilityVfxLook? AreaLook(BattleEvent evt, string id)
        => (ShapeLook(evt, id) ?? SpellVfxCatalog.BlowLook(id, DamageKind(evt), evt.Source)) is { } look
            ? look.Moment is AbilityVfxMoment.Hit or AbilityVfxMoment.Hit2 ? look.Before : look : null;

    /// <summary>The level way a breath or a line goes from its user: to the aimed square, else to the target.</summary>
    private Vector3 AimWay(BattleEvent evt, AbilityVfxLook look, UnitVisual3D by)
    {
        var way = (evt.Extra?.GetValueOrDefault(AbilityEventKeys.Aim) is PF2eVec aim
            ? GridSpace.CreatureToWorld(aim, look.Moment == AbilityVfxMoment.Line && PartnerAt(evt.Source!, aim) ? evt.Source!.TileWidth : 1, TerrainHeightMap.Flat) - by.Position
            : HorizontalDirection(evt.Source, evt.Target)) * new Vector3(1, 0, 1);
        return way.LengthSquared() > 0.0001f ? way.Normalized() : Vector3.Back;
    }

    private static void FaceAlong(UnitVisual3D unit, Vector3 way) => unit.Facing = new Vector2(way.X, way.Z);

    /// <summary>A monster's breath, wave or roar over the squares it takes in, before anyone saves against it.</summary>
    private async Task PlayMonsterArea(BattleEvent evt)
    {
        _bombKind = DamageKind(evt);
        if (evt.Get<string>(AbilityEventKeys.Id) is not { } id || AreaLook(evt, id) is not { } look
            || _spellLibrary?.For(look.Family) is not { } scene || !TryGet(evt.Source, out var by) || !GodotObject.IsInstanceValid(_popupLayer)) return;
        // One that shows itself to do this is drawn as hidden until the board looks again.
        if (by.Presence == TokenPresence.Hidden && !PF2e.Spellcasting.Illusions.InvisibilityRules.IsInvisible(evt.Source!)) await Delay(TokenRefreshSeconds, paced: false);
        // Something set off by another creature's action must not use up that action's own effect.
        if (_lastAction?.Actor == evt.Source) _areaShown = _lastAction;
        if (look.Moment == AbilityVfxMoment.Trail)
        {
            _inTheWay = evt.Get<List<ICharacter>>(AbilityEventKeys.Targets)?.ToList() ?? new();
            return;
        }
        if (look.Moment is AbilityVfxMoment.Self or AbilityVfxMoment.Target or AbilityVfxMoment.Reach or AbilityVfxMoment.Tile)
        {
            PlayMonsterTrick(evt, id, look, scene, by);
            await Delay(AbilityEffectSeconds);
            return;
        }
        int width = evt.Source!.TileWidth;
        var tiles = evt.Get<List<PF2eVec>>(AbilityEventKeys.Tiles) ?? new();
        if (look.Moment == AbilityVfxMoment.Arrive && _onArrival != evt && tiles.Any(tile => AreaCalculator.GetPF2eDistance(evt.Source.GridPosition, width, tile, 1) > look.Ahead))
        {
            _onArrival = evt;
            return;
        }
        PF2eVec? aimed = evt.Extra?.GetValueOrDefault(AbilityEventKeys.Aim) is PF2eVec square ? square : null;
        var at = by.Position;
        float scale = 1, stretch = 1, yaw = 0;
        if (look.Moment is AbilityVfxMoment.Around or AbilityVfxMoment.Arrive) scale = (look.Ahead + width * 0.5f) / (look.Ahead + 0.5f);
        else if (look.Moment == AbilityVfxMoment.Space) scale = width * 0.5f / look.Ahead;
        else if (look.Moment == AbilityVfxMoment.Burst)
        {
            // The rules aim a burst at the corner where four squares meet.
            if (aimed is not { } corner) return;
            at = new Vector3(corner.x, _height.CenterY(corner), corner.y);
            // Nothing flies to a corner of its own space.
            if (HorizontalGap(by.Position, at) > width * 0.75f) await FlyMonsterBolt(by, at, look.Bolt, mouth: true);
            if (!GodotObject.IsInstanceValid(by) || !GodotObject.IsInstanceValid(_popupLayer)) return;
        }
        else
        {
            var way = AimWay(evt, look, by);
            yaw = Mathf.Atan2(way.X, way.Z);
            FaceAlong(by, way);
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
            var played = PlayStock(scene, by, at, scale, yaw, stretch, SourceOf(by, mouth: true));
            played.User = evt.Source.UniqueId;
            played.Caught = (evt.Get<List<ICharacter>>(AbilityEventKeys.Targets) ?? new()).Select(caught => caught.UniqueId).ToHashSet();
            DrawVeil(look.Family, at, VeilImpactSeconds);
            Weigh(played);
            SpellEffectPlayed?.Invoke(played);
        }
        if (DispersalRules.IsDispersed(evt.Source)) by.SetSeenToDisperse(true);
        if (look.Second != null && _spellLibrary.For(look.Second) is { } answer)
            foreach (var caught in evt.Get<List<ICharacter>>(AbilityEventKeys.Targets) ?? new())
                if (TryGetUnit(caught.UniqueId, out var struck))
                    by.GetTree().CreateTimer(AnswerDelaySeconds + struck.Position.DistanceTo(by.Position) / FearSpeedMetres).Timeout += () => Answer(answer, struck);
        if (SpellVfxCatalog.Drinks(id))
            foreach (var bitten in evt.Get<List<ICharacter>>(AbilityEventKeys.Targets) ?? new()) DrawOut(BloodDrain, bitten, evt.Source, mouth: true);
        await Delay(AbilityEffectSeconds);
    }

    /// <summary>An area announced before the Stride that takes its creature there.</summary>
    private BattleEvent? _onArrival;

    private async Task PlayOnArrival(BattleEvent moved)
    {
        if (_onArrival is not { } waiting || waiting.Source != moved.Source) return;
        await PlayMonsterArea(waiting);
        _onArrival = null;
    }

    /// <summary>Whom the present trample has still to reach.</summary>
    private List<ICharacter> _inTheWay = new();

    /// <summary>One stride of a creature that runs others down.</summary>
    private void PlayStride(BattleEvent evt, UnitVisual3D by)
    {
        var ability = SpellVfxCatalog.AbilityLook(evt.Get<string>(AbilityEventKeys.Id), evt.Source);
        if ((ability?.Before ?? ability) is not { Moment: AbilityVfxMoment.Trail } look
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

    private async Task FlyMonsterBolt(UnitVisual3D by, Vector3 to, string element, bool mouth)
    {
        if (_spellLibrary?.LinkFor(MonsterBolt + element) is not { } bolt) return;
        var from = SourceOf(by, mouth) ?? BodySource(by);
        var shot = bolt.Instantiate<SpellBoltFx>();
        shot.EndOffset = to + Vector3.Up * BoltGroundClearance - from;
        shot.Position = from;
        _popupLayer.AddChild(shot);
        await Delay(shot.ArrivalSeconds, paced: false);
    }

    /// <summary>What a creature throws crosses the board before the blow, hit or miss, unless its own clip already threw it.</summary>
    private async Task ThrowAtTarget(UnitVisual3D by, BattleEvent evt)
    {
        string? id = evt.Get<string>(AbilityEventKeys.Id);
        if (!TryGet(evt.Target, out var on)) return;
        if (by.Projectile == null && SpellVfxCatalog.AbilityLook(id, evt.Source)?.Flies is { } thing)
            await FlyMonsterBolt(by, on.Position + Vector3.Up * on.HpBarHeight * ImpactHeightFraction, thing, mouth: false);
        if (id == SpellVfxCatalog.SicknessBomb && _bombKind == null && _spellLibrary?.For(SpellVfxCatalog.AbilityLook(id)!.Family) is { } reek
            && GodotObject.IsInstanceValid(_popupLayer) && GodotObject.IsInstanceValid(on))
        {
            var broken = PlayStock(reek, on, on.Position);
            Weigh(broken);
            SpellEffectPlayed?.Invoke(broken);
        }
    }

    /// <summary>The damage the bomb being thrown holds. None is the sickness.</summary>
    private DamageType? _bombKind;

    /// <summary>The look of the ability whose blow dealt this damage, for heroes and engine turns alike.</summary>
    private bool PlayBlow(UnitVisual3D on, BattleEvent evt, bool crit)
    {
        if (evt.Damage == null) return false;
        var action = evt.Outcomes.OfType<DamageOutcome>().FirstOrDefault(outcome => ReferenceEquals(outcome.Damage, evt.Damage))?.Action;
        AbilityVfxLook? look = null;
        ActionOccurrence? strike = null;
        string? made = _strikeBy == evt.Source ? _strike : null;
        // A Strike made inside an ability belongs to it; a reaction does not belong to what set it off.
        for (; action != null; action = action.IsReaction ? null : action.Parent)
        {
            strike = action;
            if ((look = SpellVfxCatalog.BlowLook(action.ActionId, evt.Damage.DamageType, evt.Source, made)) != null) break;
        }
        // A Strike that only takes hold deals 0, and the rules keep no record of that.
        if (action == null && evt.IntValue == 0 && SpellVfxCatalog.StrikeLook("strike", evt.Source, made) is { Moment: AbilityVfxMoment.Hit } hold)
            return ShowBlow(on, evt, hold.Family, crit);
        if (look == null && strike != null && (look = SpellVfxCatalog.StrikeLook("strike", evt.Source, made, AddedDamage(evt.Damage))) != null) action = strike;
        // An area ability already showed on everything it covers.
        if (look != null && look.Moment is not (AbilityVfxMoment.Hit or AbilityVfxMoment.Hit2))
            return true;
        if (look is not { Moment: AbilityVfxMoment.Hit or AbilityVfxMoment.Hit2 }) return false;

        _blows = _blowsOf == action!.Id ? _blows + 1 : 0;
        _blowsOf = action.Id;
        string family = look.Moment == AbilityVfxMoment.Hit2 && _blows % 2 == 1 && look.Second != null ? look.Second : look.Family;
        return ShowBlow(on, evt, family, crit);
    }

    /// <summary>The kind of damage a hit adds to the Strike's own.</summary>
    private static DamageType? AddedDamage(DamageResult damage)
        => damage.BonusDamageEntries?.Where(entry => entry.Total > 0 && entry.Type != damage.DamageType).Select(entry => (DamageType?)entry.Type).FirstOrDefault();

    /// <summary>The look of an ordinary hit. The creature's own flinch and flash stay as they are.</summary>
    private bool ShowHit(UnitVisual3D on, BattleEvent evt, bool crit)
    {
        if (!GodotObject.IsInstanceValid(_popupLayer) || SpellVfxCatalog.HitLook(evt.DamageType, crit) is not { } look || _spellLibrary?.For(look.Family) is not { } scene) return false;
        var way = HorizontalDirection(evt.Source, evt.Target);
        PlayStock(scene, on, on.Position, UnitSizeFactor(on), Mathf.Atan2(way.X, way.Z));
        return true;
    }

    private bool ShowBlow(UnitVisual3D on, BattleEvent evt, string family, bool crit)
    {
        if (_spellLibrary?.For(family) is not { } scene) return false;
        var way = HorizontalDirection(evt.Source, evt.Target);
        var played = PlayStock(scene, on, on.Position, UnitSizeFactor(on) * (crit ? CriticalScale : 1f), Mathf.Atan2(way.X, way.Z));
        DrawVeil(family, on.Position, VeilImpactSeconds * 0.5f);
        Weigh(played);
        bool killed = on.Character.Health?.IsDead == true;
        on.TakeSpell(played.Flash, played.FlashSeconds, killed ? Vector3.Zero : way * played.Shove, played.HoldSeconds, hurt: !killed);
        _spellStruck.Add(evt.Damage!);
        SpellEffectPlayed?.Invoke(played);
        return true;
    }

    /// <summary>What a monster's hit leaves on the one it hit, such as venom or a hold. It plays over the hit and nothing waits for it.</summary>
    private void MarkHit(BattleEvent evt)
    {
        if (SpellVfxCatalog.ExtraFamily(evt.Get<string>(AbilityEventKeys.Id), evt.Source) is { } family
            && _spellLibrary?.For(family) is { } mark && TryGet(evt.Target, out var struck)) Answer(mark, struck);
    }
}
