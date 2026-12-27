using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Content;
using Ungilded.Data;

namespace Ungilded.World;

/// <summary>
/// The scene after a fight the boys lose to the undead (<see cref="WaveFight"/>): one bites the Friend, and soldiers cut them all down.
/// Everyone starts where the fight left them and gets to their place in sight, so its first steps are written as it opens, from
/// <see cref="WaveFightEnd"/>. The steps after them have their marks set round a Friend on <see cref="WrittenFor"/> and move with him.
/// Coordinates are the map's own metres, x east and z south.
/// </summary>
public partial class OverrunScene : MapScene
{
    [Export] public SceneStep BiteStep { get; set; } = null!;
    [Export] public SceneStep RescueStep { get; set; } = null!;

    /// <summary>Undead of the map that take the places of those the fight left standing, and the one with one arm.</summary>
    [Export] public FieldFigure[] Pool { get; set; } = System.Array.Empty<FieldFigure>();
    [Export] public FieldFigure? OneArmed { get; set; }

    /// <summary>The picture of an undead with its teeth in the Friend's arm. Null plays the bite with their own sprites.</summary>
    [Export] public FieldFigure? Pair { get; set; }

    /// <summary>The creature whose sprite the undead in <see cref="Pair"/> wears. One with another body bites with its own sprite instead.
    /// Empty: the picture fits every one with both arms.</summary>
    [Export] public string PairBody { get; set; } = "";

    /// <summary>Where the undead and the Friend stand as that picture starts, and where he falls after it: metres from its middle
    /// towards the Friend.</summary>
    [Export] public float PairBiterAt { get; set; } = -0.36f;
    [Export] public float PairFriendAt { get; set; } = 0.54f;
    [Export] public float PairFallAt { get; set; } = 1.44f;

    /// <summary>Its clips: the undead catches the arm and bites, chews on (a loop), the Friend tears loose, and the undead gets up alone.</summary>
    [Export] public StringName PairLunge { get; set; } = "lunge";
    [Export] public StringName PairGnaw { get; set; } = "gnaw";
    [Export] public StringName PairTear { get; set; } = "tear";
    [Export] public StringName PairRise { get; set; } = "rise";

    /// <summary>Two more, with the undead alone in the picture: it steps up to the Friend on the ground and bends over him, and it hangs over him
    /// (a loop) until a soldier cuts it down. Then where it stands, metres from the middle towards the Friend.</summary>
    [Export] public StringName PairStoop { get; set; } = "stoop";
    [Export] public StringName PairLoom { get; set; } = "loom";
    [Export] public float PairLoomAt { get; set; } = 0.6f;

    /// <summary>Seconds into the first clip at which the teeth meet, times the second one plays, and seconds into the third at which he is loose.</summary>
    [Export] public float PairSnapAt { get; set; } = 0.74f;
    [Export] public int PairGnaws { get; set; } = 1;
    [Export] public float PairLooseAt { get; set; } = 0.11f;

    /// <summary>One clip of the whole bite, with both of them in it, from the undead one step away to the Friend on the ground with it bent over
    /// him. <see cref="PairLoom"/> goes on from there. Without it the clips above play one after the other.</summary>
    [Export] public StringName PairRun { get; set; } = "bite_run";
    public bool HasRun => Pair?.Definition?.Frames?.HasAnimation(PairRun) == true;

    /// <summary>Where the undead and the Friend stand in its first picture, and where they are in its last, and the middle of
    /// <see cref="PairLoom"/> after it: metres from its middle towards the Friend.</summary>
    [Export] public float RunBiterAt { get; set; } = -0.36f;
    [Export] public float RunFriendAt { get; set; } = 0.52f;
    [Export] public float RunLoomAt { get; set; } = 1.32f;
    [Export] public float RunLoomMiddle { get; set; } = 0.72f;
    [Export] public float RunFallAt { get; set; } = 2.16f;

