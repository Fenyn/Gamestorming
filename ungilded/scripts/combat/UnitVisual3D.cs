using Ungilded.Data;
using Ungilded.UI;
using Godot;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>
/// 2.5D combat token: the assembly that turns an <see cref="ICharacter"/> into a thing on the board.
/// It draws nothing itself. A <see cref="BillboardSpriteAnimator"/> child is the body, a
/// <see cref="TeamRing"/> child is the ground ring and turn indicator, and a <see cref="WorldHpBar"/>
/// child is the health bar, and a <see cref="UnitPickArea"/> child is the click column a picking ray
/// resolves to this unit's tile. This script adds the name label, maps the character onto those
/// children, and owns the hit, dodge, lunge and death juice. Thin presentation adapter — no rules.
///
/// The node subtree is authored in scenes/combat/unit_token.tscn. Use <see cref="Spawn"/>, which
/// configures the token before it enters the tree, as <see cref="_Ready"/> requires.
///
/// TWEEN OWNERSHIP. Several bits of juice animate the same property, so each property has exactly ONE
/// stored tween handle. Every effect that writes a property kills that handle, and snaps the property
/// back to rest, before it starts. ROOT position is <see cref="_lungeTween"/>, which GodotPresenter3D
/// also writes, so the lunge restores <see cref="_lungeRest"/> rather than the current position.
/// %Sprite local position is <see cref="_spriteMoveTween"/>, around the rest offset captured in
/// <see cref="ConfigureSprite"/>. %Sprite modulate is <see cref="_modulateTween"/>: a newcomer resets
/// to white first, so overlapping flashes cannot strand a tint, and <see cref="PlayDeath"/> and
/// <see cref="Disintegrate"/> latch <see cref="_dead"/> so nothing overwrites the death. The body's
/// erosion and its frame nudges are <c>_erosionTween</c>, the one writer of %Sprite's position after a
/// creature's death. The children own the rest.
/// </summary>
public partial class UnitVisual3D : Node3D
{
    /// <summary>A Mana Seed hero's <see cref="HpBarHeight"/> — also the reference silhouette every
    /// unit-sized effect is scaled against (see the presenter's UnitSizeFactor).</summary>
    public const float HeroHpBarY = 1.75f;

    /// <summary>Clearance (m) between an authored sprite's body top and its HP bar. With the 0.9 m
    /// rat this lands the bar where the old fixed constant put it.</summary>
    private const float BodyHpBarLift = 0.05f;

    /// <summary>Enemy <see cref="HpBarHeight"/> when the sprite reports no body height.</summary>
    private const float EnemyHpBarFallbackY = 0.9f;

    /// <summary>How long a hero's corpse tint takes.</summary>
    [Export] public float DeathFadeDuration { get; set; } = 0.5f;

    /// <summary>How long the ring takes to fade away on death.</summary>
    [Export] public float DeathRingFadeDuration { get; set; } = 0.4f;

    private ICharacter _character = null!;
    private string? _enemyFolder;

    /// <summary>The art folder a creature's voice goes by, or null for a hero.</summary>
    public string? VoiceFolder => _isHero ? null : _enemyFolder;
    private bool _isHero;

    private BillboardSpriteAnimator _sprite = null!;
    private TeamRing _ring = null!;
    private WorldHpBar _hpBar = null!;
    private UnitPickArea _pick = null!;
    private NamePlate3D _plate = null!;
    private string _letter = "";

    public NamePlate3D Plate => _plate;
    public DyingBadge Dying => _dying;
    private DyingBadge _dying = null!;

    private bool _dead;
    private float _hpBarY;
    private Vector2 _facing = Vector2.Right;

    // --- Single-writer tween handles (see the class doc TWEEN OWNERSHIP note). ---
    private Tween? _lungeTween;
    private Vector3 _lungeRest;
    private Tween? _spriteMoveTween;
    private Vector3 _spriteRest;
    private Tween? _modulateTween;

    /// <summary>The sprite's resting modulate: the active look's sprite tint.</summary>
    private Color _restTint = Colors.White;

    /// <summary>See <see cref="BillboardSpriteAnimator.SwingImpactDelay"/>.</summary>
    public static float SwingImpactDelay => BillboardSpriteAnimator.SwingImpactDelay;

