using Ungilded.Data;
using Ungilded.Terrain;
using Godot;

namespace Ungilded.Combat;

/// <summary>
/// A billboarded pixel-art sprite that animates itself and points itself at a logical facing. It is
/// the drawn body of any 2.5D entity: it knows sheets, frames and directions, and nothing about
/// characters, teams, health or rules.
///
/// Two sheet layouts are supported. A HERO uses a baked Mana Seed page (see <see cref="ManaSeedSheet"/>)
/// with 4 facing rows (S/N/E/W), one static stand frame while idle and a 6-frame walk cycle while
/// moving. An ENEMY uses its authored SpriteFrames animation library and flips
/// horizontally to match the facing as the camera sees it.
///
/// The owner sets <see cref="Facing"/> in grid space; this node projects it onto the camera ground
/// axes, so the correct row (hero) or flip (enemy) is drawn from any camera yaw. The camera is
/// resolved from the viewport on demand, so no caller has to hand one over.
///
/// FRAME OWNERSHIP. <see cref="Sprite3D.Texture"/> and <see cref="Sprite3D.Frame"/> belong to the
/// per-frame loop in <see cref="_Process"/>, which a running swing clip outranks until it finishes.
/// <see cref="Frozen"/> stops both, which is how an owner holds a final pose.
/// </summary>
public partial class BillboardSpriteAnimator : Sprite3D
{
    /// <summary>Pixels between the cell bottom edge and the character feet. Measured on the baked
    /// sheets: the 32px body occupies cell rows 12-43, so the feet sit 20px above the bottom.</summary>
    private const int HeroFootMarginPx = 20;

    // --- Sizing (1 tile = 1 m). ---
    private const float HeroPixelSize = 0.05f;     // ~30 px chibi body -> ~1.5 m
    private bool _isHero;
    private EnemySpriteDefinition? _enemyDefinition;
    private readonly EnemyAnimationPlayer _enemyAnimation = new();

    /// <summary>Hero movement page, restored when a swing clip ends. Null for enemies.</summary>
    private Texture2D? _walkSheet;

    /// <summary>Hero axe-swing page (<see cref="ManaSeedSheet.AxePage"/>), preloaded at configure time
    /// so the first strike of a fight does not hitch on a disk read. Null for enemies.</summary>
    private Texture2D? _swingSheet;

    /// <summary>The hero swing clip in flight (<see cref="PlaySwing"/>), or idle. While it plays it
    /// OUTRANKS the walk and stand frame selection in <see cref="_Process"/>.</summary>
    private readonly SpriteActionPlayer _swing = new();

    private float _animTimer;
    private int _animFrame;
    private bool _moving;
    private bool _glowEnabled = true;
    private Camera3D? _camera;

    /// <summary>
    /// Seconds a caller must wait after <see cref="PlaySwing"/> for the swing STRIKE frame to be on
    /// screen. The presenter holds its AttackRolled gate this long, so the damage spark and number
    /// land on the frame the axe bites rather than before it.
    /// </summary>
    public static float SwingImpactDelay => ManaSeedSheet.Chop.TimeToImpact;

    /// <summary>Read-only handle on the drawn sprite, for callers that must examine it.</summary>
    public Sprite3D Sprite => this;

    /// <summary>Logical facing in grid space (x along world X, y along world Z).</summary>
    public Vector2 Facing { get; set; } = Vector2.Right;

    /// <summary>While true, the frame loop and the swing clip do not write the sprite, so the pose on
    /// screen stays. An owner sets it to hold a final pose, for example a corpse.</summary>
    public bool Frozen { get; set; }

    /// <summary>Rate of the walk and idle clips: 1 plays them as authored. A walker sets it from its
    /// speed so the feet keep pace with the ground.</summary>
    public float AnimationSpeed { get; set; } = 1f;

