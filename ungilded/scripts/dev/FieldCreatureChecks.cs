using Godot;
using Ungilded.Story.Cutscene;
using Ungilded.World;

namespace Ungilded.Dev;

/// <summary>Checks on how a field creature is drawn, shared by the field spikes.</summary>
public static class FieldCreatureChecks
{
    /// <summary>The creature's last emote sat <see cref="FieldCreatureLook.EmoteLeadShare"/> of its
    /// sprite's width toward the side its head is on, on screen.</summary>
    public static (string Label, bool Ok) EmoteLead(string who, CutsceneActor actor, FieldCreatureLook look)
    {
        float width = (actor.Sprite.Texture?.GetWidth() ?? 0) * actor.SpritePixel;
        bool right = actor.HeadOnScreenRight;
        float lead = actor.Emotes.Count > 0 ? actor.Emotes[^1].Lead : 0f;
        return ($"{who}'s emote sits {lead:0.00} m toward its head ({look.EmoteLeadShare:0.00} of {width:0.00} m, head on the {(right ? "right" : "left")})",
            width > 0f && Mathf.Abs(Mathf.Abs(lead) - look.EmoteLeadShare * width) <= 0.01f && (lead > 0f) == right);
    }

    /// <summary>The creature takes the scene-lit rim at the look's strength, joins the lantern's
    /// layer, and draws the look's shadow.</summary>
    public static (string Label, bool Ok) Look(string who, CutsceneActor actor, FieldCreatureLook look)
    {
        var (alpha, width) = actor.ShadowLook;
        return ($"{who} has the field look: scene-lit rim {actor.RimLight:0.00}, lantern layer {actor.OnLayer(look.LanternLayer)}, shadow {alpha:0.00} over {width:0.00} m",
            look.RimLight > 0f && Mathf.IsEqualApprox(actor.RimLight, look.RimLight) && actor.OnLayer(look.LanternLayer)
            && Mathf.IsEqualApprox(alpha, look.ShadowAlpha));
    }
}
