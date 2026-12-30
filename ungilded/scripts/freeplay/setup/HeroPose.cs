using Godot;
using Ungilded.Content;
using Ungilded.Data;

namespace Ungilded.Freeplay.Setup;

/// <summary>A hero's idle sprite and the colored ground behind it, for the banners of the setup and of the packs.</summary>
public static class HeroPose
{
    private const string FrontView = "_front";

    /// <param name="armed">Stand ready with the weapon, seen from the side.</param>
    /// <param name="outfit">The player's own hero without armor. Everywhere else on a banner they wear it, also at the homestead.</param>
    public static void Show(AnimatedSprite2D body, string heroId, bool armed = false, bool outfit = false)
    {
        string folder = heroId != OwnHero.Id ? HeroSpriteMap.FolderFor(heroId) : outfit ? OwnHeroArt.FarmFolder : OwnHeroArt.Folder;
        if (EnemySpriteMap.Definition(folder) is not { Frames: { } frames } art) { body.Visible = false; return; }
        StringName front = art.ViewClip(art.EaseIdleAnimation, FrontView);
        StringName clip = !armed && frames.HasAnimation(front) ? front : art.IdleAnimation;
        body.Visible = true;
        if (body.SpriteFrames == frames && body.Animation == clip) return;
        body.SpriteFrames = frames;
        var size = frames.GetFrameTexture(clip, 0).GetSize();
        float middle = clip != front ? Middle(frames.GetFrameTexture(clip, 0)) : art.GroundAnchorX < 0 ? size.X / 2 : art.GroundAnchorX;
        body.Offset = new Vector2(-middle, art.FootMarginPixels - size.Y);
        body.Play(clip);
    }

    /// <summary>The middle of the drawn part, so a weapon held out to one side stays on the banner.</summary>
    private static float Middle(Texture2D picture)
    {
        using var image = picture.GetImage();
        var drawn = image.GetUsedRect();
        return drawn.Position.X + drawn.Size.X / 2f;
    }

    /// <param name="fadeEnd">How far down the tint is gone, 0 to 1.</param>
    public static GradientTexture2D Backdrop(Color tint, Color foot, float fadeEnd) => new()
    {
        Gradient = new Gradient { Offsets = [0f, fadeEnd], Colors = [tint, foot] }, FillFrom = Vector2.Zero, FillTo = Vector2.Down,
        Width = 4, Height = 256,
    };
}