    /// <summary>Height (m) above this unit feet at which its HP bar floats — the one size cue that
    /// separates a ~1.6 m hero from a ~0.7 m rat, so effects placed against the unit silhouette
    /// (impact sparks, damage popups) scale off it.</summary>
    public float HpBarHeight => _hpBarY;

    /// <summary>Metres per pixel of this unit's sprite, for effects drawn on the sprite's own grid.</summary>
    public float SpritePixelSize => _sprite.PixelSize;

    /// <summary>Whether the art, drawn looking right, shows turned round.</summary>
    public bool LooksLeft => _sprite.FlipH;

    public ICharacter Character => _character;

    /// <summary>Logical facing in grid space (x along world X, y along world Z). Set by the presenter.</summary>
    public Vector2 Facing
    {
        get => _facing;
        set
        {
            _facing = value;
            if (_sprite != null) _sprite.Facing = value;
        }
    }

    /// <summary>Heroes play their walk cycle while true, else the static stand frame.</summary>
    /// <param name="ability">The ability the move belongs to, or empty for a Stride of its own.</param>
    public void SetMoving(bool moving, string ability = "")
    {
        if (_sprite == null) return;
        _walking = moving;
        _sprite.StepByStep = moving;
        if (moving && ability != "") _sprite.SetAbilityMoving(ability);
        else _sprite.SetMoving(moving);
        // A tile-conforming footprint belongs to discrete occupied squares, not the sliding pose.
        _ring.Visible = !moving && !_ringHidden && Presence is TokenPresence.Shown or TokenPresence.Translucent;
    }

    /// <summary>Seconds to cross one square in the walk it plays now, or 0 for the usual pace.</summary>
    public float StepSeconds => _sprite?.StepSeconds ?? 0f;

    /// <summary>See <see cref="BillboardSpriteAnimator.BeginStep"/>.</summary>
    public void BeginStep(Vector2 ground) => _sprite?.BeginStep(ground);
    public void EndStep() => _sprite?.EndStep();
    /// <summary>See <see cref="BillboardSpriteAnimator.PlanWalk"/>.</summary>
    public void PlanWalk(System.Collections.Generic.IEnumerable<Vector2> steps) => _sprite?.PlanWalk(steps);

    /// <summary>True while the unit walks, or moves in an ability.</summary>
    public bool Walking => _walking;

    /// <summary>Slide without a walk: the sprite keeps its pose and its facing. SetMoving(false) ends it.</summary>
    public void SetPushed() => _ring.Visible = false;

    /// <summary>Pop the ring and start its breath while this unit has the turn.</summary>
    private bool _active, _focused;
    public void SetActive(bool active)
    {
        _active = active;
        _ring.SetActive(ShownActive);
        ShowCrystal(active);
        RefreshSelection();
    }
    public void SetFocused(bool focused) { _focused = focused; RefreshSelection(); }
    private Color? _aimed;

    /// <summary>Outline the body in <paramref name="color"/>, also through what stands in front, or null for none.</summary>
    public void SetAimed(Color? color) { _aimed = color; RefreshSelection(); }

    /// <summary>See <see cref="BillboardSpriteAnimator.PlaySwing"/>.</summary>
    public bool PlaySwing() => _sprite.PlaySwing();
    public bool PlayAttack(out float impactDelay) => _sprite.PlayAttack(out impactDelay);

    /// <summary>The art's own clip for the named Strike, or the attack for art without one.</summary>
    public bool PlayStrike(string strike, bool ranged, out float impactDelay, string ability = "")
    {
        bool played = _sprite.PlayStrikeClip(strike, ranged, out impactDelay, ability)
            || !_sprite.PlaysPlain(strike) && _sprite.PlayAttack(out impactDelay);
        if (!played) _sprite.DrawAtOnce();
        if (_sprite.ComingIntoView) ComeIntoView();
        return played;
    }

    private bool _holdPresented;
    private bool Holds => _character.Health?.IsAlive == true && (_shownInside > 0 || PF2e.Utilities.MonsterGrabRules.Held(_character).Count > 0);

    /// <summary>Show the hold from now on. The rules decide it before the Strike that starts it is on screen.</summary>
    public void PresentHold()
    {
        if (_sprite.HoldsArt) _holdPresented = Holds;
    }