    /// <summary>Seconds into it: the hand closes on the arm, the teeth meet, the arm is free, his first knee is down, he lies, and his hand lets
    /// the lantern go, on the last picture with a hand point.</summary>
    [Export] public float RunGripsAt { get; set; } = 0.37f;
    [Export] public float RunBitesAt { get; set; } = 0.7f;
    [Export] public float RunFreeAt { get; set; } = 1.7f;
    [Export] public float RunKneelsAt { get; set; } = 2.37f;
    [Export] public float RunLiesAt { get; set; } = 2.73f;
    [Export] public float RunOpensAt { get; set; } = 2.15f;

    /// <summary>Metres the lantern rolls on from below his hand in that picture.</summary>
    [Export] public float RunLanternRolls { get; set; } = 0.9f;

    /// <summary>Seconds that roll takes from its landing.</summary>
    [Export] public float RunLanternSeconds { get; set; } = 0.7f;

    /// <summary>Where the soldier stands who cuts down the undead over the Friend: metres from it to her side, and behind it as the camera sees it. She is
    /// then behind his back, with his head and the lantern to one side of her.</summary>
    [Export] public Vector2 BentMark { get; set; } = new(0.55f, 0.8f);

    /// <summary>Clips the scene uses where the art has them: the undead on the spot, as it strikes and as it comes to a stand out of its walk
    /// (from its picture in <see cref="RestPictures"/>), and the Player going down.</summary>
    public static readonly StringName Sways = "stand", Strikes = "strike", Stops = "stop", Falls = "fall";

    /// <summary>Seconds into the undead's strike at which it lands.</summary>
    [Export] public float StrikeLandsAt { get; set; } = 0.44f;

    /// <summary>The picture (from 0) of that strike in which a fight that ends on the bite stops.</summary>
    [Export] public int StrikeLandsOn { get; set; } = 11;

    /// <summary>Straight after such a fight: seconds to the blow that fells the Player, and, where the Friend is down, until he stands again.</summary>
    [Export] public float BlowSoon { get; set; } = 0.95f;
    [Export] public float FriendUpAt { get; set; } = 1.6f;

    /// <summary>After a fight that ended on the bite: seconds to the blow that fells the Player, the most metres the Player backs off before it,
    /// how fast the Friend steps back, and how near the camera comes.</summary>
    [Export] public float BlowOnBite { get; set; } = 0.8f;
    [Export] public float PlayerBacksOnBite { get; set; } = 1.6f;
    [Export] public float FriendBacksIn { get; set; } = 0.45f;
    [Export] public float BiteDistance { get; set; } = 5f;

    /// <summary>Metres to either side of the two in the bite that the undead behind them keep clear, so that no other head shows beside theirs.</summary>
    [Export] public float HeadRoom { get; set; } = 0.6f;

    /// <summary>The most seconds the bite waits for the others to come out of the way.</summary>
    [Export] public float WaitsMost { get; set; } = 2f;

    /// <summary>The picture (from 0) of each creature's walk that is nearest to it standing: walks start and stop there.</summary>
    [Export] public Godot.Collections.Dictionary<string, int> RestPictures { get; set; } = new();

    /// <summary>The picture of its walk on which the undead stops before <see cref="PairRun"/>.</summary>
    [Export] public int BiterEndsOn { get; set; } = 7;

    /// <summary>Seconds from the start to the blow that fells the Player, where someone can be there by then, and from it until the Friend
    /// backs off.</summary>
    [Export] public float BlowAt { get; set; } = 1.8f;
    [Export] public float SeesFor { get; set; } = 0.4f;

    /// <summary>Metres a second and metres at most that the Player backs off before it.</summary>
    [Export] public float PlayerBackSpeed { get; set; } = 1.4f;
    [Export] public float PlayerBacksMost { get; set; } = 2.4f;

    /// <summary>Seconds the Friend lies when the view goes to the Player, and from there to the Player's line.</summary>
    [Export] public float LiesFor { get; set; } = 0.77f;
    [Export] public float CallsAfter { get; set; } = 0.7f;

