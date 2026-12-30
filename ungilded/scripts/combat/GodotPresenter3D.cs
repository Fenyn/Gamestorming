using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using Ungilded.Fx;
using Ungilded.Terrain;
using Godot;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// Turns the engine's awaitable <see cref="BattleEvent"/> stream into 3D board animations. Registered
/// as the <see cref="CombatSession"/> presenter; each <c>await Present(evt)</c> blocks until the
/// matching tween/delay finishes (the animation gate), so player and AI turns pace identically.
/// Positions/tweens live in world space via
/// <see cref="GridSpace"/>, and facing is driven from per-step movement deltas.
/// </summary>
public sealed partial class GodotPresenter3D
{
    private const float MoveDuration = 0.14f;
    private const float AttackDuration = 0.14f;
    private const float PauseDuration = 0.25f;

    /// <summary>Gate held on a hero's CreatureDied, while the corpse tint starts. A creature's gate is
    /// its <see cref="DeathDust.SweepSeconds"/> instead (<see cref="Disintegrate"/>).</summary>
    private const float DeathDuration = 0.3f;

    /// <summary>Fraction of a unit's HP-bar height at which a blow is judged to land — the spark's
    /// origin and the acid splash's impact height. Reading it off the bar is what makes one number
    /// work for a 1.75 m hero and a 0.9 m rat.</summary>
    private const float ImpactHeightFraction = 0.6f;

    /// <summary>Fraction of the thrower's body height a thrown flask leaves from.</summary>
    private const float HandHeightFraction = 0.6f;

    /// <summary>HP-bar height under which a heal plays <see cref="TreatWounds"/>' low (rat-sized)
    /// wrap. The effect's author cut the two sets at a body height of about 0.85 m. The bar is read
    /// instead of the body because a Mana Seed hero reports no body height.</summary>
    private const float LowHealBarHeight = 0.85f;

    /// <summary>Height above a unit's own HP bar at which its damage number spawns, clearing the bar
    /// and the name label (which sits 0.22 m over the bar).</summary>
    private const float PopupClearance = 0.45f;

    // A hero's swing art already carries the strike, so its root lunge shrinks to a lean that drifts
    // forward across the wind-up and recovers after — the old 0.2 m hop fought the planted-feet pose.
    // Enemies (no swing art) keep the original hop, which is all the attack read they have.
    private const float HeroLungeDistance = 0.09f;
    private const float HeroLungeRecovery = 0.16f;

    private readonly Dictionary<int, UnitVisual3D> _units = new();
    private readonly Node3D _popupLayer;

    /// <summary>
    /// Camera trauma sink for the punchy beats (crits, deaths). Optional: a headless or standalone
    /// presenter has no camera rig, and combat simply plays without shake.
    /// </summary>
    public ShakePivot? Shake { get; set; }

    /// <summary>
    /// Camera focus sink: lands on each unit as its turn starts and tracks it while it walks.
    /// Optional for the same reason as <see cref="Shake"/>.
    /// </summary>
    public ICameraFocus? Focus { get; set; }

    /// <summary>The board's wall cut, so an effect on the ground sits on the masonry as it is drawn
    /// this frame. Optional: without it the terrain's own heights are used.</summary>
    public TerrainCutaway? Cutaway { get; set; }

    /// <summary>Multiplier on the beats between board events and on the damage numbers: 1.25 plays
    /// them a quarter slower. Walking and a swing clip's impact frame keep their own timing.</summary>
    public float Pace { get; set; } = 1f;

    /// <summary>
    /// Where the board's surface is. Tokens are tweened to — and snapped to — the tile centre height
    /// from here. <see cref="TerrainHeightMap.Flat"/> reproduces the flat board exactly (every Y is 0).
    /// </summary>
    private readonly TerrainHeightMap _height;

    /// <summary>
    /// The encounter's cancellation token, set by <see cref="CombatScene"/> from the same source it
    /// cancels in <c>_ExitTree</c>. Every pacing delay and tween wait below observes it so a
    /// mid-animation scene exit unblocks the pipeline (a pacing delay throws OperationCanceled up
    /// through the loop; a tween wait — whose Finished never fires once the tween is freed — is released
    /// by the registration) instead of parking a continuation that later resumes on disposed nodes.
    /// Defaults to None so a headless / standalone presenter behaves exactly as before.
    /// </summary>
    public CancellationToken CancellationToken { get; set; } = CancellationToken.None;

