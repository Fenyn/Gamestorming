using Godot;
using PF2e.Core;
using PF2e.Grid;
using PF2e.Utilities;

namespace Ungilded.Combat;

/// <summary>
/// Altitude presentation: %Lift raises the body of a flyer and sinks a burrower's body under the
/// ground, where the sprite's see-through outline shows it. The blob shadow stays on the ground,
/// shrinking and fading with height, and %DropLine joins it to the body. A burrower's shadow turns
/// the colour of turned earth. A swimmer at the surface stands in the water to the waist, and a unit in shallow water to the shins, with no shadow. The presenter drives the lift step by step during a move; between
/// moves the token follows the character's altitude on its own (a fall, a spell).
/// </summary>
public partial class UnitVisual3D
{
    /// <summary>Seconds a change of altitude outside a move takes to show.</summary>
    [Export] public float AltitudeTweenSeconds { get; set; } = 0.3f;

    /// <summary>Share of the body height a burrower sinks below the surface.</summary>
    [Export] public float BurrowSinkFraction { get; set; } = 0.9f;

    /// <summary>Share of the body height under water while the unit swims at the surface.</summary>
    [Export(PropertyHint.Range, "0,1,0.01")] public float SwimSinkFraction { get; set; } = 0.45f;

    /// <summary>Share of the body height under water while the unit stands in shallow water.</summary>
    [Export(PropertyHint.Range, "0,0.4,0.01")] public float WadeSinkFraction { get; set; } = 0.28f;

    /// <summary>Lift, metres, at which the airborne shadow reaches its smallest and faintest.</summary>
    [Export] public float AirShadowFadeMetres { get; set; } = 10f;

    /// <summary>Shadow scale at <see cref="AirShadowFadeMetres"/> and above.</summary>
    [Export] public float AirShadowMinScale { get; set; } = 0.55f;

    /// <summary>Shadow alpha multiplier at <see cref="AirShadowFadeMetres"/> and above.</summary>
    [Export] public float AirShadowMinAlpha { get; set; } = 0.35f;

    /// <summary>Lift, metres, under which no drop line is drawn.</summary>
    [Export] public float DropLineMinMetres { get; set; } = 0.1f;

    /// <summary>Shadow tint over a burrowed unit.</summary>
    [Export] public Color BurrowShadowColor { get; set; } = new(0.24f, 0.16f, 0.09f, 0.9f);

    /// <summary>Shadow scale over a burrowed unit: the patch of turned earth.</summary>
    [Export] public float BurrowShadowScale { get; set; } = 1.25f;

    /// <summary>How long a body that the rules put underground waits for the move that takes it there. A reaction to a
    /// Strike changes the rules at once and shows its events after the Strike.</summary>
    [Export] public float BurrowWaitSeconds { get; set; } = 30f;

    private double _sinkWait;
    private AltitudeLift? _lift;
    private MeshInstance3D? _dropLine;
    private Color _shadowRest;
    private bool _walking;
    private bool _inWater;

    /// <summary>The altitude the token shows, in feet (negative while burrowed).</summary>
    public int ShownAltitudeFeet => _lift?.AltitudeFeet ?? 0;

    /// <summary>The body's lift in metres, for effects placed against the body.</summary>
    public float LiftMetres => _lift?.Metres ?? 0f;

    private void ConfigureAltitude()
    {
        _lift = GetNodeOrNull<AltitudeLift>("%Lift");
        _dropLine = GetNodeOrNull<MeshInstance3D>("%DropLine");
        if (_lift == null) return;
        _shadowRest = _shadow?.Modulate ?? Colors.Black;
        _lift.BurrowDepthMetres = _hpBarY * BurrowSinkFraction;
        _lift.LiftChanged += OnLiftChanged;
        ShowAltitude(_character.AltitudeFeet, 0f);
    }

    /// <summary>Show <paramref name="altitudeFeet"/> over <paramref name="seconds"/> (null uses
    /// <see cref="AltitudeTweenSeconds"/>).</summary>
    public void ShowAltitude(int altitudeFeet, float? seconds = null)
        => ShowAltitudeAt(_character.GridPosition, altitudeFeet, seconds ?? AltitudeTweenSeconds);