    /// <summary>Metres nearer to the camera that the map's figures are drawn (<see cref="FieldCreatureLook.DepthPullMetres"/>). The Friend comes to it as he
    /// backs off, so that he is as large in <see cref="PairRun"/> as before it.</summary>
    [Export] public float FiguresPull { get; set; } = 0.5f;

    /// <summary>Once, from the end of <see cref="Stops"/> played backwards to picture <see cref="WalkStartTo"/> (from 0) of the walk, over
    /// <see cref="WalkStartMetres"/> metres.</summary>
    [Export] public StringName WalkStartClip { get; set; } = "walk_start";
    [Export] public int WalkStartTo { get; set; } = 9;
    [Export] public float WalkStartMetres { get; set; } = 0.14f;

    /// <summary>Seconds a walk takes to get up to speed and to slow down.</summary>
    [Export] public float WalkEases { get; set; } = 0.35f;

    /// <summary>The Friend's lantern fist in each picture of a clip, pixels from the top left, and the pictures (from 0) in which his body hides it.</summary>
    [Export] public Godot.Collections.Dictionary<StringName, Vector2[]> PairFists { get; set; } = new();
    [Export] public Godot.Collections.Dictionary<StringName, int[]> PairHides { get; set; } = new();

    /// <summary>Seconds the close view starts before the snap.</summary>
    [Export] public float PairCloserBefore { get; set; } = 0.35f;

    /// <summary>The Friend's clip for backing off, the metres a second it was drawn for, and its picture (from 0) that the bite starts from.</summary>
    [Export] public StringName BackClip { get; set; } = "back_away";
    /// <summary>Once, over <see cref="BackStartMetres"/> metres, from his standing picture to the first of <see cref="BackClip"/>. Without it he starts in that clip.</summary>
    [Export] public StringName BackStartClip { get; set; } = "back_away_start";
    [Export] public float BackStartMetres { get; set; } = 0.06f;
    [Export] public float BackClipSpeed { get; set; } = 0.8f;
    [Export] public int BackEndsOn { get; set; } = 16;

    /// <summary>The share of the lantern's light in that picture, and metres it rolls away as it drops.</summary>
    [Export] public float PairLanternShare { get; set; } = 0.2f;
    [Export] public float LanternRolls { get; set; } = 0.9f;

    /// <summary>How fast the lantern in the picture follows the hand (<see cref="Ungilded.Combat.HandLantern.HandEase"/>).</summary>
    [Export] public float PairLanternEase { get; set; } = 14f;

    /// <summary>The ground a bite can be filmed on. A Friend who stands off it backs onto it first.</summary>
    [Export] public Rect2 Open { get; set; } = new(13.5f, 10.8f, 11f, 3.7f);

    /// <summary>The seat of the swing.</summary>
    [Export] public Vector2 SwingAt { get; set; } = new(19.6f, 9.7f);

    /// <summary>Metres from it to the middle of the last picture, at most.</summary>
    [Export] public float SwingFromMiddle { get; set; } = 2.4f;

    /// <summary>Metres a second: the Friend backing off, and the undead, which slide as they do in the fight.</summary>
    [Export] public float BackSpeed { get; set; } = 0.47f;
    [Export] public float BackFastest { get; set; } = 1f;
    [Export] public float SlideSpeed { get; set; } = 2.1f;
    [Export] public float DriftSpeed { get; set; } = 0.3f;

    /// <summary>The soldiers in the order they come. The last one, the Captain, takes the one that bit the Friend.</summary>
    [Export] public StringName[] Soldiers { get; set; } = System.Array.Empty<StringName>();
    [Export] public float[] SoldierSpeeds { get; set; } = System.Array.Empty<float>();

    /// <summary>Metres from a soldier to the one he strikes, and seconds one stroke takes him.</summary>
    [Export] public float Reach { get; set; } = 1.15f;
    /// <summary>Seconds before he gets there that a soldier starts his stroke.</summary>
    [Export] public float StrikesEarly { get; set; } = 0.3f;
    [Export] public float StrokeSeconds { get; set; } = 0.75f;

