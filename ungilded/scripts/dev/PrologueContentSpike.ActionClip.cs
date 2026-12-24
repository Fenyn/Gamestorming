using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using PF2e.Data;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;

namespace Ungilded.Dev;

/// <summary>A named Strike or ability plays its own clip, any other one the attack, and every installed clip can play.</summary>
public partial class PrologueContentSpike
{
    [Export] public EnemySpriteDefinition[] SpecialArt { get; set; } = System.Array.Empty<EnemySpriteDefinition>();

    /// <summary>A grab leads into the held pose, which outlasts hits and Strikes until the hold ends.</summary>
    private void CheckHeldPose()
    {
        var definition = new EnemySpriteDefinition { Frames = ClipFrames("rest", "attack", "hurt", "hold", "held", "squeeze", "release", "walk"), IdleAnimation = "rest", MoveAnimation = "walk", AttackAnimation = "attack", HurtAnimation = "hurt", HeldAnimation = "held", ReleaseAnimation = "release" };
        definition.Frames!.SetAnimationLoop("held", true);
        definition.ActionClips.Add(new() { Keys = { "grab" }, Animation = "hold" });
        definition.ActionClips.Add(new() { Keys = { "constrict", "held/jaws" }, Animation = "squeeze" });
        var token = UnitVisual3D.Spawn(TokenScene!, PrologueCast.BuildPlayer());
        AddChild(token);
        var sprite = token.GetNode<BillboardSpriteAnimator>("%Sprite");
        sprite.SetProcess(false);
        sprite.ConfigureEnemy(definition);
        string Clip()
        {
            foreach (string clip in definition.Frames!.GetAnimationNames())
                for (int i = 0; i < 2; i++) if (sprite.Texture == definition.Frames.GetFrameTexture(clip, i)) return clip;
            return "";
        }
        void Finish() => sprite._Process(0.31);

        token.PlayAbility("grab", out _); Finish();
        for (int i = 0; i < 12; i++) sprite._Process(0.25);
        Check("held pose: a grab stays closed until its result is shown", Clip() == "held");
        token.GrabResolved(); sprite._Process(0.29); sprite._Process(0.02);
        Check("held pose: a grab that fails lets go", Clip() == "release"); Finish();
        Check("held pose: and the body rests", Clip() == "rest");

        token.PlayAbility("grab", out _); sprite.SetHolding(true); Finish();
        Check("held pose: a grab that holds ends in it", Clip() == "held");
        for (int i = 0; i < 40; i++) sprite._Process(0.25);
        Check("held pose: it is still there ten seconds later", Clip() == "held");
        Check("held pose: a hit shakes the body and keeps the grip", TweensStarted(token.PlayHurt) == 1 && Clip() == "held");
        token.SetMoving(true, "haul-away"); sprite._Process(0.1);
        Check("held pose: a creature that drags someone keeps its grip on the way", Clip() == "held");
        token.SetMoving(false); sprite._Process(0.1);
        Check("held pose: and when it stops", Clip() == "held");
        token.SetMoving(true); sprite._Process(0.1);
        Check("held pose: a Stride of its own opens it", Clip() != "held");
        token.SetMoving(false); sprite._Process(0.1);
        Check("held pose: someone still held after it is in the grip again", Clip() == "held");
        token.PlayStrike("Jaws", false, out _);
        bool squeezed = Clip() == "squeeze"; Finish();
        Check("held pose: a Strike squeezes and goes back to it", squeezed && Clip() == "held");
        token.PlayAbility("grab", out _);
        bool tightened = Clip() == "squeeze"; Finish();
        Check("held pose: Grab on someone already held tightens the grip", tightened && Clip() == "held");
        token.PlayStrike("Stinger", false, out _); Finish();
        Check("held pose: a Strike with no held clip goes back to it too", Clip() == "held");
        token.PlayStrike("Stinger", false, out _); sprite.SetHolding(false);
        bool waits = Clip() == "attack"; Finish();
        Check("held pose: a hold that ends in a Strike lets go after it", waits && Clip() == "release"); Finish();
        Check("held pose: the next Strike is the normal one", token.PlayStrike("Jaws", false, out _) && Clip() == "attack"); Finish();
        sprite.SetHolding(true);
        bool grabs = Clip() == "hold"; Finish();
        Check("held pose: a hold that starts at rest grabs first", grabs && Clip() == "held");
        sprite.SetHolding(false); Finish();
        token.PlayStrike("Jaws", false, out _); sprite.SetHolding(true);
        Check("held pose: a Strike that takes hold goes into it", Clip() == "held");
        sprite.SetMoving(true); sprite.SetHolding(false);
        Check("held pose: a creature that moves off walks", Clip() == "walk");
        token.QueueFree();
    }

