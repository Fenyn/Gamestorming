using System.Collections.Generic;
using Godot;

namespace Ungilded.World;

/// <summary>
/// The components of a field and what each is given. The order below is the order of dependence: a component may call the ones
/// it is wired with, which all stand above it, and tells anything else by an event that is answered here. No component gets the
/// segment itself (engineering/field-segment.md).
/// </summary>
public partial class FieldSegment
{
    [ExportGroup("Components")]
    [Export] public FieldParty Party { get; private set; } = null!;
    [Export] public FieldDressing Dressing { get; private set; } = null!;
    [Export] public FieldRoamers Roamers { get; private set; } = null!;
    [Export] public FieldPeople People { get; private set; } = null!;
    [Export] public FieldWater Water { get; private set; } = null!;
    [Export] public FieldGates Gates { get; private set; } = null!;
    [Export] public FieldCutaway Cutaway { get; private set; } = null!;
    [Export] public FieldOverhead Overhead { get; private set; } = null!;
    [Export] public FieldRooms Rooms { get; private set; } = null!;
    [Export] public FieldInteractions Interactions { get; private set; } = null!;
    [Export] public FieldCue Cue { get; private set; } = null!;
    [Export] public FieldActors Actors { get; private set; } = null!;
    [Export] public FieldScenes Scenes { get; private set; } = null!;
    [Export] public FieldFraming Framing { get; private set; } = null!;
    [Export] public FieldTalk Talk { get; private set; } = null!;

    /// <summary>The floor that is built now.</summary>
    public BuiltFloor Floor { get; }

    public GateRules Rules { get; }

    /// <summary>The field as the stage cues of a dialogue see it.</summary>
    public FieldCast Cast { get; private set; } = null!;

    private readonly FieldInputs _inputs = new();
    private readonly PartyHold _hold = new();
    private readonly List<ScreenDefinition> _definitions = new();
    private FloorBuilder _builder = null!;
    private FloorTransition _transition = null!;

    public FieldSegment()
    {
        Floor = new BuiltFloor(_inputs);
        Rules = new GateRules(_inputs, Floor, _definitions);
    }

    private void WireComponents()
    {
        (_inputs.Stage, _inputs.Camera, _inputs.RoomLayer) = (Stage, Camera, RoomLayer);
        Party.Wire(_inputs, Floor, () => People.LiveFigures);
        Dressing.Wire(_inputs, Floor, Party);
        Roamers.Wire(_inputs, Floor, Party, Dressing, _definitions);
        People.Wire(_inputs, _hold, Floor, Party);
        Water.Wire(_inputs, _hold, Floor, Rules, Party);
        Gates.Wire(_inputs, _hold, Floor, Rules, Party, Water);
        Cutaway.Wire(_inputs, Floor, Party);
        Overhead.Wire(_inputs, _hold, Floor, Party, People);
        Rooms.Wire(_inputs, Floor, Party);
        Interactions.Wire(_inputs, _hold, Floor, Party, Dressing, People, () => Cue.CueOver);
        Cue.Wire(_inputs, _hold, Floor, Rules, Party, People, Cutaway, Interactions);
        Actors.Wire(_inputs, _hold, Floor, Party, Roamers, People);
        Scenes.Wire(_inputs, Floor, Party, Roamers, People, Actors);
        Framing.Wire(_inputs, _hold, Floor, Party, Roamers, People, Overhead, Actors, Scenes);
        Talk.Wire(_hold, Floor, Party, People, Actors, Scenes, Framing);
        Cast = new FieldCast(People, Interactions, Actors, Scenes, Framing);
        _transition = new FloorTransition(this);
        _builder = new FloorBuilder
        {
            Inputs = _inputs, Hold = _hold, Floor = Floor, Definitions = _definitions, Offsets = Offsets, ClimbWalls = ClimbWalls,
            Party = Party, Dressing = Dressing, Roamers = Roamers, People = People, Water = Water, Gates = Gates, Cutaway = Cutaway,
            Overhead = Overhead, Rooms = Rooms, Interactions = Interactions, Cue = Cue, Actors = Actors, Scenes = Scenes, Talk = Talk,
        };
        AnswerComponents();
    }

    private void AnswerComponents()
    {
        Party.LeaderChanged += ShareLeader;
        Party.Joined += () => People.PoseCompanion(atOnce: true);
        Dressing.LandmarkPlaced += (screen, landmark) =>
        {
            Scenes.Adopt(landmark);
            People.Adopt(screen, landmark);
        };
        Roamers.Touched += OnRoamerTouched;
        People.PersonAdded += reach =>
        {
            // Someone can be put on the map after the leader came.
            reach.Leader = Party.Leader;
            Interactions.AddReach(reach);
        };
        People.PersonRemoving += reach =>
        {
            Cue.Drop(reach);
            Floor.Remove(reach);
        };
        Water.Refused += RefuseGate;
        Water.Drained += () => Cutaway.CutWhenDry(Water.DrainSeconds);
        Gates.Bumped += OnGateBumped;
        Gates.StayBumped += (screen, exit) => GateRefused?.Invoke(screen, exit);
        Cutaway.SecretsReset += () => Cue.Prepare(Stage.SecretThings());
        Cutaway.SecretOpening += Cue.HideCue;
        Interactions.ExitUsed += OnExitUsed;
        Interactions.SpotEntered += OnSpotEntered;
        Interactions.Standing += OnStanding;
        Scenes.Closed += Framing.ReleaseDialogue;
        Talk.Started += (screen, person) =>
        {
            Cue.HideCue();
            SpotTriggered?.Invoke(screen, person, StorySpotKind.Talk, FieldTalk.TalkTrigger);
        };
    }

    /// <summary>Everything that watches for the leader takes the new one.</summary>
    private void ShareLeader()
    {
        var leader = Party.Leader;
        foreach (var exit in Floor.ExitScreen.Keys) exit.Leader = leader;
        foreach (var spot in Floor.Spots) spot.Leader = leader;
        foreach (var roamer in Roamers.Standing) roamer.Leader = leader;
        foreach (var gate in Gates.Walls) gate.Leader = leader;
        foreach (var stay in Gates.Stays) stay.Leader = leader;
        foreach (var mouth in Dressing.Mouths) mouth.Leader = leader;
    }

    private void OnStanding(Node3D area, bool inside)
    {
        if (inside) Talk.StartStanding();
        Cue.Standing(area, inside);
    }
}
