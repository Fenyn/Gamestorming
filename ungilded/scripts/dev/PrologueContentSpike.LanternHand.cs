using System.Linq;
using Godot;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;

namespace Ungilded.Dev;

/// <summary>The hand lantern follows the free hand of the drawn frame when the art places it, and hangs from
/// the lantern's own fixed pixel when it does not.</summary>
public partial class PrologueContentSpike
{
    [Export] public PackedScene? LanternScene { get; set; }

    private void CheckLanternHand()
    {
        string folder = HeroSpriteMap.FolderFor(PrologueCast.FriendId);
        var shipped = HeroSpriteMap.IsAuthored(folder) ? EnemySpriteMap.Definition(folder) : null;
        Check("lantern hand: the lantern scene and the Friend's sprite load", LanternScene != null && shipped?.Frames != null);
        if (LanternScene == null || shipped?.Frames is not { } frames) return;
        foreach (var (clip, hands) in shipped.HandPixels)
            Check($"lantern hand: the Friend's {clip} places the hand in every frame ({hands.Length})",
                frames.HasAnimation(clip) && hands.Length == frames.GetFrameCount(clip));

        var turned = new[] { shipped.EaseIdleAnimation, shipped.EaseMoveAnimation, shipped.EaseRunAnimation }
            .SelectMany(c => new[] { "_front34", "_side", "_back34" }.Select(side => shipped.ViewClip(c, side))).ToArray();
        Check("lantern hand: the Friend's turned relaxed clips hold it on the far side, every other clip does not",
            turned.All(c => shipped.HandBehindAnimations.Contains(c) && shipped.HandPixels.ContainsKey(c)) && shipped.HandBehindAnimations.Count == turned.Length);

        var walk = shipped.MoveAnimation;
        int count = frames.GetFrameCount(walk);
        var fixedHand = (EnemySpriteDefinition)shipped.Duplicate();
        fixedHand.HandPixels = new();
        var movingHand = (EnemySpriteDefinition)shipped.Duplicate();
        var path = Enumerable.Range(0, count).Select(i => new Vector2(10 + 2 * i, 40 + i % 3)).ToArray();
        movingHand.HandPixels = new() { [walk] = path };

        var body = new BillboardSpriteAnimator();
        AddChild(body);
        var lantern = LanternScene.Instantiate<HandLantern>();
        body.AddChild(lantern);
        body.SetProcess(false);
        lantern.SetProcess(false);
        body.ConfigureEnemy(fixedHand);
        lantern.Bind(body, PrologueCast.FriendId);
        var hook = lantern.HandPixels.TryGetValue(PrologueCast.FriendId, out var own) ? own : lantern.HookPixel;

        Check("lantern hand: art without hand pixels keeps the fixed hook through the walk",
            WalkHooks(body, lantern, frames, walk).All(h => h == hook));
        body.ConfigureEnemy(movingHand);
        lantern._Process(0);
        Check($"lantern hand: a clip without hand pixels keeps the fixed hook ({HookOf(body, lantern)})", HookOf(body, lantern) == hook);
        var hooks = WalkHooks(body, lantern, frames, walk);
        Check($"lantern hand: the lantern hangs from the hand in each walk frame ({string.Join(" ", hooks)})",
            hooks.SequenceEqual(path.Select(p => (Vector2I)p)));
        body.FlipH = true;
        lantern._Process(0);
        int width = body.Texture.GetWidth();
        var last = (Vector2I)path[^1];
        Check("lantern hand: a flipped body mirrors the hand", HookOf(body, lantern) == new Vector2I(width - 1 - last.X, last.Y));

        var farHand = (EnemySpriteDefinition)movingHand.Duplicate();
        farHand.HandBehindAnimations = new() { walk };
        body.ConfigureEnemy(farHand);
        lantern._Process(0);
        float idleDepth = DepthOf(lantern), torchIdle = DepthOf(lantern.Torch);
        body.PlayEnemyAnimation(walk);
        lantern._Process(0);
        float walkDepth = DepthOf(lantern), torchWalk = DepthOf(lantern.Torch);
        body.PlayEnemyAnimation(farHand.IdleAnimation);
        lantern._Process(0);
        Check($"lantern hand: a far hand carries the light behind the body ({idleDepth} then {walkDepth}, torch {torchIdle} then {torchWalk}) and a near one in front",
            idleDepth > 0 && walkDepth < 0 && torchIdle > 0 && torchWalk < 0 && DepthOf(lantern) == idleDepth);
        body.QueueFree();
    }

    /// <summary>Metres the sprite's material draws it toward the camera from the body.</summary>
    private static float DepthOf(Sprite3D sprite) => sprite.MaterialOverride is ShaderMaterial m ? m.GetShaderParameter("toward_camera").AsSingle() : 0f;

    /// <summary>Plays the walk one frame at a time and reads the pixel the lantern hangs from in each.</summary>
    private static Vector2I[] WalkHooks(BillboardSpriteAnimator body, HandLantern lantern, SpriteFrames frames, StringName walk)
    {
        body.PlayEnemyAnimation(walk);
        body.FlipH = false;
        var hooks = new Vector2I[frames.GetFrameCount(walk)];
        for (int i = 0; i < hooks.Length; i++)
        {
            lantern._Process(0);
            hooks[i] = HookOf(body, lantern);
            if (i + 1 < hooks.Length) body._Process(frames.GetFrameDuration(walk, i) / frames.GetAnimationSpeed(walk) + 1e-6);
        }
        return hooks;
    }

    /// <summary>The body pixel, from the top left, at the middle of the lantern's top edge.</summary>
    private static Vector2I HookOf(Sprite3D body, Sprite3D lantern) => new(
        Mathf.RoundToInt(lantern.Offset.X - body.Offset.X + body.Texture.GetWidth() * 0.5f - 0.5f),
        Mathf.RoundToInt(body.Texture.GetHeight() * 0.5f + body.Offset.Y - lantern.Offset.Y - lantern.Texture.GetHeight() * 0.5f));
}