    /// <summary>Stand and walk with the weapons put away, for art that has those clips. A strike, throw or
    /// hurt clip in flight finishes first.</summary>
    public bool AtEase
    {
        get => _atEase;
        set
        {
            if (_atEase == value) return;
            _atEase = value;
            if (!_isHero && _enemyDefinition != null && !Frozen && !_enemyActing)
                PlayEnemyAnimation(StanceClip(_enemyDefinition));
        }
    }
    private bool _atEase;

    /// <summary>The clip the body stands or walks with right now.</summary>
    private StringName StanceClip(EnemySpriteDefinition definition)
    {
        if (Lying != LyingPose.None) return LyingClip(definition);
        if (ViewsActive) return ViewClip(definition);
        if (_atEase && !_moving && !_heldPose.IsEmpty && definition.Frames?.HasAnimation(_heldPose) == true) return _heldPose;
        if (WalksByName) return WalkClip;
        var ease = _moving ? definition.EaseMoveAnimation : definition.EaseIdleAnimation;
        if (_atEase && definition.Frames?.HasAnimation(ease) == true) return ease;
        if (_moving && _moveClip != "") return _moveClip;
        if (_gripShown) return definition.HeldAnimation;
        if (StandsAway) return AwayStandOf(definition);
        return _moving && !_waiting ? WalkOf(definition) : IdleOf(definition);
    }

    /// <summary>World height (m) of a configured ENEMY body, from its texture. 0 until
    /// <see cref="ConfigureEnemy"/> runs; heroes size against their own constant instead.
    /// UnitVisual3D floats the HP bar and name off this, so a tall placeholder reads tall.</summary>
    public float BodyHeight { get; private set; }

    /// <summary>The clip and frame a creature or townsperson shows now.</summary>
    public (string Clip, int Frame) Showing => (_enemyAnimation.Animation, _enemyAnimation.FrameIndex);

    /// <summary>The free hand's pixel in the drawn frame, or null when the art does not place it.</summary>
    public Vector2I? HandPixel => _enemyDefinition?.HandPixel(_enemyAnimation.Animation, _enemyAnimation.FrameIndex);

    /// <summary>True while the drawn clip holds the free hand on the far side of the body.</summary>
    public bool HandBehind => _enemyDefinition?.HandBehindAnimations.Contains(_enemyAnimation.Animation) == true
        || _enemyDefinition?.HandBehindPictures.TryGetValue(_enemyAnimation.Animation, out var pictures) == true && System.Array.IndexOf(pictures, _enemyAnimation.FrameIndex) >= 0;

    /// <summary>Heroes play their walk cycle while true, else the static stand frame.</summary>
    public void SetMoving(bool moving) => SetMoving(moving, carries: false);

    /// <param name="carries">The creature drags who it holds, so the grip stays closed on the way.</param>
    private void SetMoving(bool moving, bool carries)
    {
        if (_moving == moving) return;
        _moving = moving;
        if (moving && !Stowing) { _torchWalk = HoldsLitTorch; _sheathed = _away; }
        ClearSteps();
        if (moving) { EndRise(); EndStop(); EndPlan(); }
        _landedFor = 0;
        if (moving) { _gripShown = carries; _moveClip = ""; }
        else
        {
            // Someone still held after the move is still in the grip.
            _gripShown |= _holding;
            if (_moveClip != "") return;
        }
        _animFrame = 0;
        _animTimer = 0f;
        if (moving ? PutAway() : !_gripShown && PlayStop()) return;
        if (!_isHero && _enemyDefinition != null && !Frozen && !_enemyActing)
            PlayEnemyAnimation(StanceClip(_enemyDefinition));
    }

    public override void _Ready()
    {
        PixelSprite.Configure(this);
        ConfigureLighting();
        ConfigureSilhouette();
    }

    private const string SpriteTextureParameter = "sprite_tex";
    private const string FeetParameter = "feet_y";
    private const string KeyRimParameter = "rim_key";
    private const string AmbientParameter = "ambient_share";
    private const string LampParameter = "lamp_share";
    private const string NormalTextureParameter = "normal_tex";
    private const string HasNormalParameter = "has_normal_tex";
    private ShaderMaterial? _lit;
    private Texture2D? _litTexture;
    private float _litFeet = float.NaN;
    private float _litRim;
    private float _litAmbient = 1f;
    private float _litLamps = 1f;