    private void CheckAbilityMove()
    {
        var definition = new EnemySpriteDefinition { Frames = ClipFrames("rest", "attack", "crouch", "leap", "land"), IdleAnimation = "rest", AttackAnimation = "attack" };
        definition.ActionClips.Add(new() { Keys = { "pounce" }, Animation = "crouch" });
        definition.ActionClips.Add(new() { Keys = { "move/pounce" }, Animation = "leap" });
        definition.ActionClips.Add(new() { Keys = { "strike/pounce" }, Animation = "land" });
        var token = UnitVisual3D.Spawn(TokenScene!, PrologueCast.BuildPlayer());
        AddChild(token);
        var sprite = token.GetNode<BillboardSpriteAnimator>("%Sprite");
        sprite.SetProcess(false);
        sprite.ConfigureEnemy(definition);
        bool Shows(string clip) => Enumerable.Range(0, definition.Frames!.GetFrameCount(clip)).Any(i => sprite.Texture == definition.Frames.GetFrameTexture(clip, i));

        token.PlayAbility("pounce", out _); token.SetMoving(true, "pounce");
        Check("ability move: the leap takes over from the crouch", Shows("leap"));
        for (int i = 0; i < 20; i++) sprite._Process(0.1);
        Check("ability move: it lasts as long as the move", Shows("leap"));
        token.SetMoving(false, "pounce"); sprite._Process(0.05);
        Check("ability move: no rest pose between the leap and the Strike", Shows("leap"));
        Check("ability move: the Strike plays the landing", token.PlayStrike("Jaws", false, out _, "pounce") && Shows("land"));
        for (int i = 0; i < 20; i++) sprite._Process(0.1);
        Check("ability move: the body rests after it", Shows("rest"));
        token.SetMoving(true, "pounce"); token.SetMoving(false);
        for (int i = 0; i < 10; i++) sprite._Process(0.1);
        Check("ability move: a leap with no Strike comes to rest", Shows("rest"));
        token.SetMoving(true, "pounce"); token.SetMoving(false); token.SetMoving(true);
        Check("ability move: a Stride after it does not leap", !Shows("leap"));
        token.SetMoving(false);
        Check("ability move: a Strike on its own is the normal one", token.PlayStrike("Jaws", false, out _) && Shows("attack"));
        token.QueueFree();
    }

