using Godot;

namespace Ungilded.Look;

/// <summary>A look that turns into a later one as the day passes. <see cref="SetDay"/> puts it anywhere between the two.</summary>
public partial class LookScene
{
    private static readonly string[] SkyColours = { "sky_top_color", "sky_horizon_color", "ground_bottom_color", "ground_horizon_color" };

    /// <summary>The look at the end of the day, or null for a look with one time. It shares this one's dressing and sprite tint.</summary>
    [Export] public PackedScene? LaterLook { get; set; }

    /// <summary>Share of the day the sky waits before it takes new colours. Each change draws the sky's reflections again.</summary>
    [Export] public float SkyStep { get; set; } = 0.02f;

    private DaySpan? _day;
    private float _skyShare;

    /// <summary>Put the light at <paramref name="share"/> of the way to <see cref="LaterLook"/>. <paramref name="fresh"/> is for a
    /// board just built: the fog's density and the shadows' softness change only then, where nobody sees the step.</summary>
    public void SetDay(float share, bool fresh)
    {
        if (LaterLook == null || _authored is not { } air || KeyLight is not { } key) return;
        var day = _day ??= StartDay(LaterLook, air, key);

        for (int i = 0; i < BlendedAir.Length; i++) air.Set(BlendedAir[i], Between(day.Air[i], share));
        for (int i = 0; i < BlendedPost.Length; i++) day.Post?.SetShaderParameter(BlendedPost[i], Between(day.PostParts[i], share));
        if (fresh || Mathf.Abs(share - _skyShare) >= SkyStep)
        {
            _skyShare = share;
            for (int i = 0; i < SkyColours.Length; i++) day.Sky?.Set(SkyColours[i], Between(day.SkyParts[i], share));
        }

        key.LightColor = day.KeyColour.From.Lerp(day.KeyColour.To, share);
        key.Quaternion = day.KeyTurn.From.Slerp(day.KeyTurn.To, share);
        _authoredKey = _boardKey = LanternKeyEnergy = Mathf.Lerp(day.KeyEnergy.From, day.KeyEnergy.To, share);
        key.LightEnergy = _boardKey;
        key.ShadowOpacity = Mathf.Lerp(day.ShadowOpacity.From, day.ShadowOpacity.To, share);
        if (!fresh) return;
        key.ShadowBlur = Mathf.Lerp(day.ShadowBlur.From, day.ShadowBlur.To, share);
        key.LightAngularDistance = Mathf.Lerp(day.SunSize.From, day.SunSize.To, share);
        _authoredFogDensity = Mathf.Lerp(day.Fog.From, day.Fog.To, share);
    }

    /// <summary>Read both ends once. The sky and the post layer get materials of their own, since the scene's are shared.</summary>
    private DaySpan StartDay(PackedScene later, Godot.Environment air, DirectionalLight3D key)
    {
        var goal = later.Instantiate<LookScene>();
        goal.SteadyShadows();
        var to = goal.Environment.Environment;
        var keyTo = goal.KeyLight ?? key;

        ProceduralSkyMaterial? sky = null;
        var skyParts = new (Variant, Variant)[SkyColours.Length];
        if (air.Sky?.SkyMaterial is ProceduralSkyMaterial skyFrom && to.Sky?.SkyMaterial is ProceduralSkyMaterial skyTo)
        {
            sky = (ProceduralSkyMaterial)skyFrom.Duplicate();
            var own = (Sky)air.Sky.Duplicate();
            own.SkyMaterial = sky;
            air.Sky = own;
            for (int i = 0; i < SkyColours.Length; i++) skyParts[i] = (skyFrom.Get(SkyColours[i]), skyTo.Get(SkyColours[i]));
        }

        ShaderMaterial? post = null;
        var postParts = new (Variant, Variant)[BlendedPost.Length];
        if (PostOverlay?.Material is ShaderMaterial postFrom && goal.PostOverlay?.Material is ShaderMaterial postTo)
        {
            post = (ShaderMaterial)postFrom.Duplicate();
            PostOverlay.Material = post;
            for (int i = 0; i < BlendedPost.Length; i++)
                postParts[i] = (postFrom.GetShaderParameter(BlendedPost[i]), postTo.GetShaderParameter(BlendedPost[i]));
        }

        var span = new DaySpan(
            System.Array.ConvertAll(BlendedAir, part => (air.Get(part), to.Get(part))), sky, skyParts, post, postParts,
            (key.LightColor, keyTo.LightColor), (key.Quaternion, keyTo.Quaternion), (key.LightEnergy, keyTo.LightEnergy),
            (key.ShadowOpacity, keyTo.ShadowOpacity), (key.ShadowBlur, keyTo.ShadowBlur),
            (key.LightAngularDistance, keyTo.LightAngularDistance), (_authoredFogDensity, to.FogDensity));
        goal.Free();
        return span;
    }

    private static Variant Between((Variant From, Variant To) ends, float share) => ends.From.VariantType == Variant.Type.Color
        ? ends.From.AsColor().Lerp(ends.To.AsColor(), share)
        : Mathf.Lerp(ends.From.AsSingle(), ends.To.AsSingle(), share);

    private sealed record DaySpan(
        (Variant From, Variant To)[] Air, ProceduralSkyMaterial? Sky, (Variant From, Variant To)[] SkyParts,
        ShaderMaterial? Post, (Variant From, Variant To)[] PostParts, (Color From, Color To) KeyColour,
        (Quaternion From, Quaternion To) KeyTurn, (float From, float To) KeyEnergy, (float From, float To) ShadowOpacity,
        (float From, float To) ShadowBlur, (float From, float To) SunSize, (float From, float To) Fog);
}