    /// <param name="heightMap">Board surface heights; pass <see cref="TerrainHeightMap.Flat"/> for a flat board.</param>
    public GodotPresenter3D(Node3D popupLayer, TerrainHeightMap heightMap)
    {
        _popupLayer = popupLayer;
        _height = heightMap;
    }

    /// <summary>Raised as the engine applies a registered unit's damage, which happens while the action resolves and
    /// before its events are presented.</summary>
    public event System.Action<PF2e.Events.DamageEvent>? DamageApplied;

    private readonly Dictionary<int, System.Action> _unwatch = new();

    public void RegisterUnit(ICharacter character, UnitVisual3D visual)
    {
        _units[character.UniqueId] = visual;
        // An eidolon shares its summoner's pool: one event per hit, not one per token.
        if (_unwatch.ContainsKey(character.UniqueId) || character.Health is not { } health
            || !_rolledPools.Add(health)) return;
        System.Action<PF2e.Events.DamageEvent> rolled = e => DamageApplied?.Invoke(e);
        health.OnDamageTaken += rolled;
        _unwatch[character.UniqueId] = () => { health.OnDamageTaken -= rolled; _rolledPools.Remove(health); };
    }

    /// <summary>How many unit visuals are registered. The reset spike asserts on it.</summary>
    public int UnitCount => _units.Count;

    /// <summary>Drop one unit's visual. Call before the node is freed.</summary>
    public void UnregisterUnit(ICharacter character)
    {
        _units.Remove(character.UniqueId);
        if (_unwatch.Remove(character.UniqueId, out var unwatch)) unwatch();
    }

    public void RetireUnit(ICharacter character)
    {
        if (!_units.TryGetValue(character.UniqueId, out var visual)) return;
        visual.DisablePicking();
        if (character.Health?.IsDead == true) return; // retain the pending death animation / corpse
        visual.Hide();
        visual.QueueFree();
        UnregisterUnit(character);
    }

    /// <summary>
    /// Drop every registration. The scene calls this when it resets for the next encounter, so the
    /// map never hands out a visual whose node was freed with the previous board.
    /// </summary>
    public void ClearUnits()
    {
        StopSpellEffects();
        _units.Clear();
        foreach (var unwatch in _unwatch.Values) unwatch();
        _unwatch.Clear();
    }

    /// <summary>A big moment on the board, such as a hero's fall. No new roll starts until it is over.</summary>
    public Task BoardMoment { get; set; } = Task.CompletedTask;

    public async Task Present(BattleEvent evt)
    {
        CancellationToken.ThrowIfCancellationRequested();
        foreach (var visual in _units.Values)
            if (GodotObject.IsInstanceValid(visual)) visual.RefreshSize(_height);
        await PresentEvent(evt);
        PresentSwallowed(evt);
    }

