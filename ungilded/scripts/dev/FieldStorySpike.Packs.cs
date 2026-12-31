using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Story.Cutscene;
using Ungilded.Terrain;
using Ungilded.World;

namespace Ungilded.Dev;

/// <summary>
/// The field polish around the fight spot (design/onboarding/sewer_polish.md D9, E11, G16, G17). The
/// spot's story pack waits on its tiles with the field creature look; when the spot plays, each of
/// its creatures steps toward the party under one alert emote, and the spot's dialogue frames the
/// party and the pack under the letterbox; the contact lead-in (white flash, camera push toward the
/// pack) runs before the fight is prepared; after the win the pack is gone for the run. Scene 1 plays
/// its hop and face cues on the walker and the follower, and an emote cue shows on each; the shut ladder's
/// line shows no letterbox. Rendered, it saves the pack waiting before the spot, the pack framed in
/// its dialogue, and the contact flash.
/// </summary>
public partial class FieldStorySpike
{
    [Export] public string PackWaitingShotFile { get; set; } = "polish_field_pack_waiting.png";
    [Export] public string PackDialogueShotFile { get; set; } = "r3_pack_dialogue.png";
    [Export] public string ContactShotFile { get; set; } = "polish_field_contact.png";

    /// <summary>Seconds the field settles after the party is stood before the spot.</summary>
    [Export] public float PackWaitSeconds { get; set; } = 1.2f;

    /// <summary>Seconds the dialogue framing gets to settle before it is checked.</summary>
    [Export] public float FrameSettleSeconds { get; set; } = 0.8f;

    /// <summary>Pixels every framed figure keeps from the letterbox above and the dialogue box below.</summary>
    [Export] public float FrameMarginPixels { get; set; } = 24f;

    /// <summary>The canvas the framing is checked on; a headless run sets its window to it, so the
    /// letterbox and the box sit where a 16:9 screen puts them.</summary>
    [Export] public Vector2I FrameViewport { get; set; } = new(1920, 1080);

    private readonly Dictionary<FieldPack, Vector3> _packHomes = new();
    private Vector3 _packStood;
    private int _walkerEmotes, _followerEmotes;
    private int _contactCalls = -1;
    private Vector3? _contactPoint;
    private float _contactFlash, _contactDolly = 1f;

    private List<FieldPack> FightPack(FieldSegment field) =>
        field.Roamers.Packs.Where(p => p.ScreenId == FightScreen && p.Spot == FightSpot).ToList();

    private void CheckBars(string what, bool shown) =>
        Check($"the letterbox is {(shown ? "in" : "out")} for {what}", _director.Letterbox.IsShown == shown);

    /// <summary>After Scene 1: both heroes hopped for their lines, and the face cues turned them to
    /// each other.</summary>
    private void CheckBanterCues(FieldSegment field, PartyWalker walker)
    {
        if (walker.Actor is not { } player || field.Party.Companion?.Actor is not { } friend) return;
        Check($"the speakers hopped on the field (the Player {player.Hops}, the Friend {friend.Hops})", player.Hops > 0 && friend.Hops > 0);
        var between = field.Party.Companion.GlobalPosition - walker.GlobalPosition;
        float playerFaces = player.Facing.Normalized().Dot(new Vector2(between.X, between.Z).Normalized());
        float friendFaces = friend.Facing.Normalized().Dot(new Vector2(-between.X, -between.Z).Normalized());
        Check($"the face cues turned the two to each other ({playerFaces:0.00}, {friendFaces:0.00})", playerFaces > 0f && friendFaces > 0f);
    }

    /// <summary>Before the fight spot: its pack stands on its tiles, not stepped out, drawn with the
    /// rim; the party is stood a few tiles short of the spot.</summary>
    private async Task CheckPackWaits(FieldSegment field, PartyWalker walker)
    {
        var pack = FightPack(field);
        int authored = field.Floor.Plan.Screens[FightScreen].Packs.Count(p => p.Spot == FightSpot && p.StandsIn(field.State.Tutorial));
        Check($"{FightScreen}:{FightSpot} has {authored} pack lines and {pack.Count} pack creatures stand", authored > 0 && pack.Count == authored);
        _packHomes.Clear();
        foreach (var creature in pack)
        {
            _packHomes[creature] = creature.Standing;
            Check($"pack {creature.Name} ({creature.Creature}) waits on its tile {creature.Home}, drawn with the field look's scene-lit rim",
                GridSpace.WorldToGrid(creature.Standing) == creature.Home && !creature.SteppedOut
                && creature.Actor is { Visible: true } actor && creature.Look is { } look && Mathf.IsEqualApprox(actor.RimLight, look.RimLight));
        }
        _walkerEmotes = walker.Actor?.Emotes.Count ?? 0;
        _followerEmotes = field.Party.Companion?.Actor?.Emotes.Count ?? 0;

        var (at, inward) = field.Party.Arrival(FightScreen, field.Floor.Plan.Screens[FightScreen].StartExit);
        walker.Teleport(at);
        field.Party.Companion?.PlaceBehind(at, inward);
        await WaitSeconds(Headless ? QuickFadeSeconds : PackWaitSeconds);
        Check("the pack still waits with the party a few tiles from its spot", pack.All(p => !p.SteppedOut && p.Standing.IsEqualApprox(_packHomes[p])));
        if (!Headless) SaveViewportCapture(ShotDirectory.PathJoin(PackWaitingShotFile));
    }