    /// <summary>The authored material override draws the sprite lit (lit_sprite.gdshader). A
    /// material override gets no texture from Sprite3D, so each sprite owns a copy and binds the
    /// page it draws before every frame, with that page's normal page if it has one and the height
    /// of the feet: the configure methods lift the sprite so the feet stand at the parent's
    /// origin.</summary>
    private void ConfigureLighting()
    {
        if (MaterialOverride is not ShaderMaterial authored) return;
        _lit = (ShaderMaterial)authored.Duplicate();
        MaterialOverride = _lit;
        _seeThrough = new SeeThroughSprite(this);
        RenderingServer.FramePreDraw += RefreshLighting;
        TreeExiting += () => RenderingServer.FramePreDraw -= RefreshLighting;
        RefreshLighting();
    }

    private SeeThroughSprite? _seeThrough;

    /// <summary>Draw the body see-through; 0 draws it whole.</summary>
    public void SetSeeThrough(float transparency)
    {
        if (_seeThrough != null) _seeThrough.Set(transparency);
        else Transparency = transparency;
    }

    /// <summary>Fill the drawing with a colour for a spell's contact; alpha is the share, 0 for none.</summary>
    public void SetStruck(Color colour) => SetLit("struck", new Vector4(colour.R, colour.G, colour.B, colour.A));

    /// <summary>Hide the drawing from the feet up; 0 shows all of it and 1 none.</summary>
    public void SetUnseen(float share) => SetLit("unseen", share);

    /// <summary>Take the color out of the drawing; 0 leaves all of it and 1 none.</summary>
    public void SetDrained(float share) => SetLit("drained", share);

    private float _keyRimShare = 1f;

    /// <summary>Hold pale colours back in a strong light by <paramref name="ease"/>, and take <paramref name="rimShare"/> of the look's rim. 0 and 1 draw it as authored.</summary>
    public void SetPale(float ease, float rimShare)
    {
        SetLit("pale_ease", ease);
        _keyRimShare = rimShare;
    }

    /// <summary>This body's own share of what the look lets a sprite take from the lamps.</summary>
    public float LampShare { get; set; } = 1f;

    /// <summary>For a page of several bodies: each casts its shadow from its own feet.</summary>
    public void CastInPlane() => SetLit("shadow_in_plane", true);

    private void RefreshLighting()
    {
        if (_lit == null) return;
        if (_litTexture != Texture)
        {
            _litTexture = Texture;
            _lit.SetShaderParameter(SpriteTextureParameter, Texture);
            var normal = SpriteNormalPages.For(_stoneOf ?? Texture);
            _lit.SetShaderParameter(NormalTextureParameter, normal != null ? normal : default(Variant));
            _lit.SetShaderParameter(HasNormalParameter, normal != null);
        }
        if (_litFeet != -Position.Y)
        {
            _litFeet = -Position.Y;
            _lit.SetShaderParameter(FeetParameter, _litFeet);
        }
        KeepStand();
        if (_litRim != Ungilded.Look.LookScene.ActiveKeyRim * _keyRimShare)
        {
            _litRim = Ungilded.Look.LookScene.ActiveKeyRim * _keyRimShare;
            _lit.SetShaderParameter(KeyRimParameter, _litRim);
        }
        if (_litAmbient != Ungilded.Look.LookScene.ActiveSpriteAmbient)
        {
            _litAmbient = Ungilded.Look.LookScene.ActiveSpriteAmbient;
            _lit.SetShaderParameter(AmbientParameter, _litAmbient);
        }
        if (_litLamps != Ungilded.Look.LookScene.ActiveSpriteLamps * LampShare)
        {
            _litLamps = Ungilded.Look.LookScene.ActiveSpriteLamps * LampShare;
            _lit.SetShaderParameter(LampParameter, _litLamps);
        }
    }