    private async Task PresentEvent(BattleEvent evt)
    {
        switch (evt.Type)
        {
            case BattleEventType.TurnStarted:
            {
                ClearSpellOutcomes();
                // The gate holds until the camera has arrived, so a player's bands appear on a
                // view that is already framing the actor rather than sliding under it.
                float gate = PauseDuration;
                if (TryGet(evt.Source, out var turnUnit))
                {
                    turnUnit.SetActive(true);
                    if (Focus != null)
                    {
                        Focus.FocusOn(turnUnit.GlobalPosition, Focus.FocusSeconds, turnStart: true);
                        gate = Mathf.Max(gate, Focus.FocusSeconds);
                    }
                }
                await Delay(gate);
                break;
            }

            case BattleEventType.TurnEnded:
                if (TryGet(evt.Source, out var endUnit))
                {
                    endUnit.SetActive(false);
                    endUnit.PresentHold();
                    // A free grab after a hit sends no ActionUsed.
                    endUnit.GrabResolved();
                }
                break;

            case BattleEventType.ConditionApplied:
                if (TryGet(evt.Source, out var holder)) holder.PresentHold();
                break;

            case BattleEventType.TurnDelayed:
                if (TryGet(evt.Source, out var delayedUnit)) delayedUnit.SetActive(false);
                break;

            case BattleEventType.MovementStarted:
                // Two roles, distinguished by whether a Path rides along:
                //  • Stride/Fly CUE (no Path): the walk is animated one tile at a time by the
                //    MovementStep events that follow, so per-tile Reactive-Strike reactions resolve
                //    BETWEEN segments. Here we only raise the walk-animation state; MovementCompleted
                //    lowers it. Animating the whole path here would race ahead of the reaction prompts.
                //  • Slide (2-point Path): Step / forced-move / charge re-sync — a single reaction-free
                //    hop. Animate it immediately, exactly as before (SetMoving is bracketed inside).
                if (TryGet(evt.Source, out var moveUnit))
                {
                    // Someone who gets out of a monster is seen on the way out.
                    if (Around(evt.Source) == null) moveUnit.SetSwallowedBy(null);
                    // An action that walked its mover step by step can report the whole move again when it ends.
                    _broughtAlong = evt.Path is { Count: >= 2 } && (evt.Get(BattleEventKeys.ForcedMove, false) || evt.Path[0] != evt.Path[^1])
                        && moveUnit.Position.IsEqualApprox(BodyPlace(evt.Source, evt.Path[^1]));
                    if (_broughtAlong) break;
                    if (evt.Path is { Count: >= 2 })
                        await AnimateMovement(moveUnit, evt.Path, evt.Get(BattleEventKeys.ForcedMove, false));
                    else
                    {
                        moveUnit.SetMoving(true, evt.Get(AbilityEventKeys.Id, ""));
                        PlanWalk(moveUnit, evt.Get<List<PF2eVec>>(PlannedPathKey));
                    }
                }
                break;

            case BattleEventType.MovementStep:
                // One stride segment (from -> to). The tile-exit reaction check already resolved in the
                // executor before this was emitted (the prompt appeared while the token still sat on
                // `from`); now walk the single tile. Walk state stays raised across the whole stride.
                if (evt.Path is { Count: >= 2 } && TryGet(evt.Source, out var stepUnit))
                {
                    stepUnit.BeginStep(Ground(evt.Path[0], evt.Path[1]));
                    // A Fly or Burrow step carries the altitude it ends at; the lift rides the segment.
                    stepUnit.ShowStep(evt.Path[1], evt.Extra?.ContainsKey(FlightRules.AltitudeEventKey) == true ? evt.Get(FlightRules.AltitudeEventKey, 0) : null,
                        StepSeconds(stepUnit, evt.Path[0], evt.Path[1]));
                    SoundStep(evt);
                    var moves = new List<Task> { AnimateSegment(stepUnit, evt.Path[0], evt.Path[1]) };
                    // Who it holds goes along. Their own move events follow the step, already played.
                    foreach (var held in MonsterGrabRules.Held(evt.Source))
                        if (TryGet(held, out var heldUnit) && !heldUnit.Position.IsEqualApprox(BodyPlace(held, held.GridPosition)))
                        {
                            heldUnit.SetPushed();
                            moves.Add(AnimateSegment(heldUnit, held.GridPosition, held.GridPosition, turns: false, follow: false));
                        }
                    await Task.WhenAll(moves);
                    PlayStride(evt, stepUnit);
                }
                break;

            case BattleEventType.MovementCompleted:
                // Reconcile-only: the per-segment walk (or the slide) already placed the token, so
                // snapping to the authoritative GridPosition is a no-op — even on a reaction-cancelled
                // stride, where the token stopped on the tile the rules left it on (no teleport back).
                if (TryGet(evt.Source, out var movedUnit))
                {
                    movedUnit.SetMoving(false);
                    movedUnit.PlaceOnGround(evt.Source.GridPosition, _height);
                    movedUnit.ShowAltitude(evt.Source.AltitudeFeet);
                }
                // The Strike that ends a pounce or a charge comes without a beat between.
                if (evt.Get(AbilityEventKeys.Id, "") == "" && !_broughtAlong) await Delay(PauseDuration);
                _broughtAlong = false;
                await PlayOnArrival(evt);
                break;

            case BattleEventType.AttackRolled:
            {
                // The gate is normally a beat for the lunge, but a hero's swing clip stretches it to
                // the clip's STRIKE frame — so the DamageDealt that follows spawns its spark and its
                // number exactly as the axe bites, instead of ahead of the animation that caused them.
                float gate = AttackDuration;
                bool clipGate = false;
                (_strike, _strikeBy) = (evt.Get<string>(BattleEventKeys.Strike), evt.Source);
                bool thrown = evt.Get(BombEventKeys.Thrown, false) || SpellVfxCatalog.Throws(evt.Get<string>(AbilityEventKeys.Id));
                if (TryGet(evt.Source, out var attacker))
                {
                    FaceToward(attacker, evt.Source, evt.Target);
                    if (thrown ? attacker.PlayThrow(out float impactDelay)
                        : attacker.PlayStrike(evt.Get(BattleEventKeys.Strike, ""), evt.Get(BattleEventKeys.RangedStrike, false), out impactDelay,
                            evt.Get(AbilityEventKeys.Id, "")))
                    {
                        gate = impactDelay;
                        clipGate = true;
                        attacker.FlashAttack(HeroLungeDistance, gate, HeroLungeRecovery);
                    }
                    else
                    {
                        attacker.FlashAttack();
                    }
                }
                if (TryGet(evt.Target, out var dodger)) dodger.BlowComes();
                // The clip's STRIKE frame keeps the clip's own time, or the spark would trail the bite.
                await Delay(gate, paced: !clipGate);
                SoundSwing(evt, thrown);
                // A bomb leaves the hand at the end of the lunge and the gate holds for its flight, so
                // the miss reaction below and the DamageDealt splash both come as it lands.
                if (TryGet(evt.Source, out var strikingUnit))
                {
                    if (thrown) await ThrowFlask(strikingUnit, evt.Target);
                    else if (strikingUnit.Projectile is { } shot) await ThrowSprite(strikingUnit, evt, shot.Scene, shot.From);
                    else PlayAttackAccent(strikingUnit, evt.Target, evt.Degree < DegreeOfSuccess.Success);
                    await ThrowAtTarget(strikingUnit, evt);
                }

                // A whiff gets no spark — nothing connected. The defender ducks away on the frame the
                // blow arrives and takes the MISS/FUMBLE callout instead.
                if (evt.Degree.HasValue && evt.Degree.Value < DegreeOfSuccess.Success
                    && TryGet(evt.Target, out var missTarget))
                {
                    Sound("miss");
                    missTarget.PlayDodgeLean(HorizontalDirection(evt.Source, evt.Target));
                    SpawnPopup(DamagePopup3D.Create(0, null, evt.Degree), missTarget);
                }
                if (evt.Degree.HasValue && evt.Degree.Value < DegreeOfSuccess.Success)
                    await Delay(PauseDuration);
                break;
            }

            case BattleEventType.DamageDealt:
                if (TryGet(evt.Target, out var hitUnit))
                {
                    bool crit = evt.Degree == DegreeOfSuccess.CriticalSuccess;
                    bool spellEffect = SpawnHitEffect(hitUnit, evt, crit);
                    SoundHit(hitUnit, evt, crit, spellEffect);
                    bool reacted = evt.Damage != null && _spellStruck.Remove(evt.Damage);
                    if (!reacted) hitUnit.FlashHit();
                    // A killing blow skips the flinch: the CreatureDied that follows immediately owns
                    // that beat, and a corpse jittering into its own death fade reads as a glitch.
                    if (!reacted && hitUnit.Character.Health?.IsDead != true) hitUnit.PlayHurt();
                    var popup = DamagePopupFor(evt);
                    float landed = popup.LandSeconds + popup.HitStopSeconds;
                    SpawnPopup(popup, hitUnit, spellEffect);
                    if (crit) Shake?.AddTrauma(ShakePivot.CritTrauma);
                    // The bar drops with the number. A unit at 0 HP falls once the number has landed, so its hurt pose shows.
                    int hpBefore = hitUnit.ShownHp;
                    hitUnit.HoldsStance = true;
                    ShowHp(hitUnit, evt, falls: false);
                    await Delay(landed);
                    if (GodotObject.IsInstanceValid(hitUnit))
                    {
                        hitUnit.HoldsStance = false;
                        HpShown?.Invoke(hitUnit.Character, true);
                        ShowDown(hitUnit, hpBefore);
                    }
                }
                await Delay(PauseDuration);
                break;

            case BattleEventType.Healed:
                if (TryGet(evt.Target, out var healUnit))
                {
                    bool spellEffect = ConsumeSpellHealing(evt) || HealedByShownAbility(evt);
                    if (!spellEffect) SpawnTreatWounds(healUnit, evt.Source);
                    Sound("heal");
                    ShowHp(healUnit, evt);
                    SpawnPopup(DamagePopup3D.CreateHeal(evt.IntValue ?? 0), healUnit, spellEffect);
                }
                await Delay(PauseDuration);
                break;

            // NOTE: nothing emits BattleEventType.ShieldBlocked yet, so a block reads through the Raise
            // Shield flash below plus the reduced damage number.
            case BattleEventType.ShieldRaised:
                if (TryGet(evt.Source, out var shieldUnit))
                {
                    var flash = FxLibrary.ShieldFlashScene.Instantiate<ShieldFlash>();
                    // Under half strength on purpose: raising a shield is a ward going up, not a blow
                    // being turned — the bigger read is reserved for an actual block.
                    flash.BlockStrength = 0.45f;
                    SpawnFx(flash, shieldUnit, shieldUnit.Position);
                    shieldUnit.FlashShield();
                    Sound("shield");
                }
                await Delay(PauseDuration);
                break;

            case BattleEventType.CreatureDied:
                if (TryGet(evt.Source, out var deadUnit))
                {
                    // A death with no damage before it (a disease stage, a failed recovery check)
                    // still empties the bar.
                    deadUnit.UpdateHealthBar();
                    deadUnit.ShowOwnShape();
                    if (!ShowDeath(deadUnit)) SoundDeath(deadUnit);
                    Shake?.AddTrauma(ShakePivot.DeathTrauma);
                    if (deadUnit.Disintegrates)
                    {
                        await Disintegrate(deadUnit);
                    }
                    else
                    {
                        deadUnit.PlayDeath();
                        await Delay(DeathDuration);
                    }
                }
                break;

            case BattleEventType.SpellCast:
                SoundCast(evt);
                if (!await PlayCasting(evt)) await Delay(PauseDuration);
                if (TryGet(evt.Target, out var struckBySpell)) struckBySpell.BlowComes();
                break;

            case BattleEventType.AbilityStarted:
                // An extra of the hit just shown ("plus ghoul paralysis"): no clip and no area of its own.
                if (evt.Get(AbilityEventKeys.OnHit, false))
                {
                    MarkHit(evt);
                    break;
                }
                await PlayAbilityClip(evt);
                await PlayMonsterArea(evt);
                SettlePresence(evt.Source);
                break;

            case BattleEventType.HazardTriggered:
                await ShowHazard(evt);
                break;

            case BattleEventType.ActionUsed:
                if (AbilityOf(evt) == ReloadId && TryGet(evt.Source, out var loader) && loader.PlayAbility(Ungilded.Data.EnemyActionClip.Reload, out float loaded)) await Delay(loaded, paced: false);
                await Delay(PlayAbilityEffect(evt) ? AbilityEffectSeconds : PauseDuration);
                if (TryGet(evt.Source, out var user)) user.GrabResolved();
                break;
        }
    }

