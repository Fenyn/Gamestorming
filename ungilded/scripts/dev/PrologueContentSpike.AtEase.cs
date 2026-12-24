using System.Linq;
using Godot;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;
using Ungilded.Story.Cutscene;

namespace Ungilded.Dev;

/// <summary>Outside combat the two heroes stand and walk with their weapons put away. A combat token keeps
/// the guard stance, and art without the clips keeps its idle and walk.</summary>
public partial class PrologueContentSpike
{
    [Export] public PackedScene? ActorScene { get; set; }

    private void CheckAtEase()
    {
        Check("at ease: the actor scene loads", ActorScene != null && TokenScene != null);
        if (ActorScene == null || TokenScene == null) return;
        foreach (var hero in new[] { PrologueCast.BuildPlayer(), PrologueCast.BuildFriend() })
        {
            var art = EnemySpriteMap.Definition(HeroSpriteMap.FolderFor(hero.Id));
            var frames = art?.Frames;
            Check($"at ease: {hero.Name}'s art loads", frames != null);
            if (frames == null) continue;
            // A hero without relaxed clips keeps the guard outside combat too.
            bool own = !art!.EaseIdleAnimation.IsEmpty;
            // Art with five sides shows the one the starting facing gives, which no camera turns here.
            string[] sides = art.EaseViews ? ["_front", "_front34", "_side", "_back34", "_back"] : [""];
            StringName Drawn(StringName clip, BillboardSpriteAnimator body) => art.EaseViews ? art.ViewClip(clip, body.DrawnView) : clip;
            var idleClip = own ? art.EaseIdleAnimation : art.IdleAnimation;
            var walkClip = own ? art.EaseMoveAnimation : art.MoveAnimation;
            var gaits = art.EaseRunAnimation.IsEmpty ? new[] { idleClip, walkClip } : new[] { idleClip, walkClip, art.EaseRunAnimation };
            Check($"at ease: {hero.Name}'s clips outside combat loop ({idleClip}, {walkClip})",
                gaits.SelectMany(c => sides.Select(side => art.ViewClip(c, side))).All(c => frames.HasAnimation(c) && frames.GetAnimationLoop(c)));

            var actor = CutsceneActor.Spawn(ActorScene, hero.Id, art);
            AddChild(actor);
            actor.Sprite.SetProcess(false);
            bool stands = actor.Sprite.Texture == frames.GetFrameTexture(Drawn(idleClip, actor.Sprite), 0);
            actor.Sprite.SetMoving(true);
            Check($"at ease: {hero.Name} on the field stands and walks with them",
                stands && actor.Sprite.Texture == frames.GetFrameTexture(Drawn(walkClip, actor.Sprite), 0));
            actor.QueueFree();

            var token = UnitVisual3D.Spawn(TokenScene, hero);
            AddChild(token);
            var sprite = token.GetNode<BillboardSpriteAnimator>("%Sprite");
            sprite.SetProcess(false);
            bool guards = sprite.Texture == frames.GetFrameTexture(art.IdleAnimation, 0);
            sprite.SetMoving(true);
            Check($"at ease: {hero.Name} in a fight keeps the guard stance",
                guards && sprite.Texture == frames.GetFrameTexture(art.MoveAnimation, 0));
            token.QueueFree();
        }

        var plain = new EnemySpriteDefinition { Frames = ClipFrames("rest", "walk", "attack", "ease"), IdleAnimation = "rest",
            MoveAnimation = "walk", AttackAnimation = "attack" };
        var eased = (EnemySpriteDefinition)plain.Duplicate();
        eased.EaseIdleAnimation = "ease";
        var body = new BillboardSpriteAnimator { AtEase = true };
        AddChild(body);
        body.SetProcess(false);
        bool Shows(string clip, int frame) => body.Texture == plain.Frames!.GetFrameTexture(clip, frame);
        body.ConfigureEnemy(plain);
        Check("at ease: art without the clips keeps its idle", Shows("rest", 0));
        body.ConfigureEnemy(eased);
        bool idle = Shows("ease", 0);
        body.SetMoving(true);
        Check("at ease: art with only the idle walks with its own walk", idle && Shows("walk", 0));
        body.SetMoving(false);
        body.PlayAttack(out _);
        body.AtEase = false;
        bool uncut = Shows("attack", 0);
        body._Process(0.31);
        Check("at ease: a change of stance waits for the strike to end", uncut && Shows("rest", 0));
        body.AtEase = true;
        Check("at ease: a standing body changes stance at once", Shows("ease", 0));
        body.QueueFree();
    }
}