    /// <summary>Right after the fight spot fires: the pack steps out before the first line, the line
    /// shows under the letterbox, and the settled camera has the party and the pack on screen.</summary>
    private async Task CheckPackStepOut(FieldSegment field, PartyWalker walker, QuickWinRunner runner)
    {
        WatchContact(field, runner);
        var first = SequenceFor(field, FightScreen, FightSpot)?.Lines.FirstOrDefault();
        await Until(() => first != null && _director.Dialogue.CurrentLine == first);
        var pack = FightPack(field);
        foreach (var creature in pack)
        {
            var home = _packHomes.GetValueOrDefault(creature, creature.Standing);
            float stepped = Plane(creature.Standing - home).Length();
            bool closer = Plane(creature.Standing - walker.GlobalPosition).Length() < Plane(home - walker.GlobalPosition).Length();
            int emotes = creature.Actor?.Emotes.Count ?? 0;
            Check($"pack {creature.Name} stepped {stepped:0.00} m toward the party before the first line, under {emotes} {creature.AlertEmote} emote",
                creature.SteppedOut && stepped >= 0.75f && stepped <= creature.StepTiles + 0.1f && closer
                && emotes == 1 && creature.Actor!.Emotes[0].Emote == creature.AlertEmote);
            if (creature.Actor is { } actor && creature.Look is { } look && actor.Emotes.Count > 0)
                CheckEmoteLead($"pack {creature.Name}", actor, look);
        }
        _packStood = pack.Count > 0 ? pack.Aggregate(Vector3.Zero, (sum, p) => sum + p.Standing) / pack.Count : Vector3.Zero;
        CheckBars($"{FightScreen}:{FightSpot}'s first line", true);

        await WaitSeconds(FrameSettleSeconds);
        var camera = field.Camera.Camera;
        var view = GetViewport().GetVisibleRect();
        var figures = new List<(string Name, Vector3 At)> { ("the Player", walker.GlobalPosition) };
        if (field.Party.Companion != null) figures.Add(("the Friend", field.Party.Companion.GlobalPosition));
        figures.AddRange(pack.Select(p => ((string)p.Name, p.Standing)));
        var off = figures.Where(f => camera.IsPositionBehind(f.At) || !view.HasPoint(camera.UnprojectPosition(f.At))).Select(f => f.Name).ToList();
        Check($"the dialogue camera frames the party and the pack (off screen: {string.Join(", ", off)})",
            field.Camera.DialogueFramed && field.Camera.HoldPoint != null && off.Count == 0 && figures.Count >= 3);
        CheckFrameMargins(field, walker, pack);
        if (!Headless) SaveViewportCapture(ShotDirectory.PathJoin(PackDialogueShotFile));
    }

    /// <summary>Every framed figure, feet to head, stands <see cref="FrameMarginPixels"/> clear of the
    /// letterbox above and the dialogue box below.</summary>
    private void CheckFrameMargins(FieldSegment field, PartyWalker walker, List<FieldPack> pack)
    {
        var camera = field.Camera.Camera;
        var bodies = new List<(Vector3 Feet, float Height)>();
        if (walker.Actor is { } player) bodies.Add((walker.GlobalPosition, player.Sprite.BodyHeight));
        if (field.Party.Companion?.Actor is { } friend) bodies.Add((field.Party.Companion.GlobalPosition, friend.Sprite.BodyHeight));
        bodies.AddRange(pack.Where(p => p.Actor != null).Select(p => (p.Standing, p.Actor!.Sprite.BodyHeight)));
        float top = float.MaxValue, bottom = float.MinValue;
        foreach (var (feet, height) in bodies)
        {
            top = Mathf.Min(top, camera.UnprojectPosition(feet + Vector3.Up * height).Y);
            bottom = Mathf.Max(bottom, camera.UnprojectPosition(feet).Y);
        }
        float bars = _director.Letterbox.BarHeight, box = _director.Dialogue.BoxRect.Position.Y;
        Check($"the framed group spans y {top:0} to {bottom:0} (middle {(top + bottom) / 2f:0}), {top - bars:0} px under the letterbox and {box - bottom:0} px over the dialogue box",
            bodies.Count >= 3 && top - bars >= FrameMarginPixels && box - bottom >= FrameMarginPixels);
    }

