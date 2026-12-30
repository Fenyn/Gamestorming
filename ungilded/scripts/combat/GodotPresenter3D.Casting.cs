using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using Ungilded.Data;
using Ungilded.Fx;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>The part of a spell seen before it resolves, the gathering light and the flight, and the
/// effects of abilities that are not spells.</summary>
public sealed partial class GodotPresenter3D
{
    private const float CastReleaseSeconds = 0.36f;
    private const float HandThrowSeconds = 0.08f;
    private const float CastLeanSeconds = 0.1f;
    private const float AbilityEffectSeconds = 0.45f;
    private const float BoltGroundClearance = 0.4f;

    private static SpellCastAction? CastOf(BattleEvent evt)
        => evt.Extra?.GetValueOrDefault(SpellCastKeys.Spell) as SpellCastAction;

    /// <summary>Gathers light at the caster, then flies any bolt; ends as it lands. False when the spell has no such look.</summary>
    private async Task<bool> PlayCasting(BattleEvent evt)
    {
        if (CastOf(evt) is not { } spell || SpellVfxCatalog.For(spell, evt.Source) is not { Cast: not null } found
            || !TryGet(evt.Source, out var caster) || !GodotObject.IsInstanceValid(_popupLayer)) return false;
        var profile = found.For(evt.Source);
        if (_spellLibrary?.For("hd-cast-" + profile.Cast) is not { } gather) return false;

        // A spell set on a square has no target in its event.
        if (evt.Extra?.GetValueOrDefault(SpellCastKeys.Aim) is PF2eVec aim
            && HorizontalGap(caster.Position, GridSpace.CreatureToWorld(aim, 1, TerrainHeightMap.Flat)) > evt.Source!.TileWidth * 0.75f)
            FaceAlong(caster, GridSpace.CreatureToWorld(aim, 1, TerrainHeightMap.Flat) - caster.Position);
        else FaceToward(caster, evt.Source, evt.Target);
        // The body's own casting clip, for art that has one. Its hand moves on between the light and the bolt.
        bool mouth = SpellVfxCatalog.FromMouth(spell.SpellId);
        float release = !mouth && caster.PlayAbility(EnemyActionClip.Cast, out float drawn) ? drawn : 0;
        var hand = SourceOf(caster, mouth) ?? BodySource(caster);
        PlayStock(gather, caster, caster.Position);
        var ends = BoltEnds(evt, spell, profile).ToArray();
        DrawVeil(profile.Family, ends.Length > 0 ? (caster.Position + ends[0].End) * 0.5f : caster.Position, CastReleaseSeconds + VeilImpactSeconds
            + (profile.Bolt != null && ends.Length > 0 ? Mathf.Min(0.5f, hand.DistanceTo(ends[0].End) / 17f) : 0));
        if (_spellLibrary.For("hd-hand-" + profile.Cast) is { } glow)
        {
            var light = PlayStock(glow, caster, SourceOf(caster, mouth, gathering: true) ?? hand);
            // The light goes forward with the hand.
            if (release > HandThrowSeconds) light.CreateTween().TweenProperty(light, "position", hand, HandThrowSeconds).SetDelay(release - HandThrowSeconds);
        }
        await Delay(Mathf.Max(release, CastReleaseSeconds), paced: false);
        if (!GodotObject.IsInstanceValid(caster)) return true;
        caster.FlashAttack(HeroLungeDistance * 0.6f, CastLeanSeconds, HeroLungeRecovery);

        if (profile.Bolt == null || _spellLibrary.LinkFor("hd-bolt-" + profile.Bolt) is not { } bolt) return true;
        float flight = 0;
        foreach (var (end, count, struck) in ends)
        {
            var shot = bolt.Instantiate<SpellBoltFx>();
            shot.EndOffset = end - hand;
            shot.Count = count;
            flight = Mathf.Max(flight, shot.ArrivalSeconds);
            if (_spellLibrary.For("hd-ping-" + profile.Bolt) is { } ping && struck != null)
                shot.EarlyHit += () => { if (GodotObject.IsInstanceValid(struck)) PingHit(PlayStock(ping, struck, struck.Position), struck); };
            shot.Position = hand;
            _popupLayer.AddChild(shot);
        }
        await Delay(flight, paced: false);
        return true;
    }

