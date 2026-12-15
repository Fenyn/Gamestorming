using Godot;
using Ungilded.Story.Cutscene;

namespace Ungilded.World;

/// <summary>How a creature on the field is drawn so it reads against dark stone from the follow
/// camera: no rim of its own, but a rim the scene's torches, braziers and the party's lantern give
/// it from behind or beside (lit_sprite.gdshader), the party's lantern lighting it, a ground shadow,
/// a pull toward the camera and the emote bubble over its head. Roamers and story packs share one;
/// cutscene sets and combat boards never use it.</summary>
[GlobalClass]
public partial class FieldCreatureLook : Resource
{
    /// <summary>The rim's strength: times the light that reaches the edge.</summary>
    [Export(PropertyHint.Range, "0,8,0.05")] public float RimLight { get; set; } = 2f;

    /// <summary>Metres above the feet below which the rim stays off, so the legs do not spark.</summary>
    [Export(PropertyHint.Range, "0,1,0.01")] public float RimFloorMetres { get; set; } = 0.12f;

    /// <summary>The render layer the sprite joins so the party walker's creature lantern
    /// (party_walker.tscn, its reach there) lights it. Hero sprites stay off it.</summary>
    [Export(PropertyHint.Range, "1,20,1")] public int LanternLayer { get; set; } = 4;

    /// <summary>Ground shadow width and depth as a multiple of the actor's own.</summary>
    [Export(PropertyHint.Range, "0.5,3,0.05")] public float ShadowScale { get; set; } = 1f;

    [Export(PropertyHint.Range, "0,1,0.05")] public float ShadowAlpha { get; set; } = 0.7f;

    /// <summary>Metres the sprite is drawn nearer the camera. A camera-facing billboard leans back,
    /// so a short creature one tile behind a cut wall's stub sinks behind it; this lifts it clear.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float DepthPullMetres { get; set; } = 0.5f;

    /// <summary>Share of the sprite's width the emote bubble moves toward the head.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float EmoteLeadShare { get; set; } = 0.3f;

    public void Apply(CutsceneActor actor)
    {
        actor.SetRim(RimLight, RimFloorMetres);
        actor.SetShadow(ShadowScale, ShadowAlpha);
        actor.SetDepthPull(DepthPullMetres);
        actor.SetEmoteLead(EmoteLeadShare);
        actor.SetExtraLayer(LanternLayer, true);
    }

    /// <summary>Draw <paramref name="actor"/> at <paramref name="shade"/> (1 in the lit room). The rim
    /// needs no dimming of its own: it is the light that reaches the edge.</summary>
    public void Shade(CutsceneActor actor, float shade) => actor.SetShade(shade);
}
