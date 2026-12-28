using System;
using Godot;
using Ungilded.Look;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>Turns the field's light with the clock, from one key to the next.</summary>
public partial class DayLight : Node
{
    [Export] public FieldSegment Field { get; set; } = null!;

    /// <summary>In the order of the day.</summary>
    [Export] public DayLightKey[] Keys { get; set; } = Array.Empty<DayLightKey>();

    /// <summary>Game minutes the sky waits before it takes new colours. Each change draws the sky's reflections again.</summary>
    [Export] public double SkyMinutes { get; set; } = 10;

    private LookScene? _look;
    private ProceduralSkyMaterial? _sky;
    private double _skyAt = double.NegativeInfinity;

    public void Show(double minute)
    {
        if (Field.Stage.Look is not { KeyLight: { } sun, Environment.Environment: { } air } look || Keys.Length == 0) return;
        if (look != _look) TakeSky(look, air);
        int next = Array.FindIndex(Keys, k => k.Minute > minute);
        var to = Keys[next < 0 ? Keys.Length - 1 : next];
        var from = next == 0 ? to : Keys[next < 0 ? Keys.Length - 1 : next - 1];
        float share = to == from ? 0f : (float)((minute - from.Minute) / (to.Minute - from.Minute));

        sun.RotationDegrees = new Vector3(-Mathf.Lerp(from.Height, to.Height, share), 180f - Mathf.Lerp(from.Bearing, to.Bearing, share), 0f);
        sun.LightColor = from.Light.Lerp(to.Light, share);
        sun.LightEnergy = Mathf.Lerp(from.Energy, to.Energy, share);
        air.AmbientLightColor = from.Shade.Lerp(to.Shade, share);
        air.AmbientLightEnergy = Mathf.Lerp(from.ShadeEnergy, to.ShadeEnergy, share);
        air.FogLightColor = from.Haze.Lerp(to.Haze, share);
        if (_sky == null || Math.Abs(minute - _skyAt) < SkyMinutes) return;
        _skyAt = minute;
        _sky.SkyTopColor = from.SkyTop.Lerp(to.SkyTop, share);
        _sky.SkyHorizonColor = _sky.GroundHorizonColor = from.SkyRim.Lerp(to.SkyRim, share);
    }

    /// <summary>The scene's sky is shared, so the look gets a copy.</summary>
    private void TakeSky(LookScene look, Godot.Environment air)
    {
        _look = look;
        _skyAt = double.NegativeInfinity;
        _sky = null;
        if (air.Sky?.SkyMaterial is not ProceduralSkyMaterial shared) return;
        var own = (Sky)air.Sky.Duplicate();
        own.SkyMaterial = _sky = (ProceduralSkyMaterial)shared.Duplicate();
        air.Sky = own;
    }
}