    // ------------------------------------------------------------------ Configure

    /// <summary>Set up a Mana Seed hero sheet from its sprite folder. The sprite is lifted so the
    /// character feet stand at the node origin.</summary>
    public void ConfigureHero(string sheetFolder)
    {
        Frozen = false;
        _moving = false;
        _animFrame = 0;
        _animTimer = 0;
        _isHero = true;
        _enemyDefinition = null;
        BodyHeight = 0f;
        ClearRows();
        _enemyAnimation.Clear();
        _enemyActing = false;
        _swing.Stop();
        FlipH = false;
        Offset = Vector2.Zero;
        _walkSheet = GD.Load<Texture2D>(ManaSeedSheet.SheetPath(sheetFolder, ManaSeedSheet.WalkPage));
        // The swing page is a plain Texture write away from the walk page (every Mana Seed page
        // shares the 8x8 anatomy and facing-row order), so it only has to be resident.
        _swingSheet = GD.Load<Texture2D>(ManaSeedSheet.SheetPath(sheetFolder, ManaSeedSheet.Chop.Page));
        Texture = _walkSheet;
        Hframes = ManaSeedSheet.Columns;
        Vframes = ManaSeedSheet.Rows;
        PixelSize = HeroPixelSize;
        // Cell center sits (32 - foot margin) px above the feet; lift by that to plant feet at y=0.
        float centerAboveFeet = (ManaSeedSheet.CellPx * 0.5f - HeroFootMarginPx) * HeroPixelSize;
        Position = new Vector3(0f, centerAboveFeet, 0f);
    }

    /// <summary>Load the folder's authored animation and placement resource.</summary>
    public void ConfigureEnemy(string folder)
        => ConfigureEnemy(EnemySpriteMap.Definition(folder));

    public void ConfigureEnemy(EnemySpriteDefinition? definition)
    {
        Frozen = false;
        _stoneOf = null;
        _moving = false;
        _glowEnabled = true;
        _isHero = false;
        _walkSheet = null;
        _swingSheet = null;
        _swing.Stop();
        _enemyAnimation.Clear();
        _enemyActing = _gripShown = _holding = false;
        Lying = LyingPose.None;
        _rising = false;
        _moveClip = "";
        ForgetSheathe();
        _enemyDefinition = definition;
        Texture = null;
        Hframes = Vframes = 1;
        Frame = 0;
        BodyHeight = 0;
        _measuredBack = null;
        ClearRows();
        if (definition != null) PixelSize = definition.PixelSize;
        if (definition == null || definition.PixelSize <= 0 || !PlayEnemyAnimation(StanceClip(definition)))
        {
            GD.PushError("Enemy sprite definition requires a valid idle animation and positive pixel size.");
            return;
        }
        PixelSize = definition.PixelSize;
        ApplyEnemyTexture();
        // Transparent headroom is canvas padding, not body height. Use the idle bounds once so
        // attack poses cannot bounce the HP bar and name.
        BodyHeight = ((Texture?.GetHeight() ?? 0) - definition.FootMarginPixels) * definition.PixelSize
            + definition.VisualElevationMetres;
        using var image = Texture?.GetImage();
        if (image != null && Texture != null)
            BodyHeight = (Texture.GetHeight() - definition.FootMarginPixels - image.GetUsedRect().Position.Y)
                * definition.PixelSize + definition.VisualElevationMetres;
        ApplyFacing();
        BuildRows(definition);
        ConfigureCoat();
        ConfigureUnlitColours();
        StartSwayApart(definition);
    }