    private IEnumerable<(Vector3 End, int Count, UnitVisual3D? Struck)> BoltEnds(BattleEvent evt, SpellCastAction spell, SpellVfxProfile profile)
    {
        if (profile.Placement == SpellVfxPlacement.Area)
        {
            if (evt.Extra?.GetValueOrDefault(SpellCastKeys.Aim) is PF2eVec aim)
                yield return (new Vector3(aim.x, _height.CenterY(aim) + BoltGroundClearance, aim.y), 1, null);
            yield break;
        }
        var chosen = evt.Extra?.GetValueOrDefault(SpellCastKeys.Targets) as List<ICharacter>;
        if (chosen is not { Count: > 0 }) chosen = evt.Target != null ? new() { evt.Target } : new();
        // One target alone takes every shard of the cast; several share them as the player chose.
        int shards = Mathf.Max(1, spell.ActiveVariant?.MaxTargets ?? chosen.Count);
        foreach (var group in chosen.GroupBy(target => target.UniqueId))
            if (TryGetUnit(group.Key, out var struck))
                yield return (struck.Position + Vector3.Up * struck.HpBarHeight * ImpactHeightFraction,
                    chosen.Count == 1 ? shards : group.Count(), struck);
    }

    /// <summary>The mouth or casting hand drawn on screen, in the effects' own space, or null when the art marks none.</summary>
    private Vector3? SourceOf(UnitVisual3D unit, bool mouth, bool gathering = false)
        => GodotObject.IsInstanceValid(_popupLayer) && _popupLayer.IsInsideTree() && unit.SourcePoint(mouth, gathering) is { } drawn ? _popupLayer.ToLocal(drawn) : null;

    /// <summary>The usual height of a hand, for art that marks no point.</summary>
    private static Vector3 BodySource(UnitVisual3D unit) => unit.Position + Vector3.Up * unit.GlowBodyHeight * HandHeightFraction;

    private StockSpellFx PlayStock(PackedScene scene, UnitVisual3D on, Vector3 at, float? scale = null, float yaw = 0, float stretch = 1, Vector3? source = null)
    {
        var effect = scene.Instantiate<StockSpellFx>();
        effect.FxScale = scale ?? UnitSizeFactor(on);
        effect.CastYaw = yaw;
        effect.Stretch = stretch;
        effect.Position = at;
        effect.GroundPosition = at;
        effect.Origin = source;
        _popupLayer.AddChild(effect);
        return effect;
    }

    /// <summary>The creature's own clip for an ability, up to its contact frame.</summary>
    private async Task PlayAbilityClip(BattleEvent evt)
    {
        if (evt.Get<string>(AbilityEventKeys.Id) is not { } id || StudyDirector.Replaces(id) || !TryGet(evt.Source, out var actor)) return;
        if (id == PF2e.Actions.ChangeShapeAction.Id)
        {
            string? shape = evt.Get<string>(AbilityEventKeys.Shape);
            if (actor.BeginShapeChange(shape) is > 0 and var first)
            {
                await Delay(first, paced: false);
                if (GodotObject.IsInstanceValid(actor)) await Delay(actor.FinishShapeChange(shape), paced: false);
            }
            return;
        }
        // The way it breathes, not the way to the first one caught, or it would turn round as the breath starts.
        if (AreaLook(evt, id) is { Moment: AbilityVfxMoment.Aim or AbilityVfxMoment.Line } area) FaceAlong(actor, AimWay(evt, area, actor));
        else if (evt.Target != null && evt.Target != evt.Source) FaceToward(actor, evt.Source, evt.Target);
        if (actor.PlayAbility(id, out float impactDelay))
        {
            // The newcomer's own clip shows how it comes.
            if (_waiting?.Token == actor) RevealArrival(faded: false);
            await Delay(impactDelay, paced: false);
        }
        else if (SpellVfxCatalog.AbilityLook(id, evt.Source) != null && evt.Source?.Health?.CurrentHP > 0) actor.FlashAttack(HeroLungeDistance * 0.6f, CastLeanSeconds, HeroLungeRecovery);
    }

    private bool PlayAbilityEffect(BattleEvent evt)
    {
        if (AbilityOf(evt) is not { } id || StudyDirector.Replaces(id)) return false;
        if (SpellVfxCatalog.AbilityLook(id, evt.Source) is { } look) return PlayAbilityLook(evt, look);
        if (SpellVfxCatalog.AbilityFamily(id) is not { } family
            || _spellLibrary?.For(family) is not { } scene || !TryGet(evt.Target ?? evt.Source, out var on)) return false;
        var played = PlayStock(scene, on, on.Position);
        DrawVeil(family, on.Position, VeilImpactSeconds);
        Weigh(played);
        if (played.Flash.A > 0) on.TakeSpell(played.Flash, played.FlashSeconds, Vector3.Zero, played.HoldSeconds, hurt: false);
        SpellEffectPlayed?.Invoke(played);
        return true;
    }

    private const float SummonRiseSeconds = 0.3f;

