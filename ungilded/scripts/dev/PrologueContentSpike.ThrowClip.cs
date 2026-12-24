using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Core;
using PF2e.Data;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;
using Ungilded.Fx;
using Ungilded.Terrain;

namespace Ungilded.Dev;

/// <summary>A thrown flask plays the authored throw and leaves from the drawn hand. Art without a throw plays the
/// attack, and its flask leaves from a set height.</summary>
public partial class PrologueContentSpike
{
    private static readonly Vector2I ReleasePixel = new(6, 2);

    private async Task CheckThrowClip()
    {
        Check("throw clip: the unit token scene loads", TokenScene != null);
        if (TokenScene == null) return;
        var plain = new EnemySpriteDefinition { Frames = ClipFrames("rest", "walk", "attack", "hurt", "throw"), IdleAnimation = "rest",
            MoveAnimation = "walk", AttackAnimation = "attack", AttackImpactFrame = 0, HurtAnimation = "hurt" };
        var throws = (EnemySpriteDefinition)plain.Duplicate();
        throws.ThrowAnimation = "throw";
        throws.ThrowReleaseFrame = 1;
        throws.ThrowReleasePixel = ReleasePixel;
        var frames = throws.Frames!;

        var layer = new Node3D { Position = new Vector3(3f, 1f, -2f) };
        AddChild(layer);
        var camera = new Camera3D { Position = new Vector3(4f, 6f, 5f), RotationDegrees = new Vector3(-40f, 30f, 0f) };
        layer.AddChild(camera);
        camera.MakeCurrent();
        ICharacter friend = PrologueCast.BuildFriend(), player = PrologueCast.BuildPlayer();
        var thrower = UnitVisual3D.Spawn(TokenScene, friend);
        var target = UnitVisual3D.Spawn(TokenScene, player);
        target.Position = new Vector3(3f, 0f, 0f);
        layer.AddChild(thrower);
        layer.AddChild(target);
        var sprite = thrower.GetNode<BillboardSpriteAnimator>("%Sprite");
        sprite.SetProcess(false);
        bool Shows(string clip, int frame) => sprite.Texture == frames.GetFrameTexture(clip, frame);

        sprite.ConfigureEnemy(plain);
        Check("throw clip: art without one plays the attack and places no hand",
            thrower.PlayThrow(out float swing) && swing == 0f && Shows("attack", 0) && thrower.ThrowReleasePoint == null);

        sprite.ConfigureEnemy(throws);
        Check("throw clip: a throw shows its first frame and waits for the release frame",
            thrower.PlayThrow(out float release) && Shows("throw", 0) && Mathf.IsEqualApprox(release, 0.1f));
        sprite._Process(release + 0.001);
        Check("throw clip: the release frame shows when the wait ends", Shows("throw", 1));
        sprite._Process(0.2);
        Check("throw clip: the body goes back to rest", Shows("rest", 0));
        thrower.PlayAttack(out _);
        Check("throw clip: a strike still plays the attack", Shows("attack", 0));

        foreach (bool flip in new[] { false, true })
        {
            sprite.ConfigureEnemy(throws);
            sprite.FlipH = flip;
            // The pixel's own place on screen, from the sprite's middle: right and up in the camera's plane.
            var offCentre = camera.GlobalBasis.Inverse() * ((thrower.ThrowReleasePoint ?? Vector3.Zero) - sprite.GlobalPosition);
            var expected = new Vector3((flip ? -2.5f : 2.5f) * sprite.PixelSize, 1.5f * sprite.PixelSize, 0f);
            Check($"throw clip: the flask leaves the drawn hand{(flip ? ", mirrored on a flipped body" : "")} ({offCentre})", offCentre.IsEqualApprox(expected));
        }

        var presenter = new GodotPresenter3D(layer, TerrainHeightMap.Flat);
        presenter.RegisterUnit(friend, thrower);
        presenter.RegisterUnit(player, target);
        // The flask frees itself as it lands, so both points are read as it appears.
        Vector3? start = null, hand = null;
        float forward = 0f;
        string clip = "";
        void Watch(Node node)
        {
            if (node is not FlaskThrow seen) return;
            start = layer.ToGlobal(seen.Start);
            forward = new Vector2(seen.Start.X - seen.Position.X, seen.Start.Z - seen.Position.Z).Length();
            hand = thrower.ThrowReleasePoint;
            clip = Clip(frames, sprite.Texture);
        }
        GetTree().NodeAdded += Watch;
        sprite.SetProcess(true);
        var shape = new LobShape(1f, 0.1f, 0.3f);
        await presenter.Lob(friend, player, shape);
        Check($"throw clip: a lobbed flask starts at the drawn hand of the throw ({clip})",
            clip == "throw" && start is { } left && hand is { } drawn && left.IsEqualApprox(drawn));

        BattleEvent Strike(bool bomb)
        {
            var strike = new BattleEvent { Type = BattleEventType.AttackRolled, Source = friend, Target = player, Degree = DegreeOfSuccess.Success };
            if (bomb) strike.Set(BombEventKeys.Thrown, true);
            return strike;
        }
        start = hand = null;
        clip = "";
        sprite.ConfigureEnemy(throws);
        await presenter.Present(Strike(bomb: true));
        Check($"throw clip: a bomb's attack plays the throw and its flask starts at the hand ({clip})",
            clip == "throw" && start is { } bombStart && hand is { } bombHand && bombStart.IsEqualApprox(bombHand));
        start = null;
        sprite.ConfigureEnemy(throws);
        var stab = presenter.Present(Strike(bomb: false));
        string stabClip = Clip(frames, sprite.Texture);
        await stab;
        Check($"throw clip: a dagger's attack plays the attack and throws nothing ({stabClip})", stabClip == "attack" && start == null);

        sprite.ConfigureEnemy(plain);
        start = null;
        await presenter.Lob(friend, player, shape);
        Check("throw clip: without a throw the flask starts in front of the body, toward the target",
            start != null && Mathf.IsEqualApprox(forward, shape.HandForwardMetres, 0.001f));
        GetTree().NodeAdded -= Watch;
        presenter.ClearUnits();
        layer.QueueFree();
    }

    /// <summary>The clip a drawn texture belongs to.</summary>
    private static string Clip(SpriteFrames frames, Texture2D drawn) => frames.GetAnimationNames()
        .FirstOrDefault(c => Enumerable.Range(0, frames.GetFrameCount(c)).Any(i => frames.GetFrameTexture(c, i) == drawn)) ?? "";
}
