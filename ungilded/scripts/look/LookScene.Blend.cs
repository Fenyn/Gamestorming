using Godot;

namespace Ungilded.Look;

public partial class LookScene
{
    private static readonly StringName[] BlendedAir =
        { "ambient_light_color", "ambient_light_energy", "fog_light_color", "adjustment_brightness", "adjustment_contrast", "adjustment_saturation" };

    private static readonly StringName[] KeyShadow = { "shadow_opacity", "shadow_blur", "light_angular_distance" };

    private static readonly string[] BlendedPost = { "vignette_color", "vignette_strength", "vignette_radius", "vignette_softness" };

    /// <summary>Share of a blend in which the old key light goes down. The new one comes up in the rest.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float KeySwapShare { get; set; } = 0.45f;

    private Tween? _blend;

    /// <summary>Move the light to that of <paramref name="look"/> over <paramref name="seconds"/>. The air and the post layer blend
    /// throughout. The key light goes out, takes the new direction while it is dark, and comes up again, so no shadow swings
    /// round. What the look places on the board and its sprite tint stay, so only looks that share those blend.</summary>
    public void BlendTo(PackedScene look, float seconds)
    {
        FinishBlend();
        var goal = look.Instantiate<LookScene>();
        goal.SteadyShadows();
        float down = seconds * KeySwapShare;
        _blend = CreateTween().SetParallel();
        if (_authored is { } air && goal.Environment.Environment is { } to)
        {
            float thinned = _authoredFogDensity > 0f ? air.FogDensity / _authoredFogDensity : 1f;
            _authoredFogDensity = to.FogDensity;
            foreach (var part in BlendedAir) _blend.TweenProperty(air, new NodePath(part), to.Get(part), seconds);
            // The haze of a walked map (HazeFrom) is the same under every light. Only its colour blends.
            if (air.FogMode == to.FogMode) _blend.TweenProperty(air, "fog_density", to.FogDensity * thinned, seconds);
            var sky = to.Sky;
            _blend.TweenCallback(Callable.From(() => air.Sky = sky)).SetDelay(down);
        }
        if (PostOverlay?.Material is ShaderMaterial shared && goal.PostOverlay?.Material is ShaderMaterial postGoal)
        {
            // The material belongs to the look's scene, and its next instance starts from it.
            var post = (ShaderMaterial)shared.Duplicate();
            PostOverlay.Material = post;
            foreach (string part in BlendedPost)
                _blend.TweenProperty(post, "shader_parameter/" + part, postGoal.GetShaderParameter(part), seconds);
        }
        if (KeyLight is { } key && goal.KeyLight is { } keyGoal)
        {
            var (colour, energy, turn) = (keyGoal.LightColor, keyGoal.LightEnergy, keyGoal.Quaternion);
            var shadow = System.Array.ConvertAll(KeyShadow, part => keyGoal.Get(part));
            _blend.TweenProperty(key, "light_energy", 0f, down).SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.InOut);
            _blend.TweenCallback(Callable.From(() =>
            {
                key.LightColor = colour;
                key.Quaternion = turn;
                for (int i = 0; i < KeyShadow.Length; i++) key.Set(KeyShadow[i], shadow[i]);
            })).SetDelay(down);
            _blend.TweenProperty(key, "light_energy", energy, seconds - down).From(0f).SetDelay(down)
                .SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.InOut);
            _blend.TweenProperty(this, nameof(KeyRim), goal.KeyRim, seconds);
            _authoredKey = _boardKey = energy;
            LanternKeyEnergy = goal.LanternKeyEnergy;
        }
        if (PeopleLight is { } people && goal.PeopleLight is { } peopleGoal)
            _blend.TweenProperty(people, "light_energy", peopleGoal.LightEnergy, seconds - down).SetDelay(down);
        var lantern = goal.OpenLantern;
        _blend.TweenCallback(Callable.From(() => OpenLantern = lantern)).SetDelay(down);
        goal.Free();
    }

    /// <summary>Put a blend still under way at its end, so a fight or a new floor never meets half of one.</summary>
    private void FinishBlend()
    {
        if (_blend is { } blend && blend.IsValid()) blend.CustomStep(3600.0);
        _blend?.Kill();
        _blend = null;
    }
}