    private void CheckEmoteLead(string who, CutsceneActor actor, FieldCreatureLook look)
    {
        var (label, ok) = FieldCreatureChecks.EmoteLead(who, actor, look);
        Check(label, ok);
    }

    /// <summary>Record the next contact: the runner calls made before it, its point, the flash and the push.</summary>
    private void WatchContact(FieldSegment field, QuickWinRunner runner)
    {
        int callsBefore = runner.Calls.Count;
        void Sample()
        {
            if (!IsInstanceValid(field) || field.Suspended)
            {
                GetTree().ProcessFrame -= Sample;
                return;
            }
            _contactFlash = Mathf.Max(_contactFlash, field.Framing.ContactCut.Flash);
            _contactDolly = Mathf.Min(_contactDolly, field.Camera.Dolly);
        }
        void OnContact(Vector3 point)
        {
            field.Framing.ContactStarted -= OnContact;
            _contactCalls = runner.Calls.Count - callsBefore;
            _contactPoint = point;
            GetTree().ProcessFrame += Sample;
            if (!Headless) _ = ContactShot();
        }
        field.Framing.ContactStarted += OnContact;
    }

    private async Task ContactShot()
    {
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        SaveViewportCapture(ShotDirectory.PathJoin(ContactShotFile));
    }

    /// <summary>After the fight: the lead-in ran before the fight was prepared, toward the pack, with the
    /// flash and the push; the pack is gone for the run; an emote cue plays on each hero.</summary>
    private void CheckPackFought(FieldSegment field, PartyWalker walker)
    {
        float off = _contactPoint is { } point ? Plane(point - _packStood).Length() : float.MaxValue;
        Check($"the contact lead-in ran before Encounter {Encounter} was prepared ({_contactCalls} runner calls before it)", _contactCalls == 0);
        Check($"the contact pushed toward the pack ({off:0.00} m from where it stood)", off <= 0.1f);
        // The flash lasts 0.1 s; a rendered run's contact shot can stall a frame past it, so only a
        // headless run must see it.
        Check($"the contact flashed white (peak {_contactFlash:0.000} of {field.Framing.ContactFlashAlpha:0.000}{(Headless ? "" : ", peak checked headless")}) and pushed the camera in (dolly {_contactDolly:0.00} for share {field.Framing.ContactPushShare:0.00})",
            (!Headless || _contactFlash > field.Framing.ContactFlashAlpha * 0.5f) && _contactFlash <= field.Framing.ContactFlashAlpha + 0.001f
            && _contactDolly <= 1f - field.Framing.ContactPushShare + 0.01f);
        Check($"the battle cut is clear once the black is up (flash {field.Framing.ContactCut.Flash:0.00}, cut {field.Framing.ContactCut.Cut:0.00})",
            field.Framing.ContactCut.Flash == 0f && field.Framing.ContactCut.Cut == 0f);
        Check($"the camera is whole again after the fight (dolly {field.Camera.Dolly:0.00}, held {field.Camera.HoldPoint != null})",
            Mathf.IsEqualApprox(field.Camera.Dolly, 1f) && field.Camera.HoldPoint == null);
        Check($"{FightScreen}:{FightSpot}'s pack is gone after the win and beaten for the run",
            FightPack(field).Count == 0 && field.State.BeatenPacks.Contains((FightScreen, FightSpot)));
        // No line at this spot has an emote, so the check plays the cues itself.
        if (_director.LiveField?.Cast is { } cast)
            foreach (var actor in new StringName[] { "player", "friend" })
                new EmoteCue { Actor = actor, Emote = Emote.Question }.PlayOnField(cast);
        var player = walker.Actor?.Emotes.Skip(_walkerEmotes).Select(e => e.Emote).ToList() ?? new List<Emote>();
        var friend = field.Party.Companion?.Actor?.Emotes.Skip(_followerEmotes).Select(e => e.Emote).ToList() ?? new List<Emote>();
        Check($"emote cues play on the field (the Player {string.Join(", ", player)}; the Friend {string.Join(", ", friend)})",
            player.Count > 0 && friend.Count > 0);
    }

    private static Vector2 Plane(Vector3 v) => new(v.X, v.Z);
}
