using System.Linq;
using Godot;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;

namespace Ungilded.Dev;

/// <summary>A hit plays the authored hurt clip once and returns to the clip the unit's movement asks for. Art
/// without a hurt clip shakes.</summary>
public partial class PrologueContentSpike
{
    private static readonly float[] HurtHolds = { 1f, 2f };

    [Export] public PackedScene? TokenScene { get; set; }

    private void CheckHurtClip()
    {
        Check("hurt clip: the unit token scene loads", TokenScene != null);
        if (TokenScene == null) return;
        var plain = new EnemySpriteDefinition { Frames = ClipFrames("rest", "walk", "attack", "hurt"), IdleAnimation = "rest", MoveAnimation = "walk", AttackAnimation = "attack" };
        var hurt = (EnemySpriteDefinition)plain.Duplicate();
        hurt.HurtAnimation = "hurt";
        var frames = hurt.Frames!;
        var token = UnitVisual3D.Spawn(TokenScene, PrologueCast.BuildPlayer());
        AddChild(token);
        var sprite = token.GetNode<BillboardSpriteAnimator>("%Sprite");
        sprite.SetProcess(false);
        bool Shows(string clip, int frame) => sprite.Texture == frames.GetFrameTexture(clip, frame);

        sprite.ConfigureEnemy(plain);
        Check("hurt clip: art without one shakes and keeps its pose", TweensStarted(token.PlayHurt) == 1 && Shows("rest", 0));

        sprite.ConfigureEnemy(hurt);
        Check("hurt clip: a hit shows its first frame at once, with no shake", TweensStarted(token.PlayHurt) == 0 && Shows("hurt", 0));
        sprite.SetMoving(true);
        sprite._Process(0.11);
        Check("hurt clip: a move that starts mid-clip does not cut it", Shows("hurt", 1));
        token.PlayHurt();
        Check("hurt clip: a second hit restarts it", Shows("hurt", 0));
        sprite._Process(0.29);
        Check("hurt clip: the last frame holds to the end of the clip", Shows("hurt", 1));
        sprite._Process(0.02);
        Check("hurt clip: a moving unit goes back to its walk", Shows("walk", 0));
        sprite.SetMoving(false);

        token.ApplyPace(2f);
        token.PlayHurt();
        sprite._Process(0.59);
        bool held = Shows("hurt", 1);
        sprite._Process(0.02);
        Check("hurt clip: a slower combat pace stretches it, and a still unit goes back to rest", held && Shows("rest", 0));

        token.PlayHurt();
        sprite.PlayAttack(out _);
        sprite._Process(0.11);
        Check("hurt clip: a strike takes over at its own speed", Shows("attack", 1));
        sprite.Frozen = true;
        Check("hurt clip: a frozen body keeps its pose", !sprite.PlayHurt() && Shows("attack", 1));
        token.QueueFree();
    }

    private int TweensStarted(System.Action act)
    {
        var before = GetTree().GetProcessedTweens();
        act();
        return GetTree().GetProcessedTweens().Count(t => !before.Contains(t));
    }

    /// <summary>One texture per frame, so a check can tell which frame is drawn. Ten units of hold a second.</summary>
    private static SpriteFrames ClipFrames(params string[] clips)
    {
        var frames = new SpriteFrames();
        foreach (string clip in clips)
        {
            frames.AddAnimation(clip);
            frames.SetAnimationSpeed(clip, 10);
            frames.SetAnimationLoop(clip, clip is "rest" or "walk");
            using var image = Image.CreateEmpty(8, 8, false, Image.Format.Rgba8);
            image.Fill(Colors.White);
            foreach (float hold in HurtHolds) frames.AddFrame(clip, ImageTexture.CreateFromImage(image), hold);
        }
        return frames;
    }
}