    /// <summary>Play any authored clip. Missing movement clips fall back to the authored idle.</summary>
    public bool PlayEnemyAnimation(StringName name)
    {
        if (_isHero || Frozen || _enemyDefinition == null || _enemyActing) return false;
        var definition = _enemyDefinition;
        if (definition.Frames == null) return false;
        if (!_glowEnabled && (name == definition.IdleAnimation || name == definition.MoveAnimation)
            && !string.IsNullOrEmpty(definition.UnlitAnimation.ToString()))
            name = name == definition.MoveAnimation && !definition.UnlitMoveAnimation.IsEmpty ? definition.UnlitMoveAnimation : definition.UnlitAnimation;
        if (!definition.Frames.HasAnimation(name) || definition.Frames.GetFrameCount(name) == 0)
            name = definition.IdleAnimation;
        if (_enemyAnimation.Animation == name && _enemyAnimation.Playing) return true;
        var previous = Texture;
        if (!_enemyAnimation.Play(Pages(name), name)) return false;
        if (previous?.GetHeight() != _enemyAnimation.Texture?.GetHeight()) ApplyEnemyTexture();
        else { Texture = _enemyAnimation.Texture; ApplyGroundAnchor(); }
        return true;
    }

    /// <summary>False while the creature rests in its unlit picture.</summary>
    public bool GlowEnabled => _glowEnabled;

    /// <summary>Select the authored unlit rest clip, if this creature has one. A running attack
    /// or hurt clip finishes first; its recovery then selects the correct resting clip.</summary>
    public void SetGlowEnabled(bool enabled)
    {
        if (_glowEnabled == enabled) return;
        _glowEnabled = enabled;
        if (!_isHero && _enemyDefinition != null && !_enemyActing && !Frozen)
            PlayEnemyAnimation(StanceClip(_enemyDefinition));
    }

    private void ApplyEnemyTexture()
    {
        Texture = _enemyAnimation.Texture;
        if (Texture == null || _enemyDefinition == null) return;
        float margin = _enemyDefinition.FootMarginPixels;
        if (_enemyAnimation.Animation is { } clip && _enemyDefinition.LowerRows.TryGetValue(clip, out int lower)) margin += lower;
        Position = new Vector3(0, (Texture.GetHeight() * 0.5f - margin) * _enemyDefinition.PixelSize
            + _enemyDefinition.VisualElevationMetres, 0);
        ApplyGroundAnchor();
    }

    private void ApplyGroundAnchor()
    {
        float anchor = _enemyDefinition?.GroundAnchorX ?? -1f;
        if (anchor >= 0f && _enemyAnimation.Animation is { } clip) anchor += _enemyDefinition!.LeftPixels(clip);
        float offset = Texture != null && anchor >= 0f ? Texture.GetWidth() * 0.5f - anchor : 0f;
        // Sprite3D.Offset is in billboard pixel coordinates; FlipH flips UVs, not this offset.
        Offset = new Vector2(FlipH ? -offset : offset, RiseOffset) + _feetShift;
    }

    // ------------------------------------------------------------------ Per-frame

    public override void _Process(double delta)
    {
        StandOnFeet();
        // Standalone (F6) blockout: no sheet configured, so there is nothing to animate.
        if (Frozen) return;
        if (!_isHero)
        {
            if (_enemyDefinition == null || WaitForLanding(delta) || WaitForBlow(delta)) return;
            WaitForGrip(delta);
            TickSteps(delta);
            TickCoat(delta);
            var previous = _enemyAnimation.Texture;
            _enemyAnimation.Tick(TickEase(TickStow(delta)) * (_enemyActing ? AnimationSpeed * _hurtSpeed : AnimationSpeed * _stepRate));
            if (_enemyActing && !_enemyAnimation.Playing && !HoldsEnd(delta))
            {
                _enemyActing = _rising = false;
                if (_actionClip is { PutsOutGlow: true } spent && spent.Animation == _enemyAnimation.Animation) _glowEnabled = false;
                if (!LetGo()) PlayEnemyAnimation(StanceClip(_enemyDefinition));
            }
            if (!_enemyActing && !_poseStays && !_enemyAnimation.Playing && _enemyAnimation.Animation == _heldPose) HeldPose = "";
            EndSettle();
            if (_enemyAnimation.Texture != previous)
            {
                // Same-size frames must not cancel presenter position effects.
                if (_enemyAnimation.Texture?.GetHeight() != previous?.GetHeight()) ApplyEnemyTexture();
                else { Texture = _enemyAnimation.Texture; ApplyGroundAnchor(); }
            }
            TickRise(delta);
            ApplyFacing();
            return;
        }
        if (_walkSheet == null) return;

        // A hero swing clip outranks walk and stand until it finishes. The frame loop below would
        // otherwise overwrite the clip cell with a stand or walk cell every tick. The presenter paces
        // the world effect off SwingImpactDelay, so nothing has to be read back from the clip here.
        if (_swing.IsPlaying)
        {
            _swing.Tick((float)delta);
            if (_swing.IsPlaying)
            {
                if (!Frozen) Frame = _swing.SheetFrame(FacingRow());
                return;
            }
            // Finished this very tick: hand the sprite back rather than draw one frame of a dead clip
            // (the walk page cells at those indices mean something else entirely).
            EndSwing();
        }

        // Animation clock: heroes only animate while walking; enemies idle-cycle continuously.
        float frameTime = ManaSeedSheet.WalkFrameTime;
        _animTimer += (float)delta * AnimationSpeed;
        if (_animTimer >= frameTime)
        {
            _animTimer -= frameTime;
            _animFrame = (_animFrame + 1) % ManaSeedSheet.WalkFrames;
        }

        if (!Frozen) ApplyFacing();
    }