    /// <summary>Metres the Player goes forward in <see cref="Falls"/>.</summary>
    public float PlayerFallsOver => FallSteps.Length > 0 ? FallSteps[^1] : 0f;

    /// <summary>Metres from the Player within which the undead have gathered when the soldiers come, and metres a second they close in.</summary>
    [Export] public float GatherWithin { get; set; } = 2.3f;
    [Export] public float GatherSpeed { get; set; } = 1.6f;

    /// <summary>Metres to the left of everyone where the soldiers come up the road.</summary>
    [Export] public float RoadAhead { get; set; } = 3.2f;

    /// <summary>The Friend's place that the marks of the later steps were set for, and where each one stands as those steps begin.</summary>
    [Export] public Vector2 WrittenFor { get; set; } = new(20.6f, 13.2f);
    [Export] public Vector2[] SoldierMarks { get; set; } = System.Array.Empty<Vector2>();
    [Export] public Vector2 PlayerMark { get; set; } = new(19.35f, 13.5f);

    /// <summary>How far the Player may lie from the Friend in those steps, metres to the side and towards the camera, and the metres that a cut may hide a
    /// boy's shift by.</summary>
    [Export] public Rect2 Apart { get; set; } = new(2.2f, -0.3f, 0.8f, 1.2f);
    [Export] public float ShiftMost { get; set; } = 0.5f;
    [Export] public StringName CrawlClip { get; set; } = "crawl";

    /// <summary>Where the Captain waits in the mirrored scene when he comes from the road, and how the scene then closes, since the Friend is
    /// nearer to the road.</summary>
    [Export] public Vector2 CaptainWaits { get; set; } = new(24.4f, 12.3f);
    [Export] public SceneStep? ClosingTurned { get; set; }

    /// <summary>Metres a picture of both boys goes back for each metre they lie further apart.</summary>
    [Export] public float WiderBack { get; set; } = 1.3f;

    private SceneStep? _closing;
    private readonly Dictionary<Node3D, (Transform3D At, float Distance)> _written = new();

    /// <summary>For a start of the story past the fight: where the Player, the Friend and then each undead stand, in place of
    /// <see cref="WaveFights.FirstUndeadEnd"/>, which undead hit the Friend, and whether the Player lies.</summary>
    [Export] public Vector2[] SetOut { get; set; } = System.Array.Empty<Vector2>();
    [Export] public int SetAttacker { get; set; }
    [Export] public bool SetPlayerFell { get; set; }

    private System.Func<Vector3, float>? _heightAt;

    public override void Prepare(WaveFightEnd? end, System.Func<Vector3, float> heightAt, System.Func<Vector3, Vector3, bool> clear,
        SpriteFrames? friend, SpriteFrames? player)
    {
        _heightAt = heightAt;
        if (Pair?.Actor is { } both) (both.Lantern.HandEase, both.Lantern.Strength) = (HasRun ? 0f : PairLanternEase, PairLanternShare);
        Pair?.Actor?.Sprite.CastInPlane();
        if (HasRun && Pair?.Actor?.Lantern is { } lantern) lantern.RollSeconds = RunLanternSeconds;
        if (Pair?.Definition is { } art)
        {
            foreach (var (clip, fists) in PairFists) art.HandPixels[clip] = fists;
            foreach (var (clip, pictures) in PairHides) art.HandBehindPictures[clip] = pictures;
        }
        var plan = new OverrunPlan(this, end ?? SetEnd(), (a, b) => clear(World(a), World(b)), friend, player);
        if (Opening != null) Write(Opening, plan.Open, 0f);
        Write(BiteStep, plan.Bite, plan.BiteSeconds);
        Write(RescueStep, plan.Rescue, plan.RescueSeconds);
        _closing ??= Closing;
        Closing = plan.Turned && ClosingTurned != null ? ClosingTurned : _closing;
        foreach (var step in Steps.Where(s => s != BiteStep && s != RescueStep && s != Opening && s != _closing && s != ClosingTurned)) PutRound(step, plan);
        // They leave by the road, on the left in both.
        var shift = plan.FriendFalls - WrittenFor;
        if (Closing != null) Closing.Position = new Vector3(shift.X, 0f, shift.Y);
        // The empty swing stays in the last picture, wherever the boys were taken.
        if (Closing?.Moves.FirstOrDefault(m => m.Act == SceneAct.Cut) is { } last)
        {
            var at = ToLocal(last.GlobalPosition);
            last.GlobalPosition = ToGlobal(at with { X = Mathf.Clamp(at.X, SwingAt.X - SwingFromMiddle, SwingAt.X + SwingFromMiddle) });
        }
    }

