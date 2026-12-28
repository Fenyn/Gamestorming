using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using Ungilded.Fx;

namespace Ungilded.Combat;

public sealed partial class GodotPresenter3D
{
    private const float SpellPopupClearance = 1.0f;
    private const float WallSceneMetres = 4f;
    private const float SpellContactClearance = 0.25f;
    private EncounterEvents? _spellEvents;
    private SpellVfxLibrary? _spellLibrary;
    private readonly HashSet<DamageResult> _spellDamage = new();
    /// <summary>Damage whose creature already reacted as the effect landed.</summary>
    private readonly HashSet<DamageResult> _spellStruck = new();
    private readonly HashSet<HealingOutcome> _spellHealing = new();
    private readonly List<HealingOutcome> _pendingSpellHealing = new();
    private readonly HashSet<(ActionOccurrence Action, int Target)> _spellRecipients = new();

    /// <summary>Development capture seam, raised only when an effect was placed on the live board.</summary>
    public event Action<StockSpellFx>? SpellEffectPlayed;

    public void WatchSpellEffects(EncounterEvents events, SpellVfxLibrary? library)
    {
        StopSpellEffects();
        _spellEvents = events;
        _spellLibrary = library;
        if (library != null)
        {
            events.SpellResolved += OnSpellResolved;
            events.OnOutcome += OnSpellOutcome;
            events.ActionCommitted += OnActionCommitted;
        }
    }

    public void StopSpellEffects()
    {
        if (_spellEvents != null)
        {
            _spellEvents.SpellResolved -= OnSpellResolved;
            _spellEvents.OnOutcome -= OnSpellOutcome;
            _spellEvents.ActionCommitted -= OnActionCommitted;
            _lastAction = _areaShown = null;
        }
        _spellEvents = null;
        _spellLibrary = null;
        ClearSpellOutcomes();
    }

    private void ClearSpellOutcomes()
    {
        _spellDamage.Clear();
        _spellStruck.Clear();
        _spellHealing.Clear();
        _pendingSpellHealing.Clear();
        _spellRecipients.Clear();
    }

    private void OnSpellOutcome(CombatOutcome outcome)
    {
        if (outcome is not HealingOutcome { Action.Action: SpellAction } healed) return;
        // Lasting spells can start their immediate behavior after the cast-resolution notification.
        if (_spellRecipients.Contains((healed.Action, healed.Target.UniqueId))) _spellHealing.Add(healed);
        else _pendingSpellHealing.Add(healed);
    }

    private void OnSpellResolved(SpellCompletionEvent completed)
    {
        if (CancellationToken.IsCancellationRequested || !GodotObject.IsInstanceValid(_popupLayer)
            || !_popupLayer.IsInsideTree() || completed.Caster == null
            || !TryGetUnit(completed.Caster.UniqueId, out _)) return;
        var occurrence = _spellEvents?.RunningAction;
        bool InCast(HealingOutcome healed) => ReferenceEquals(healed.Action, occurrence)
            || ReferenceEquals(healed.Action?.Action, completed.Context?.SourceAction);
        var links = SpellVfxPlan.Links(completed.Context);
        var caught = Touched(completed.Context);
        foreach (var cue in SpellVfxPlan.From(completed.Context))
        {
            float delay = links.FirstOrDefault(link => ReferenceEquals(link.Target, cue.Target))?.Delay ?? 0;
            if (!TryPlaySpellEffect(cue, completed.Caster, delay, out var effect)) continue;
            if (occurrence != null && cue.Target != null) _spellRecipients.Add((occurrence, cue.Target.UniqueId));
            foreach (var damage in cue.Damage) _spellDamage.Add(damage);
            (effect.User, effect.Caught) = (completed.Caster.UniqueId, caught);
            LandSpell(effect, cue, completed);
            foreach (var healed in _pendingSpellHealing.Where(healed => ReferenceEquals(healed.Target, cue.Target)
                && InCast(healed)))
                _spellHealing.Add(healed);
            SpellEffectPlayed?.Invoke(effect);
        }
        foreach (var link in links) PlaySpellLink(link, completed.Caster);
        foreach (var path in SpellVfxPaths.From(completed.Context)) PlaySpellPath(path, completed.Caster, caught);
        _pendingSpellHealing.RemoveAll(healed => InCast(healed));
    }