    private void CheckActionClips()
    {
        var bite = new PackedScene();
        var definition = new EnemySpriteDefinition { Frames = ClipFrames("rest", "attack", "tail", "hold", "spear", "swing"), IdleAnimation = "rest", AttackAnimation = "attack", AttackEffect = bite };
        definition.ActionClips.Add(new() { Keys = { "tail-lash" }, Animation = "tail", ImpactFrame = 1 });
        definition.ActionClips.Add(new() { Keys = { "grab", "constrict" }, Animation = "hold" });
        definition.ActionClips.Add(new() { Keys = { "ranged/spear" }, Animation = "spear" });
        definition.ActionClips.Add(new() { Keys = { "strike/wide-swing" }, Animation = "swing", ImpactFrame = 1, OneSwing = true });
        definition.ActionClips.Add(new() { Keys = { "strike/flurry" }, Animation = "tail" });
        definition.ActionClips.Add(new() { Keys = { "strike/flurry/2" }, Animation = "spear" });
        definition.ActionClips.Add(new() { Keys = { "broken" }, Animation = "not_drawn" });
        var token = UnitVisual3D.Spawn(TokenScene!, PrologueCast.BuildPlayer());
        AddChild(token);
        var sprite = token.GetNode<BillboardSpriteAnimator>("%Sprite");
        sprite.SetProcess(false);
        sprite.ConfigureEnemy(definition);
        bool Shows(string clip) => sprite.Texture == definition.Frames!.GetFrameTexture(clip, 0);

        Check("action clip: a Strike finds its clip by name and reports its contact time",
            token.PlayStrike("Tail Lash", false, out float delay) && Shows("tail") && Mathf.IsEqualApprox(delay, 0.1f));
        Check("action clip: a clip with no mark of its own shows none", token.AttackEffect == null);
        Check("action clip: a Strike without one plays the attack and its mark", token.PlayStrike("Jaws", false, out _) && Shows("attack") && token.AttackEffect == bite);
        Check("action clip: a thrown spear plays the ranged clip", token.PlayStrike("Spear", true, out _) && Shows("spear"));
        Check("action clip: a spear thrust does not", token.PlayStrike("Spear", false, out _) && Shows("attack"));
        Check("action clip: a clip with no frames falls back to the attack", token.PlayStrike("Broken", false, out _) && Shows("attack"));
        Check("action clip: one clip serves two abilities", token.PlayAbility("grab", out _) && Shows("hold") && token.PlayAbility("constrict", out _) && Shows("hold"));
        sprite._Process(0.31);
        Check("action clip: the body rests after it", Shows("rest"));
        bool Swing(out float gate) => token.PlayStrike("Greatclub", false, out gate, "wide-swing");
        Check("action clip: one swing starts for the first foe", Swing(out delay) && Shows("swing") && Mathf.IsEqualApprox(delay, 0.1f));
        sprite._Process(0.31);
        Check("action clip: the second foe gets no swing of his own", Swing(out delay) && delay == 0 && Shows("rest"));
        token.PlayAbility("wide-swing", out _);
        Check("action clip: the next use swings again", Swing(out delay) && Shows("swing") && delay > 0);
        sprite._Process(0.31);
        bool Blow(string clip) => token.PlayStrike("Claw", false, out _, "flurry") && Shows(clip);
        token.PlayAbility("flurry", out _);
        Check("action clip: each Strike of a flurry has its own clip, or the common one", Blow("tail") && Blow("spear") && Blow("tail"));
        token.PlayAbility("flurry", out _);
        Check("action clip: the next flurry starts with its first blow", Blow("tail"));
        sprite._Process(0.31);
        Check("action clip: an ability without one leaves the body alone", !token.PlayAbility("escape", out _) && Shows("rest"));
        token.QueueFree();

        CheckHeldPose();
        CheckAbilityMove();
        var evt = new BattleEvent().WithStrike(new StrikeContext { StrikeName = "Acid Spit", IsMelee = false });
        Check("action clip: the event names its Strike", evt.Get<string>(BattleEventKeys.Strike) == "Acid Spit" && evt.Get(BattleEventKeys.RangedStrike, false));

        Check("action clip: the finished art is listed", SpecialArt.Length > 0);
        // The first creatures have no normal pages for their idle, so their clips have none either.
        static bool Lit(Texture2D texture) => ResourceLoader.Exists(texture.ResourcePath.Replace(".png", "_n.png"));
        foreach (var art in SpecialArt)
        {
            string name = art.ResourcePath.GetBaseDir().GetFile();
            var rest = art.Frames!.GetFrameTexture(art.IdleAnimation, 0);
            var bad = new List<string>();
            foreach (var clip in art.ActionClips)
            {
                if (clip.Keys.Count == 0 || clip.Keys.Any(k => k.Split('/').Any(part => CreatureSlug.Normalize(part) != part))) bad.Add($"{clip.Animation}: keys");
                if (!art.Frames.HasAnimation(clip.Animation) || (art.Frames.GetAnimationLoop(clip.Animation) && !clip.Keys.All(k => k.StartsWith(EnemyActionClip.MovePrefix)))
                    || clip.ImpactFrame >= art.Frames.GetFrameCount(clip.Animation)) { bad.Add($"{clip.Animation}: frames"); continue; }
                for (int i = 0; i < art.Frames.GetFrameCount(clip.Animation); i++)
                {
                    var texture = art.Frames.GetFrameTexture(clip.Animation, i);
                    if (texture == null || Lit(texture) != Lit(rest!)) bad.Add($"{clip.Animation} {i + 1}: page");
                }
            }
            Check($"action clip: {name} can play every clip it lists ({string.Join(", ", bad)})", rest != null && art.ActionClips.Count > 0 && bad.Count == 0);
        }
    }
}
