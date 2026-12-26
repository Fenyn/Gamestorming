using Ungilded.UI;
using Godot;
using PF2e.Companions;

namespace Ungilded.Combat;

/// <summary>How much of a token the player's side may see.</summary>
public enum TokenPresence
{
    /// <summary>Drawn whole.</summary>
    Shown,
    /// <summary>An invisible ally: drawn see-through.</summary>
    Translucent,
    /// <summary>A hidden foe: the body is gone and the board marks its square instead.</summary>
    SquareOnly,
    /// <summary>Inside a monster: the body is gone, and its HP bar and light stay.</summary>
    Swallowed,
    /// <summary>An undetected foe: nothing is drawn and it cannot be picked.</summary>
    Hidden,
}

/// <summary>
/// Rule state the token shows on top of its character: detection (<see cref="TokenPresence"/>), a
/// polymorph form tint, a side change (Bind Undead) and the familiar's stand-in sprite. The board's
/// rule views decide the state; the token only draws it.
/// </summary>
public partial class UnitVisual3D
{
    /// <summary>Sprite folder a familiar uses. Its own art does not exist yet.</summary>
    [Export(PropertyHint.Dir)] public string FamiliarSpriteFolder { get; set; } = "";

    /// <summary>Scale on the familiar's stand-in sprite, so it reads as Tiny beside a Small one.</summary>
    [Export(PropertyHint.Range, "0.2,1,0.05")] public float FamiliarSpriteScale { get; set; } = 0.65f;

    /// <summary>How see-through an invisible ally is drawn (GeometryInstance3D.transparency).</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float InvisibleTransparency { get; set; } = 0.55f;

    /// <summary>Multiplied into the sprite's rest tint while the creature is in a polymorph form.</summary>
    [Export] public Color FormTint { get; set; } = new(0.82f, 0.74f, 1f);

    public TokenPresence Presence { get; private set; } = TokenPresence.Shown;

    /// <summary>True while the form tint is applied.</summary>
    public bool FormShown { get; private set; }

    private Color _lookTint = Colors.White;
    private int _shownTeam;

    private bool IsFamiliar => FamiliarBond.OfCreature(_character) != null;

    /// <summary>The familiar's sprite folder, or null when this is not a familiar or none is set.</summary>
    private string? FamiliarFolder => !string.IsNullOrEmpty(FamiliarSpriteFolder) && IsFamiliar ? FamiliarSpriteFolder : null;

    /// <summary>Shrink the stand-in sprite after the folder is configured.</summary>
    private void ApplyFamiliarScale()
    {
        if (FamiliarFolder == null) return;
        _sprite.Scale *= FamiliarSpriteScale;
        _hpBarY *= FamiliarSpriteScale;
    }

    private HiddenTag3D? _hiddenTag;
    private bool _hiddenHovered;

    /// <summary>The tag the hidden square shows ("3A"), or empty while the square is not marked.</summary>
    public string HiddenTagText => _hiddenTag is { Visible: true } tag ? tag.Text : "";

    /// <summary>Brighten the hidden square's tag while the pointer is on the square.</summary>
    public void SetHiddenHover(bool hovered)
    {
        if (_hiddenHovered == hovered) return;
        _hiddenHovered = hovered;
        RefreshHiddenTag();
    }

    /// <summary>The timeline number and letter, or the letter alone off the timeline.</summary>
    private void RefreshHiddenTag()
    {
        _hiddenTag ??= GetNodeOrNull<HiddenTag3D>("%HiddenTag");
        if (_hiddenTag == null) return;
        if (Presence == TokenPresence.SquareOnly && !_dead)
            _hiddenTag.ShowTag(TimelineNumberText.Length > 0 ? TimelineNumberText : _letter, _hiddenHovered);
        else _hiddenTag.HideTag();
    }

    /// <summary>How long a creature that comes into view in a clip waits for it. The rules show it before the clip starts.</summary>
    [Export] public double RevealWaitSeconds { get; set; } = 0.6;
    private ulong _revealBy;

    public void SetPresence(TokenPresence presence)
    {
        if (_character == null) return;
        if (presence != TokenPresence.Shown || Presence is not (TokenPresence.Hidden or TokenPresence.SquareOnly)) _revealBy = 0;
        else if (_sprite.ComesIntoView && !_dead)
        {
            if (_revealBy == 0) _revealBy = Time.GetTicksMsec() + (ulong)(RevealWaitSeconds * 1000);
            if (Time.GetTicksMsec() < _revealBy) return;
        }
        if (presence == Presence) return;
        Presence = presence;
        RefreshHiddenTag();
        bool body = presence is TokenPresence.Shown or TokenPresence.Translucent;
        if (_lift != null) _lift.Visible = body || presence == TokenPresence.Swallowed;
        DrawBody(presence != TokenPresence.Swallowed);
        if (_shadow != null) _shadow.Visible = body && !Riding;
        _ring.Visible = body && !_walking && !_ringHidden;
        _sprite.Transparency = presence == TokenPresence.Translucent ? InvisibleTransparency : 0f;
        if (!_dead && _character.Health?.IsDead != true) _pick.SetPickable(presence is not (TokenPresence.Hidden or TokenPresence.Swallowed));
    }

    /// <summary>The clip a revealed creature waited for has started.</summary>
    private void RevealNow()
    {
        if (_revealBy == 0) return;
        _revealBy = 1;
        SetPresence(TokenPresence.Shown);
    }

