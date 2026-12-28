using Godot;

namespace Ungilded.Fx;

/// <summary>The light an effect throws on the creatures, walls and floor around it.</summary>
public partial class MarkLight : OmniLight3D
{
    public void Shine(ThreeMarkLook look, Vector3 from, Vector3 to, bool shadows)
    {
        if (look.LightColour is not { } colour || look.LightEnergy is not { } energy) { QueueFree(); return; }
        OmniRange = look.LightRange;
        ShadowEnabled = shadows;
        void At(float share)
        {
            LightEnergy = energy.SampleBaked(share) * look.LightPeak;
            LightColor = colour.Sample(share);
            Position = from.Lerp(to, Mathf.Clamp(share * look.LightSeconds / Mathf.Max(0.01f, look.SweepSeconds), 0, 1));
        }
        At(0);
        var tween = CreateTween();
        tween.TweenMethod(Callable.From<float>(At), 0f, 1f, look.LightSeconds);
        tween.TweenCallback(Callable.From(QueueFree));
    }
}