    /// <summary>A coiled snake is a state of its own in the rules, not a spell effect.</summary>
    private const string CoilEffect = "coil";

    /// <summary>See <see cref="BillboardSpriteAnimator.SetHolding"/>.</summary>
    public void RefreshHold()
    {
        RefreshArms();
        if (_sprite.CoatEffect != "") _sprite.SetCoat(PF2e.Spellcasting.Effects.SpellEffects.Has(_character, _sprite.CoatEffect)
            || _sprite.CoatEffect == CoilEffect && PF2e.Utilities.CoilRules.IsCoiled(_character));
        if (!_sprite.HoldsArt) return;
        _holdPresented &= Holds;
        _sprite.SetHolding(_holdPresented);
    }

    /// <summary>See <see cref="BillboardSpriteAnimator.GrabResolved"/>.</summary>
    public void GrabResolved() => _sprite.GrabResolved();

    /// <summary>See <see cref="BillboardSpriteAnimator.BlowComes"/>.</summary>
    public void BlowComes() => _sprite.BlowComes();

    /// <summary>See <see cref="BillboardSpriteAnimator.PlayAbilityClip"/>.</summary>
    public bool PlayAbility(string abilityId, out float impactDelay)
    {
        bool played = _sprite.PlayAbilityClip(abilityId, out impactDelay);
        if (played) RevealNow();
        return played;
    }

    /// <summary>The authored throw, or the attack for art without one.</summary>
    public bool PlayThrow(out float releaseDelay) => _sprite.PlayThrow(out releaseDelay) || _sprite.PlayAttack(out releaseDelay);

    /// <summary>See <see cref="BillboardSpriteAnimator.ThrowReleasePoint"/>.</summary>
    public Vector3? ThrowReleasePoint => _sprite.ThrowReleasePoint;
    /// <summary>See <see cref="BillboardSpriteAnimator.SourcePoint"/>.</summary>
    public Vector3? SourcePoint(bool mouth) => _sprite.SourcePoint(mouth);
    /// <summary>See <see cref="BillboardSpriteAnimator.Projectile"/>.</summary>
    public (PackedScene Scene, Vector3 From)? Projectile => _sprite.Projectile;
    public PackedScene? AttackEffect => _sprite.AttackEffect;

    // ------------------------------------------------------------------ Spawn and configure

    /// <summary>
    /// Instance one token from unit_token.tscn and configure it for a character. The caller then sets
    /// the position and adds the token to the tree. Heroes pass a null <paramref name="enemyFolder"/>
    /// and resolve their sheet through <see cref="HeroSpriteMap"/>; enemies pass the folder resolved
    /// by <see cref="EnemySpriteMap"/>.
    /// </summary>
    public static UnitVisual3D Spawn(PackedScene scene, ICharacter character, string? enemyFolder = null, string letter = "")
    {
        var visual = scene.Instantiate<UnitVisual3D>();
        visual.Configure(character, enemyFolder, letter);
        return visual;
    }

    /// <summary>Per-unit setup. Call it before the node enters the tree, so <see cref="_Ready"/> has
    /// its data. Prefer <see cref="Spawn"/>, which does both.</summary>
    public void Configure(ICharacter character, string? enemyFolder = null, string letter = "")
    {
        _character = character;
        _letter = letter;
        _isHero = character.CreatureStats == null;
        // Heroes start facing the enemy side; team 1 (left) looks +X, team 2 (right) looks -X.
        Facing = character.TeamId == 1 ? Vector2.Right : Vector2.Left;
        _enemyFolder = enemyFolder;
    }