    private bool TryPlaySpellEffect(SpellVfxCue cue, ICharacter caster, float delay, out StockSpellFx effect)
    {
        effect = null!;
        var packed = _spellLibrary?.For(cue.Family);
        if (packed == null) return false;
        Vector3 position;
        float scale;
        if (cue.Placement == SpellVfxPlacement.Area && cue.Tiles.Count > 0)
        {
            float x = (float)cue.Tiles.Average(tile => tile.x + 0.5);
            float z = (float)cue.Tiles.Average(tile => tile.y + 0.5);
            position = new(x, (float)cue.Tiles.Average(tile => _height.CenterY(tile)), z);
            float width = cue.Tiles.Max(t => t.x) - cue.Tiles.Min(t => t.x) + 1;
            float depth = cue.Tiles.Max(t => t.y) - cue.Tiles.Min(t => t.y) + 1;
            scale = Mathf.Clamp(Mathf.Max(width, depth) * 0.5f, 0.6f, 2.5f);
            if (cue.FootprintRadius > 0) scale = Mathf.Max(0.5f, Mathf.Max(width, depth) * 0.5f / cue.FootprintRadius);
            if (cue.Burst is { } burst && cue.FootprintRadius > 0)
            {
                // Walls and the board edge trim the tiles, so the drawn burst keeps the rule's own circle.
                position = new(burst.Corner.x, position.Y, burst.Corner.y);
                scale = burst.RadiusTiles / cue.FootprintRadius;
            }
            if (cue.Stretch is { } piece)
            {
                position = new(piece.X, position.Y, piece.Z);
                scale = piece.Length / WallSceneMetres;
            }
        }
        else
        {
            if (cue.Target == null || !TryGetUnit(cue.Target.UniqueId, out var target)) return false;
            position = target.Position;
            scale = UnitSizeFactor(target);
            if (cue.Placement == SpellVfxPlacement.Body)
            {
                var camera = _popupLayer.GetViewport().GetCamera3D();
                if (camera != null) position = _popupLayer.ToLocal(target.BodyEffectWorldPosition(camera,
                    ImpactHeightFraction, SpellContactClearance * scale));
                else position.Y += target.LiftMetres + target.HpBarHeight * ImpactHeightFraction;
            }
        }
        effect = packed.Instantiate<StockSpellFx>();
        effect.SpellId = cue.SpellId;
        effect.PlaybackDelay = delay;
        effect.Power = cue.Power;
        effect.FxScale = scale * (cue.Placement == SpellVfxPlacement.Area ? 1f : Mathf.Sqrt(cue.Power));
        effect.Position = position;
        effect.GroundPosition = new Vector3(position.X, position.Y, position.Z);
        if (cue.Target != null && TryGetUnit(cue.Target.UniqueId, out var groundedTarget))
            effect.GroundPosition = groundedTarget.Position;
        if (SpellVfxCatalog.Find(cue.SpellId)?.For(caster).AimFromCaster == true && TryGetUnit(caster.UniqueId, out var source))
        {
            var direction = effect.GroundPosition - source.Position;
            effect.CastYaw = Mathf.Atan2(direction.X, direction.Z);
            effect.Origin = SourceOf(source, SpellVfxCatalog.FromMouth(cue.SpellId));
        }
        if (cue.Stretch != null) effect.CastYaw = cue.Stretch.Yaw;
        _popupLayer.AddChild(effect);
        return true;
    }

    /// <summary>Everyone the spell did something to. A miss, or a save that shrugs all of it off, touches nobody.</summary>
    private static IReadOnlySet<int>? Touched(SpellContext? context)
        => context?.TargetResults?.Where(result => result.Target != null && !result.ConcealmentMiss
                && (result.RollKind == null || result.TargetAffected || result.ConditionApplied || result.DamageResult is { } damage && damage.TotalDamage + damage.TempHpAbsorbed > 0))
            .Select(result => result.Target.UniqueId).ToHashSet();

    private bool ConsumeSpellDamage(BattleEvent evt)
        => evt.Damage != null && _spellDamage.Remove(evt.Damage);

    private void PlaySpellLink(SpellVfxLinkCue cue, ICharacter caster)
    {
        var scene = _spellLibrary?.LinkFor(cue.Family);
        if (scene == null || !TryGetUnit(cue.Source.UniqueId, out var source)
            || !TryGetUnit(cue.Target.UniqueId, out var target)) return;
        var camera = _popupLayer.GetViewport().GetCamera3D();
        Vector3 Contact(UnitVisual3D unit) => camera != null
            ? _popupLayer.ToLocal(unit.BodyEffectWorldPosition(camera, ImpactHeightFraction,
                SpellContactClearance * UnitSizeFactor(unit)))
            : unit.Position + Vector3.Up * (unit.LiftMetres + unit.HpBarHeight * ImpactHeightFraction);
        var start = (cue.Source == caster ? SourceOf(source, mouth: false) : null) ?? Contact(source);
        var link = scene.Instantiate<SpellLinkFx>();
        link.Position = start;
        link.EndOffset = Contact(target) - start;
        link.FxScale = UnitSizeFactor(target) * Mathf.Sqrt(cue.Power);
        link.PlaybackDelay = cue.Delay;
        _popupLayer.AddChild(link);
    }

    private bool ConsumeSpellHealing(BattleEvent evt)
    {
        bool matched = false;
        foreach (var healed in evt.Outcomes.OfType<HealingOutcome>())
            matched |= _spellHealing.Remove(healed);
        return matched;
    }

    private void PlaySpellPath(SpellVfxPathCue cue, ICharacter caster, IReadOnlySet<int>? caught)
    {
        var scene = _spellLibrary?.LinkFor(cue.Family);
        if (scene == null) return;
        Vector3 At(PF2e.Vector2 point) => new(point.x,
            _height.CenterY(new PF2e.Vector2Int((int)MathF.Floor(point.x), (int)MathF.Floor(point.y)))
                + ImpactHeightFraction, point.y);
        var link = scene.Instantiate<SpellLinkFx>();
        link.Position = (TryGetUnit(caster.UniqueId, out var source) ? SourceOf(source, mouth: false) : null) ?? At(cue.Start);
        link.EndOffset = At(cue.End) - link.Position;
        link.FxScale = Mathf.Sqrt(cue.Power);
        (link.User, link.Caught) = (caster.UniqueId, caught);
        _popupLayer.AddChild(link);
    }
}