    /// <summary>Set the marks of <paramref name="step"/> round the boys where they now lie.</summary>
    private void PutRound(SceneStep step, OverrunPlan plan)
    {
        foreach (var node in step.GetChildren().OfType<Node3D>())
        {
            var move = node as SceneMove;
            if (!_written.TryGetValue(node, out var written)) _written[node] = written = (node.Transform, move?.Distance ?? 0f);
            var mark = new Vector2(written.At.Origin.X, written.At.Origin.Z);
            var at = plan.Placed(mark);
            node.Transform = new Transform3D(plan.Turned ? Basis.FromScale(new Vector3(-1f, 1f, 1f)) * written.At.Basis : written.At.Basis, new Vector3(at.X, written.At.Origin.Y, at.Y));
            if (move?.Act == SceneAct.Cut) move.Distance = written.Distance + (plan.Between(mark) ? WiderBack * Mathf.Max(0f, plan.Wider) : 0f);
        }
    }

    /// <summary>The sprite it wore in the fight.</summary>
    internal static void Dress(FieldFigure figure, string art)
    {
        if (art.Length > 0 && EnemySpriteMap.HasArt(art) && EnemySpriteMap.Definition(EnemySpriteMap.FolderForCreature(art, default)) is { } look)
        {
            if (look.Frames?.HasAnimation(Sways) == true) look.EaseIdleAnimation = Sways;
            figure.Wear(look);
        }
    }

    private WaveFightEnd SetEnd()
    {
        if (SetOut.Length < 3) return WaveFights.FirstUndeadEnd;
        FightBody Body(int i, string art = "")
        {
            float ahead = i == 1 ? SetOut[2 + SetAttacker].X - SetOut[1].X : SetOut[1].X - SetOut[i].X;
            return new(SetOut[i].X, SetOut[i].Y, ahead < 0f ? -1 : 1, 0, art);
        }
        // The attacker and the first one change places.
        var others = WaveFights.FirstUndeadEnd.Standing.Select(b => b.Art).ToList();
        return new WaveFightEnd
        {
            Player = Body(0),
            Friend = Body(1),
            Standing = Enumerable.Range(2, SetOut.Length - 2).Select(i => Body(i, i - 2 == SetAttacker ? PairBody : i - 2 == 0 ? others[SetAttacker] : others[(i - 2) % others.Count])).ToArray(),
            Attacker = SetAttacker,
            PlayerFell = SetPlayerFell,
        };
    }

    private Vector3 World(Vector2 at)
    {
        var point = ToGlobal(new Vector3(at.X, 0f, at.Y));
        return point with { Y = _heightAt?.Invoke(point) ?? point.Y };
    }

    private void Write(SceneStep step, IEnumerable<PlannedMove> moves, float seconds)
    {
        foreach (var old in step.Moves) old.QueueFree();
        step.Length = seconds;
        step.Moves = moves.Select(m =>
        {
            var move = m.Move;
            step.AddChild(move);
            move.GlobalPosition = World(m.Mark) + Vector3.Up * m.Lift;
            if (m.Facing != Vector2.Zero) move.GlobalBasis = Basis.LookingAt(new Vector3(m.Facing.X, 0f, m.Facing.Y));
            return move;
        }).ToArray();
    }
}