    /// <summary>A unit's bar has moved to the HP a hit or a heal left it with. True when what the rules tie to 0 HP shows
    /// too; after a hit that comes a moment later, with the fall.</summary>
    public event System.Action<ICharacter, bool>? HpShown;

    private void ShowHp(UnitVisual3D unit, BattleEvent evt, bool falls = true)
    {
        unit.UpdateHealthBar(hp: HpAfter(evt));
        HpShown?.Invoke(unit.Character, falls);
    }

    /// <summary>The move being shown was already played beside its carrier's step.</summary>
    private bool _broughtAlong;

    private Vector3 BodyPlace(ICharacter unit, PF2eVec tile) => UnitVisual3D.BodyPlace(unit, tile, _height);

    /// <summary>The monster that hides a unit: the one that swallowed it, or the cloaker whose wings are folded round it.</summary>
    public static ICharacter? Around(ICharacter unit) => SwallowRules.SwallowerOf(unit) ?? Folded(unit);

    private static ICharacter? Folded(ICharacter unit) =>
        unit.Conditions?.GetAllConditions().Find(c => c.ConditionSource?.ConditionSourceName == EnvelopSource)?.Source;

    /// <summary>The rules' name for the wings that hold a unit.</summary>
    private const string EnvelopSource = "Envelop";

