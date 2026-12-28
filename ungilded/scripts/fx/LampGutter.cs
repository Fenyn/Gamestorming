using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Fx;

/// <summary>The torches and lamps near a blow to the floor gutter, then burn up again. Some of them flicker by themselves,
/// so it scales whatever energy each one has that frame.</summary>
public partial class LampGutter : Node
{
    private sealed class Lamp
    {
        public Light3D Light = null!;
        public float Own, Set = float.NaN;
    }

    private readonly List<Lamp> _lamps = new();
    private Curve _share = null!;
    private float _seconds, _time;

    /// <param name="share">What is left of the light over the time.</param>
    public void Shake(IEnumerable<Light3D> lights, Curve share, float seconds)
    {
        _lamps.AddRange(lights.Select(light => new Lamp { Light = light }));
        (_share, _seconds) = (share, seconds);
        // After the lamps have set their own flicker.
        ProcessPriority = 100;
        TreeExiting += Restore;
    }

    public override void _Process(double delta)
    {
        _time += (float)delta;
        if (_time >= _seconds) { QueueFree(); return; }
        float share = _share.Sample(_time / _seconds);
        foreach (var lamp in _lamps)
        {
            if (!IsInstanceValid(lamp.Light)) continue;
            if (lamp.Light.LightEnergy != lamp.Set) lamp.Own = lamp.Light.LightEnergy;
            lamp.Light.LightEnergy = lamp.Own * share;
            lamp.Set = lamp.Light.LightEnergy;
        }
    }

    private void Restore()
    {
        foreach (var lamp in _lamps)
            if (IsInstanceValid(lamp.Light) && lamp.Light.LightEnergy == lamp.Set) lamp.Light.LightEnergy = lamp.Own;
        _lamps.Clear();
    }
}