    public override void _Ready()
    {
        _sprite = GetNode<BillboardSpriteAnimator>("%Sprite");
        _ring = GetNode<TeamRing>("%Ring");
        _hpBar = GetNode<WorldHpBar>("%HpBar");
        _pick = GetNode<UnitPickArea>("%PickArea");
        _plate = GetNode<NamePlate3D>("%Plate");
        _dying = GetNode<DyingBadge>("%Dying");

        // Standalone (F6) with no Configure() call: leave the raw blockout token visible, do not crash.
        if (_character == null) return;

        // Team identity comes from the palette, so the board ring and the HUD's ally/enemy chips agree.
        _ring.SetTeamColor(_character.TeamId == 1 ? UiColors.Ally : UiColors.Enemy);
        _ring.SetFootprint(_character.TileWidth);
        ConfigureSprite();
        _renderedWidth = _character.TileWidth;
        _renderedSize = _pictureSize = CurrentSize;
        ConfigureCreatureGlow();
        ConfigureLantern();
        _restTint = _lookTint = Ungilded.Look.LookScene.ActiveSpriteTint;
        _sprite.Modulate = _restTint;
        _shownTeam = _character.TeamId;
        ConfigureMarkers();
        ConfigureAltitude();
        // The column reaches the HP bar: the one size cue that already separates a hero from a rat.
        _pick.Configure(_character.TileWidth, _hpBarY);
        _pick.Sprite = _sprite;
        _pick.GridTile = () => _character.GridPosition;
        _pick.Creature = _character;
        _hpBar.RestPosition = new Vector3(0f, _hpBarY + BoardPlateLift, 0f);
        _plate.Configure(_character.Name, _letter, UiColors.Enemy, TeamRing.RadiusPerTile * _character.TileWidth);
        _plate.Position = new Vector3(0f, _hpBarY, 0f);
        // Snap at spawn: the bar has no previous value to travel from, and a fight that opens with
        // every bar sliding in from empty reads as damage nobody dealt.
        UpdateHealthBar(instant: true);
        _character.Health.OnHealthChanged += OnLiveHealthChanged;
        _dying.Configure(_character, _hpBar.ScreenWidth, () => _hpBar.Zoom, () => _hpBar.GlobalPosition, () => ShownHp);
        _dying.Position = new Vector3(0, _hpBarY + BoardPlateLift, 0);
        _sprite.ApplyFacing();
    }

    public override void _ExitTree()
    {
        if (_character?.Health != null) _character.Health.OnHealthChanged -= OnLiveHealthChanged;
    }

    private void OnLiveHealthChanged(int current, int maximum)
    {
        if (FollowLiveHealth) UpdateHealthBar();
    }

    /// <summary>Off in combat: the engine applies damage before its roll and hit are presented, so
    /// the presenter moves the bar when it reaches the hit instead.</summary>
    public bool FollowLiveHealth { get; set; } = true;

    /// <summary>The HP the bar last showed, for every other HP readout that must keep pace with it.</summary>
    public int ShownHp { get; private set; }

    private void ConfigureSprite()
    {
        PushShadow();
        _sprite.Facing = _facing;
        string? heroFolder = _isHero ? HeroSpriteMap.FolderFor(_character.Id) : null;
        if (heroFolder != null && !HeroSpriteMap.IsAuthored(heroFolder))
        {
            _sprite.ConfigureHero(heroFolder);
            _hpBarY = HeroHpBarY;
        }
        else
        {
            _sprite.ConfigureEnemy(heroFolder ?? FamiliarFolder ?? ShapeFolder ?? _enemyFolder ?? EnemySpriteMap.DefaultFolder);
            // Bar height follows the body, so a Large placeholder's bar sits above its head.
            _hpBarY = _sprite.BodyHeight > 0f
                ? _sprite.BodyHeight + BodyHpBarLift
                : EnemyHpBarFallbackY;
        }

        ApplyFamiliarScale();

        // Rest pose for every %Sprite-position effect (hurt shake, dodge lean) to snap back to.
        _spriteRest = _sprite.Position;
    }

    // ------------------------------------------------------------------ Presenter API

    /// <param name="instant">Snap instead of travelling — used at spawn, where there is no previous
    /// value to animate from.</param>
    /// <param name="hp">The HP to show, when the presenter knows the HP right after one hit; null
    /// shows the live HP.</param>
    public void UpdateHealthBar(bool instant = false, int? hp = null)
    {
        if (_character.Health == null) return;
        int max = _character.Health.MaxHP;
        ShownHp = System.Math.Clamp(hp ?? _character.Health.CurrentHP, 0, System.Math.Max(0, max));
        _hpBar.SetRatio(max > 0 ? (float)ShownHp / max : 0f, instant);
        ShownTempHp = _character.Health.TempHP;
        _hpBar.SetTempRatio(max > 0 ? (float)ShownTempHp / max : 0f);
    }

    /// <summary>The temporary HP the bar last showed.</summary>
    public int ShownTempHp { get; private set; }

    public void DisablePicking() => _pick.SetPickable(false);
}