    /// <summary>Hide who is inside a monster and show who got out. The rules decide it before the move in or the
    /// blow that frees them is on screen, so each waits for the event that shows it.</summary>
    private void PresentSwallowed(BattleEvent evt)
    {
        bool turn = evt.Type is BattleEventType.TurnStarted or BattleEventType.TurnEnded;
        bool frees = turn || evt.Type is BattleEventType.ConditionRemoved or BattleEventType.CreatureDied;
        var taken = evt.Type switch
        {
            BattleEventType.MovementCompleted => evt.Source,
            BattleEventType.DamageDealt => evt.Target,
            _ => null,
        };
        foreach (var visual in _units.Values)
        {
            if (!GodotObject.IsInstanceValid(visual)) continue;
            bool inside = TryGet(Around(visual.Character), out var monster);
            bool folded = evt.Type == BattleEventType.ConditionApplied && visual.Character == evt.Target && Folded(visual.Character) != null;
            if (inside ? turn || folded || visual.Character == taken : frees) visual.SetSwallowedBy(inside ? monster : null);
        }
    }

    // A multi-tile slide (Step / forced-move / charge re-sync): brackets the walk state and animates
    // every segment back-to-back. Strides do NOT use this — they walk one AnimateSegment per
    // MovementStep so reactions resolve between tiles (walk state bracketed by Started/Completed).
    private async Task AnimateMovement(UnitVisual3D unit, List<PF2eVec> path, bool pushed)
    {
        CancellationToken.ThrowIfCancellationRequested();
        if (!GodotObject.IsInstanceValid(unit) || !unit.IsInsideTree()) return;
        if (pushed) unit.SetPushed();
        else
        {
            unit.SetMoving(true);
            PlanWalk(unit, path);
        }
        try
        {
            for (int i = 1; i < path.Count; i++)
                await AnimateSegment(unit, path[i - 1], path[i], turns: !pushed);
        }
        finally
        {
            if (GodotObject.IsInstanceValid(unit))
                unit.SetMoving(false);
        }
    }

