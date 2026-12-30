using Godot;
using Ungilded.UI;

namespace Ungilded.Combat;

/// <summary>A creature that stands in front of the target goes see-through, with its number and HP bar, and keeps an outline.</summary>
public partial class UnitVisual3D
{
    /// <summary>How see-through the body and its plate go (GeometryInstance3D.transparency).</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float AsideTransparency { get; set; } = 0.72f;
    [Export] public float AsideSeconds { get; set; } = 0.12f;

    /// <summary>Opacity of the outline while see-through, and of the one a hero with the turn keeps.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float AsideOutline { get; set; } = 0.6f;
    [Export(PropertyHint.Range, "0,1,0.05")] public float AsideActiveOutline { get; set; } = 0.9f;

    private bool _aside, _plateAside;
    private float _asideShare, _plateShare;

    /// <summary>Go see-through, or come back. The dead, the walking and the hidden stay as they are.</summary>
    public void SetAside(bool aside) => _aside = aside;

    /// <summary>Make only the number and the HP bar see-through, or bring them back.</summary>
    public void SetPlateAside(bool aside) => _plateAside = aside;

    /// <summary>True when <see cref="SetAside"/> can show on this creature now.</summary>
    public bool CanStandAside => !_dead && !_walking && Presence is TokenPresence.Shown or TokenPresence.Translucent;

    private void StepAside(float delta)
    {
        float body = _aside && !_dead && !_walking ? 1f : 0f, plate = _plateAside && !_dead ? 1f : 0f;
        if (_asideShare == body && _plateShare == plate) return;
        _asideShare = _dead ? 0f : Mathf.MoveToward(_asideShare, body, delta / AsideSeconds);
        _plateShare = _dead ? 0f : Mathf.MoveToward(_plateShare, plate, delta / AsideSeconds);
        ShowSeeThrough();
    }

    /// <summary>The one writer of the body's transparency: an invisible ally's and a creature standing aside multiply.</summary>
    private void ShowSeeThrough()
    {
        float aside = _asideShare * AsideTransparency;
        float own = Presence == TokenPresence.Translucent ? InvisibleTransparency : 0f;
        _sprite.SetSeeThrough(1f - (1f - own) * (1f - aside));
        DrawBody(Presence != TokenPresence.Swallowed);
        float plate = Mathf.Max(_asideShare, _plateShare) * AsideTransparency;
        _hpBar.SetTransparency(plate);
        _badges.SetTransparency(plate);
        RefreshSelection();
    }

    private void RefreshSelection()
    {
        var team = _character?.TeamId == 1 ? UiColors.Ally : UiColors.Enemy;
        var color = OutlineShown ? ShownActive && _isHero ? UiColors.CharacterAccent(_character!.Id) : UiColors.Accent
            : _aimed ?? team;
        if (_asideShare > 0f)
            color.A = Mathf.Lerp(OutlineShown ? 1f : 0f, OutlineShown ? AsideActiveOutline : AsideOutline, _asideShare);
        _sprite.SetHoverHighlight(OutlineShown || _aimed != null || _asideShare > 0f, color);
    }
}