    /// <summary>Show one step of a move that ends in <paramref name="tile"/>. A step with no altitude of its own keeps the one shown.</summary>
    public void ShowStep(PF2e.Vector2Int tile, int? altitudeFeet, float seconds)
    {
        if (altitudeFeet != null || SwimDepth(tile, ShownAltitudeFeet) != (_lift?.WaterMetres ?? 0f)) ShowAltitudeAt(tile, altitudeFeet ?? ShownAltitudeFeet, seconds);
    }

    private void ShowAltitudeAt(PF2e.Vector2Int tile, int altitudeFeet, float seconds)
    {
        if (_lift == null) return;
        if (InDeepWater(tile) || InShallowWater(tile)) _inWater = true;
        else if (altitudeFeet != 0) _inWater = false;
        _lift.Show(altitudeFeet, seconds, SwimDepth(tile, altitudeFeet));
    }

    private bool InDeepWater(PF2e.Vector2Int tile) => DeepWaterRules.IsDeep(CharacterEncounter.GridOf(_character), tile, _character.TileWidth);

    private bool InShallowWater(PF2e.Vector2Int tile)
    {
        if (CharacterEncounter.GridOf(_character) is not { } grid) return false;
        foreach (var square in CreatureSizeHelper.GetOccupiedTiles(tile, Mathf.Max(1, _character.TileWidth)))
            if (grid.GetTile(square) is not { Water: true }) return false;
        return true;
    }

    /// <summary>How deep the body stands in the water of <paramref name="tile"/>, in metres.</summary>
    private float SwimDepth(PF2e.Vector2Int tile, int altitudeFeet)
    {
        float sinks = altitudeFeet != 0 ? 0f : InDeepWater(tile) ? SwimSinkFraction : InShallowWater(tile) ? WadeSinkFraction : 0f;
        if (sinks == 0f) return 0f;
        using var binding = CharacterEncounter.RuntimeOf(_character)?.Enter();
        return TerrainMovementRules.WalksOnWater(_character) ? 0f : _hpBarY * sinks;
    }

    private void OnLiftChanged(float metres)
    {
        _sprite.SetWaterLine(_inWater && metres < 0f && ShownAltitudeFeet == 0 ? GlobalPosition.Y : null);
        _sprite.SetSwimming(_inWater && metres < -0.5f * _hpBarY * (WadeSinkFraction + SwimSinkFraction) && ShownAltitudeFeet == 0);
        if (_shadow != null)
        {
            if (metres < 0f)
            {
                _shadow.Modulate = _inWater ? Colors.Transparent : BurrowShadowColor;
                _shadow.Scale = new Vector3(BurrowShadowScale, 1f, BurrowShadowScale);
            }
            else
            {
                float t = AirShadowFadeMetres > 0f ? Mathf.Clamp(metres / AirShadowFadeMetres, 0f, 1f) : 0f;
                float scale = Mathf.Lerp(1f, AirShadowMinScale, t);
                _shadow.Modulate = _shadowRest with { A = _shadowRest.A * Mathf.Lerp(1f, AirShadowMinAlpha, t) };
                _shadow.Scale = new Vector3(scale, 1f, scale);
            }
        }
        if (_dropLine != null)
        {
            _dropLine.Visible = metres >= DropLineMinMetres;
            _dropLine.Scale = new Vector3(1f, Mathf.Max(metres, 0.001f), 1f);
            _dropLine.Position = new Vector3(0f, metres * 0.5f, 0f);
        }
    }

    /// <summary>Follow what the rules change between events: lying down and standing up, and between moves the
    /// altitude (a fall, a levitation, a dive by a spell).</summary>
    public override void _Process(double delta)
    {
        if (_character != null) RefreshLying();
        StandClear();
        StepAside((float)delta);
        if (_lift == null || _walking || _dead || _character == null) return;
        bool sinks = _character.AltitudeFeet < 0 && _lift.AltitudeFeet >= 0;
        _sinkWait = sinks ? _sinkWait + delta : 0;
        if (sinks && _sinkWait < BurrowWaitSeconds) return;
        if (_character.AltitudeFeet != _lift.AltitudeFeet || SwimDepth(_character.GridPosition, _character.AltitudeFeet) != _lift.WaterMetres)
            ShowAltitude(_character.AltitudeFeet);
    }
}