    // Tween the unit across a single tile (from -> to), facing the direction of travel. Does NOT touch
    // the walk-animation state — callers bracket that (AnimateMovement for a slide; the presenter's
    // MovementStarted/MovementCompleted for a segment-by-segment stride).
    private async Task AnimateSegment(UnitVisual3D unit, PF2eVec from, PF2eVec to, bool turns = true, bool follow = true)
    {
        // The unit (or the whole scene) can be freed mid-walk on scene exit; creating a tween on — or
        // setting a property of — a disposed node throws. Bail the instant it's gone.
        CancellationToken.ThrowIfCancellationRequested();
        if (!GodotObject.IsInstanceValid(unit) || !unit.IsInsideTree()) return;

        // A straight climb or dive stays on its tile and keeps its facing.
        if (turns && from != to) unit.Facing = new Vector2(to.x - from.x, to.y - from.y);

        // Y is interpolated linearly with X/Z across the segment, so a step onto a ramp walks up it and
        // a hop off a ledge cuts the corner diagonally. Accepted for v1 — a two-stage tween (out, then
        // down) is the polish pass if cliff hops read badly in play.
        var target = BodyPlace(unit.Character, to);
        unit.BeginStep(Ground(from, to));
        unit.ReadyFor(to);
        float seconds = StepSeconds(unit, from, to);
        // The camera tracks the walker tile for tile at the same pace (strides, steps and slides all
        // pass through here), unless the player has taken the framing over this turn.
        if (follow) Focus?.FocusOn(unit.GlobalPosition - unit.Position + target, seconds, turnStart: false);
        var tween = unit.CreateTween();
        tween.TweenProperty(unit, "position", target, seconds);

        var tcs = new TaskCompletionSource<bool>();
        tween.Finished += () => tcs.TrySetResult(true);
        // On scene exit the tween is freed and its Finished never fires — this await would hang forever,
        // parking the whole combat pipeline. Cancellation completes the wait so the loop unwinds; the
        // IsInstanceValid check at the top of the next segment stops the walk.
        using (CancellationToken.Register(
            static t => ((TaskCompletionSource<bool>)t!).TrySetResult(false), tcs))
            await tcs.Task;
        CancellationToken.ThrowIfCancellationRequested();
        if (!CancellationToken.IsCancellationRequested && GodotObject.IsInstanceValid(unit))
        {
            unit.EndStep();
            unit.PlaceOnGround(to, _height);
        }
    }

    /// <summary>The squares a Stride means to cross, on its MovementStarted event. A reaction can still end it early.</summary>
    private const string PlannedPathKey = "Movement.PlannedPath";

    private static void PlanWalk(UnitVisual3D unit, List<PF2eVec>? path)
    {
        if (path is not { Count: >= 2 }) return;
        unit.PlanWalk(Enumerable.Range(1, path.Count - 1).Select(i => Ground(path[i - 1], path[i])));
    }

    private static Vector2 Ground(PF2eVec from, PF2eVec to) => new(to.x - from.x, to.y - from.y);