    /// <summary>The current 3D camera of the viewport. It is kept only while it is the current one: a fight's camera outlives the
    /// fight, and someone on the map who kept it would face the wrong way on screen.</summary>
    private Camera3D? ResolveCamera()
    {
        if (_camera != null && IsInstanceValid(_camera) && _camera.IsCurrent()) return _camera;
        _camera = GetViewport()?.GetCamera3D();
        return _camera;
    }

    private Vector2 ScreenFacing() => CameraFacing.OnScreen(Facing, ResolveCamera());

    private int FacingRow() => CameraFacing.Row(Facing, ResolveCamera());

    /// <summary>Pick the sprite row (hero) or the flip (enemy) from facing as the camera sees it.</summary>
    public void ApplyFacing()
    {
        if (_isHero)
        {
            int dir = FacingRow();
            Frame = _moving
                ? (ManaSeedSheet.WalkRowOffset + dir) * ManaSeedSheet.Columns + _animFrame
                : dir * ManaSeedSheet.Columns;
        }
        else
        {
            if (ViewsActive)
            {
                ApplyView();
                return;
            }
            // Enemy art faces screen-right by default; flip when logical facing points screen-left.
            float sx = ScreenFacing().X;
            bool facesRight = _enemyDefinition?.FacesRight ?? true;
            if (sx < -0.1f) FlipH = facesRight;
            else if (sx > 0.1f) FlipH = !facesRight;
            ApplyGroundAnchor();
        }
    }

    // ------------------------------------------------------------------ Swing clip

    /// <summary>
    /// Start the hero axe-swing clip (<see cref="ManaSeedSheet.Chop"/> on the character
    /// <see cref="ManaSeedSheet.AxePage"/>). No-op for an enemy, for a frozen sprite, and for a hero
    /// whose sheet set failed to load. The caller waits <see cref="SwingImpactDelay"/> for the strike
    /// frame; the follow-through then plays out and hands the sprite back in <see cref="_Process"/>.
    /// </summary>
    /// <returns>True if a clip actually started, so a caller can use a plain lunge instead.</returns>
    public bool PlaySwing()
    {
        if (!_isHero || Frozen || _swingSheet == null) return false;
        Texture = _swingSheet;
        _swing.Play(ManaSeedSheet.Chop);
        Frame = _swing.SheetFrame(FacingRow());
        return true;
    }

    /// <summary>Return the sprite to the movement page once the clip ends. Only Texture and Frame are
    /// ever written here. Every page shares the sheet anatomy, so nothing else has to change.</summary>
    private void EndSwing()
    {
        _swing.Stop();
        if (_walkSheet != null) Texture = _walkSheet;
    }
}