    /// <summary>Plays a summon spell where its creature arrives, and lets the creature rise from it.</summary>
    public void PlaySummoning(SpellCastAction? spell, ICharacter caster, ICharacter creature)
    {
        if (!SpellVfxCatalog.Calls(spell) || SpellVfxCatalog.For(spell, caster) is not { } profile
            || _spellLibrary?.For(profile.Family) is not { } scene || !TryGet(creature, out var on)
            || !GodotObject.IsInstanceValid(_popupLayer)) return;
        var played = PlayStock(scene, on, on.Position);
        played.SpellId = spell!.SpellId;
        Weigh(played);
        on.Appear(SummonRiseSeconds);
        SpellEffectPlayed?.Invoke(played);
    }

    private const float DrainDelaySeconds = 0.16f;

    /// <summary>Carries what a spell tore out of its target back to the caster.</summary>
    private void DrawOut(string family, ICharacter from, ICharacter to, bool mouth = false)
    {
        if (_spellLibrary?.LinkFor("hd-bolt-" + family) is not { } packed || from.UniqueId == to.UniqueId
            || !TryGetUnit(from.UniqueId, out var source) || !TryGetUnit(to.UniqueId, out var caster)) return;
        var start = source.Position + Vector3.Up * source.HpBarHeight * ImpactHeightFraction;
        var stream = packed.Instantiate<SpellBoltFx>();
        stream.Position = start;
        stream.EndOffset = (SourceOf(caster, mouth) ?? BodySource(caster)) - start;
        stream.Count = stream.Heads.Count;
        stream.PlaybackDelay = DrainDelaySeconds;
        if (_spellLibrary.For("hd-ping-" + family) is { } ping)
            stream.EarlyHit += () => { if (GodotObject.IsInstanceValid(caster)) PlayStock(ping, caster, caster.Position); };
        _popupLayer.AddChild(stream);
    }

    private const float VeilImpactSeconds = 0.75f;

    private void DrawVeil(string family, Vector3 focus, float seconds)
    {
        // The weight belongs to the impact scene, so one table sets a spell's whole strength.
        if (_spellLibrary?.VeilFor(family) is not (> 0 and var strength)) return;
        _popupLayer.AddChild(new SpellVeil { Position = focus, Strength = strength, Lifetime = seconds });
    }

    private void PingHit(StockSpellFx ping, UnitVisual3D on)
    {
        Weigh(ping);
        on.TakeSpell(ping.Flash, ping.FlashSeconds, Vector3.Zero, 0, hurt: false);
    }

    private void Weigh(StockSpellFx effect) => effect.Shaken += trauma => Shake?.AddTrauma(trauma);

    /// <summary>Shakes the camera and moves every struck creature at once, before their numbers play in turn.</summary>
    private void LandSpell(StockSpellFx effect, SpellVfxCue cue, SpellCompletionEvent completed)
    {
        if (effect.Beats.Count > 0 && !cue.Echo) Weigh(effect);
        if (effect.Vanish > 0 && cue.Target != null && TryGetUnit(cue.Target.UniqueId, out var hidden)) hidden.Vanish(effect.Vanish);
        if (cue.Drain != null && cue.Target != null && completed.Caster != null) DrawOut(cue.Drain, cue.Target, completed.Caster);
        if (effect.Flash.A <= 0) return;
        void React(ICharacter? target, bool hurt)
        {
            if (target == null || !TryGetUnit(target.UniqueId, out var unit)) return;
            var from = cue.Placement != SpellVfxPlacement.Area && completed.Caster != null
                && TryGetUnit(completed.Caster.UniqueId, out var caster) ? caster.Position : effect.Position;
            var push = unit.Position - from;
            push.Y = 0;
            bool killed = target.Health?.IsDead == true;
            unit.TakeSpell(effect.Flash, effect.FlashSeconds, killed ? Vector3.Zero : push.Normalized() * effect.Shove,
                effect.HoldSeconds, hurt && !killed);
        }
        if (cue.Damage.Count == 0) { React(cue.Target, hurt: false); return; }
        foreach (var result in completed.Context?.TargetResults?.Where(result => !result.IsSecondaryDamage
            && result.DamageResult is { } damage && damage.TotalDamage + damage.TempHpAbsorbed > 0 && cue.Damage.Contains(damage)) ?? Enumerable.Empty<SpellTargetResult>())
        {
            _spellStruck.Add(result.DamageResult);
            React(result.Target, hurt: true);
        }
    }

    private static bool HealedByShownAbility(BattleEvent evt)
        => evt.Outcomes.OfType<HealingOutcome>().Any(healed => SpellVfxCatalog.AbilityFamily(healed.Action?.Action?.ActionId) != null);
}