    /// <summary>The time one step takes. A walk with its own pace takes longer over a diagonal, so its feet stay in place.</summary>
    private static float StepSeconds(UnitVisual3D unit, PF2eVec from, PF2eVec to) =>
        from != to && unit.StepSeconds is > 0f and var pace ? pace * Ground(from, to).Length() : MoveDuration;

    private static void FaceToward(UnitVisual3D unit, ICharacter? from, ICharacter? target)
    {
        if (from == null || target == null) return;
        var direction = HorizontalDirection(from, target);
        var d = new Vector2(direction.X, direction.Z);
        if (d.LengthSquared() > 0.0001f) unit.Facing = d;
    }

    /// <summary>Normalized horizontal direction FROM one combatant TOWARD another (grid space is world
    /// XZ), or zero when either side is missing. Drives the spark's outward bias and the defender's
    /// duck, both of which have to know which way the blow came from.</summary>
    private static Vector3 HorizontalDirection(ICharacter? from, ICharacter? to)
    {
        if (from == null || to == null) return Vector3.Zero;
        var d = GridSpace.CreatureToWorld(to.GridPosition, to.TileWidth, TerrainHeightMap.Flat)
            - GridSpace.CreatureToWorld(from.GridPosition, from.TileWidth, TerrainHeightMap.Flat);
        return d.LengthSquared() > 0.0001f ? d.Normalized() : Vector3.Zero;
    }

    /// <summary>
    /// How big an effect authored for a hero should be on THIS unit, taken from its HP-bar height
    /// (1.0 for a hero, ~0.51 for a rat). Floored so a small unit still gets an effect that reads:
    /// scaling a burst all the way down with the creature makes a rat's death a puff of nothing.
    /// </summary>
    private static float UnitSizeFactor(UnitVisual3D unit) =>
        Mathf.Max(0.66f, unit.HpBarHeight / UnitVisual3D.HeroHpBarY);

    /// <summary>The impact effect of one damage event. Acid gets an <see cref="AcidSplash"/>: the full
    /// shatter where a flask struck the creature, the <see cref="AcidSplash.Minor"/> one for the splash
    /// alone and any other acid. Every other type gets the ordinary look of its kind, or a <see cref="HitSpark"/> without one.</summary>
    private bool SpawnHitEffect(UnitVisual3D on, BattleEvent evt, bool crit)
    {
        if (ConsumeSpellDamage(evt) || PlayBlow(on, evt, crit)) return true;
        if (evt.DamageType == DamageType.Acid) SpawnAcidSplash(on, minor: !IsDirectBombHit(evt));
        else if (!ShowHit(on, evt, crit)) SpawnHitSpark(on, HorizontalDirection(evt.Source, evt.Target), evt.DamageType, crit);
        return false;
    }

    /// <summary>True when a thrown bomb struck this creature: the event carries the bomb extras and
    /// the creature took more than the splash.</summary>
    private static bool IsDirectBombHit(BattleEvent evt)
        => evt.Extra?.ContainsKey(BombEventKeys.Splash) == true && !evt.Get(BombEventKeys.SplashOnly, false);

    /// <summary>Spawn an <see cref="AcidSplash"/> at the unit's feet, its body at the impact point.</summary>
    private void SpawnAcidSplash(UnitVisual3D on, bool minor)
    {
        if (!GodotObject.IsInstanceValid(on)) return;
        var splash = FxLibrary.AcidSplashScene.Instantiate<AcidSplash>();
        splash.ImpactHeight = on.HpBarHeight * ImpactHeightFraction;
        splash.Minor = minor;
        SpawnFx(splash, on, on.Position);
    }

    /// <summary>Spawn a <see cref="TreatWounds"/> at the healed unit's feet: the wrap on the sprite's own
    /// pixel grid, the low set for a rat-sized unit, the light moved toward the healer.</summary>
    private void SpawnTreatWounds(UnitVisual3D on, ICharacter? healer)
    {
        if (!GodotObject.IsInstanceValid(on)) return;
        var wrap = FxLibrary.TreatWoundsScene.Instantiate<TreatWounds>();
        wrap.BodyPixelSize = on.SpritePixelSize;
        wrap.UseLowSet = on.HpBarHeight < LowHealBarHeight;
        wrap.HealerDirection = ReferenceEquals(healer, on.Character)
            ? Vector3.Zero
            : HorizontalDirection(on.Character, healer);
        SpawnFx(wrap, on, on.Position);
    }