    /// <summary>A Strike that begins out of sight has started: the rules may still count the creature as unseen.</summary>
    private void ComeIntoView()
    {
        if (_dead || Presence is not (TokenPresence.Hidden or TokenPresence.SquareOnly)) return;
        _revealBy = 1;
        SetPresence(TokenPresence.Shown);
    }

    /// <summary>True while the creature is merged with a tree or an object.</summary>
    public bool InMeld { get; private set; }

    /// <summary>The key of the clip that steps out of a tree or an object, after <see cref="Ungilded.Data.EnemyActionClip.EndPrefix"/>.</summary>
    private const string MeldPart = "meld";

    public void SetInMeld(bool melded)
    {
        if (InMeld == melded) return;
        InMeld = melded;
        if (!melded && !_dead && Presence == TokenPresence.Shown) PlayAbility(Ungilded.Data.EnemyActionClip.EndPrefix + MeldPart, out _);
    }

    private bool _standsClear;
    private Vector3 _clearScale, _clearSpot;
    private float _clearMetres;

    /// <summary>Draw the body in front of the tree or the object it leaves, at the same place and size on screen, until it walks off.</summary>
    private void StandClear()
    {
        float metres = _dead ? 0f : _sprite.OutInFront;
        if (metres > 0f) (_clearMetres, _clearSpot) = (metres, GlobalPosition);
        else if (_standsClear && !_dead && !InMeld && GlobalPosition.IsEqualApprox(_clearSpot)) metres = _clearMetres;
        if (metres <= 0f && !_standsClear) return;
        if (!_standsClear) _clearScale = _sprite.Scale;
        _standsClear = metres > 0f;
        _sprite.Position = _spriteRest;
        _sprite.Scale = _clearScale;
        if (!_standsClear || GetViewport().GetCamera3D() is not { } camera) return;
        bool flat = camera.Projection == Camera3D.ProjectionType.Orthogonal;
        var way = flat ? camera.GlobalBasis.Z.Normalized() : camera.GlobalPosition - _sprite.GlobalPosition;
        if (!flat) _sprite.Scale = _clearScale * (1f - metres / way.Length());
        _sprite.GlobalPosition += way.Normalized() * metres;
    }

    /// <summary>True while the token is shown as inside a monster.</summary>
    public bool Swallowed => _swallower != null;

    /// <summary>True once the board has shown it turning to smoke, until it takes shape. The rules take it off the board before
    /// the blow that set it off has landed on screen.</summary>
    public bool SeenToDisperse { get; private set; }

    /// <summary>The rules' id for turning to wind or smoke. The art's end clip for it shows the return.</summary>
    private const string DisperseAbility = "disperse";

    public void SetSeenToDisperse(bool seen)
    {
        if (SeenToDisperse == seen) return;
        SeenToDisperse = seen;
        if (seen) SetPresence(TokenPresence.Hidden);
        else if (!_dead) PlayAbility(Ungilded.Data.EnemyActionClip.EndPrefix + DisperseAbility, out _);
    }

    private UnitVisual3D? _swallower;
    private int _shownInside;

    /// <summary>Hide the body inside a monster, or show it again for null. The monster keeps its held pose until then.</summary>
    public void SetSwallowedBy(UnitVisual3D? monster)
    {
        if (_character == null || _swallower == monster) return;
        if (GodotObject.IsInstanceValid(_swallower)) _swallower!._shownInside--;
        _swallower = monster;
        if (monster != null) monster._shownInside++;
        SetPresence(Swallowed ? TokenPresence.Swallowed : TokenPresence.Shown);
    }

    /// <summary>Farther than any camera stands.</summary>
    private const float OutOfSight = 100000f;

    /// <summary>Hides one thing and not its children. Changing its Layers for this crashes the renderer (Godot 4.6.2): a light it
    /// was lit by keeps a link to it after it is freed.</summary>
    public static void Draw(GeometryInstance3D thing, bool drawn) => thing.VisibilityRangeBegin = drawn ? 0f : OutOfSight;

    /// <summary>Hide the body from the cameras. Its children keep their light.</summary>
    private void DrawBody(bool drawn)
    {
        Draw(_sprite, drawn);
        GetNode<HandLantern>("%Lantern").DrawBody(drawn);
    }

    /// <summary>Tint the body while the creature holds a polymorph form.</summary>
    public void ShowForm(bool inForm)
    {
        if (_character == null || inForm == FormShown) return;
        FormShown = inForm;
        _restTint = RestTint();
        if (_dead) return;
        _modulateTween?.Kill();
        _sprite.Modulate = _restTint;
    }

    /// <summary>Recolour the ring, the outline and the HP plate when the creature changes sides.
    /// SetTeamColor replaces the ring's material, so the ring is laid on the board again.</summary>
    public void RefreshTeam(Ungilded.Terrain.TerrainHeightMap height)
    {
        if (_character == null || _shownTeam == _character.TeamId) return;
        _shownTeam = _character.TeamId;
        var team = _character.TeamId == 1 ? UiColors.Ally : UiColors.Enemy;
        _ring.SetTeamColor(team);
        var board = IsInsideTree() ? GlobalTransform * Transform.AffineInverse() : Transform3D.Identity;
        _ring.SetSurface(_character.GridPosition, _character.TileWidth, height, board);
        _ring.SetActive(ShownActive);
        _sprite.SetSilhouetteColor(team with { A = SilhouetteAlpha });
        _hpBar.SetTeam(team);
    }
}