    /// <summary>A slain creature breaks into its own pixels: the token erodes its sprite over the dust's
    /// sweep, and a <see cref="DeathDust"/> at its feet lets each texel go as the shader discards it.
    /// The beat holds for the sweep at the effect's own speed, so the next unit acts once the body is
    /// gone; the dust's drift outlives the beat.</summary>
    private async Task Disintegrate(UnitVisual3D unit)
    {
        var dust = FxLibrary.DeathDustScene.Instantiate<DeathDust>();
        float sweep = dust.SweepSeconds;
        dust.Erosion = unit.Disintegrate(sweep);
        if (dust.Erosion == null)
        {
            dust.QueueFree();
            await Delay(DeathDuration);
            return;
        }
        SpawnFx(dust, unit, unit.Position);
        await Delay(sweep, paced: false);
    }

    /// <summary>Burst a <see cref="HitSpark"/> at the struck unit's impact point — up its own
    /// silhouette, tinted for the damage type, thrown away from the attacker, doubled on a crit.</summary>
    private void SpawnHitSpark(UnitVisual3D on, Vector3 impactDirection, DamageType? damageType, bool crit)
    {
        if (!GodotObject.IsInstanceValid(on)) return;
        var spark = FxLibrary.HitSparkScene.Instantiate<HitSpark>();
        // An untyped or physical hit keeps HitSpark's own red default.
        if (DamageColors.For(damageType) is { } tint) spark.Tint = tint;
        spark.ImpactDirection = impactDirection;
        spark.Crit = crit;
        SpawnFx(spark, on, on.Position + new Vector3(0f, on.HpBarHeight * ImpactHeightFraction, 0f));
    }

    /// <summary>Place a configured one-shot effect and let it run. Scale and position are set BEFORE
    /// AddChild, because every effect in scripts/fx builds its geometry off its own transform in
    /// _Ready. A node added at the origin and moved after would burst in the wrong place for one frame.
    /// Every effect table is authored against a hero silhouette, so <paramref name="on"/> sizes it: a
    /// hero-sized burst on a 0.7 m rat is wider than the rat and swallows it whole.</summary>
    private void SpawnFx(OneShotFx fx, UnitVisual3D on, Vector3 position)
    {
        // A continuation can reach here just as the scene tears down; adding a child to a freed popup
        // layer, or reading a freed unit, throws. Drop the orphan effect.
        if (!GodotObject.IsInstanceValid(_popupLayer) || !GodotObject.IsInstanceValid(on))
        {
            fx.QueueFree();
            return;
        }
        fx.FxScale = UnitSizeFactor(on);
        fx.Position = position;
        _popupLayer.AddChild(fx);
    }

    private void SpawnPopup(DamagePopup3D popup, UnitVisual3D on, bool spellEffect = false)
    {
        // A continuation can reach here just as the scene tears down; reading a freed unit's position
        // or adding a child to a freed popup layer throws. Drop the orphan popup if either side is gone.
        if (!GodotObject.IsInstanceValid(_popupLayer) || !GodotObject.IsInstanceValid(on))
        {
            popup.QueueFree();
            return;
        }
        // Just above THIS unit's own HP bar rather than a fixed height: a rat's bar sits at 0.9 m, so
        // the old constant 1.9 left its numbers floating a metre over its head.
        popup.Position = on.Position + new Vector3(0f, on.LiftMetres + on.HpBarHeight + PopupClearance, 0f);
        if (spellEffect) popup.Position += Vector3.Up * SpellPopupClearance;
        if (on.GetViewport()?.GetCamera3D() is { } camera)
            PopupPlacement.LiftClear(popup, _popupLayer, PopupPlacement.OtherPlates(_units.Values, on, camera), camera);
        popup.Pace = Pace;
        _popupLayer.AddChild(popup);
    }

    private bool TryGet(ICharacter? character, out UnitVisual3D visual)
    {
        visual = null!;
        return character != null && _units.TryGetValue(character.UniqueId, out visual!);
    }

    private async Task Delay(float seconds, bool paced = true)
    {
        if (paced) seconds *= Pace;
        if (seconds <= 0) return;
        // A scene exit cancels the token: the delay throws OperationCanceled, which propagates up
        // through the AI plan / Emit chain to the turn loop's cancellation handler.
        bool inTree = GodotObject.IsInstanceValid(_popupLayer) && _popupLayer.IsInsideTree();
        await PausableDelay.Wait(inTree ? _popupLayer.GetTree() : null, seconds, CancellationToken);
    }
}
