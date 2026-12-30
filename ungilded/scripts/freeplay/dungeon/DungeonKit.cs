using Godot;

namespace Ungilded.Freeplay;

/// <summary>The scenes and numbers a walked dungeon is put together from.</summary>
[GlobalClass]
public partial class DungeonKit : Resource
{
    /// <summary>A <see cref="Ungilded.World.FieldSegment"/> with a stage that has every look a fight board has.</summary>
    [Export] public PackedScene FieldScene { get; set; } = null!;
    /// <summary>An empty <see cref="Ungilded.World.ScreenScene"/>.</summary>
    [Export] public PackedScene RoomScene { get; set; } = null!;
    /// <summary>A <see cref="Ungilded.World.ScreenExit"/> with a box in %Shape.</summary>
    [Export] public PackedScene DoorScene { get; set; } = null!;
    /// <summary>A <see cref="DungeonSpot"/>.</summary>
    [Export] public PackedScene SpotScene { get; set; } = null!;
    /// <summary>Bars over one square of a shut door, the way out toward +Z.</summary>
    [Export] public PackedScene BarsScene { get; set; } = null!;
    /// <summary>What stands on a spot, by <see cref="DungeonThing.Kind"/>, and the stairs, by <see cref="DungeonRun.Down"/> and
    /// <see cref="DungeonRun.Up"/>.</summary>
    [Export] public Godot.Collections.Dictionary<string, PackedScene> Models { get; set; } = new();
    [Export] public PackedScene MapScene { get; set; } = null!;
    /// <summary>The map in the corner while the party walks and fights, a <see cref="DungeonCornerMap"/>.</summary>
    [Export] public PackedScene CornerMapScene { get; set; } = null!;
    /// <summary>The map on the whole screen, a <see cref="DungeonMapScreen"/>.</summary>
    [Export] public PackedScene MapScreenScene { get; set; } = null!;
    /// <summary>A <see cref="FindPanel"/>.</summary>
    [Export] public PackedScene FindPanelScene { get; set; } = null!;
    /// <summary>A <see cref="Ungilded.Story.DialogueBox"/> for what a hero says about a room.</summary>
    [Export] public PackedScene SpeechScene { get; set; } = null!;
    /// <summary>Where that line stands on the screen.</summary>
    [Export] public Ungilded.Story.TextPlacement SpeechPlace { get; set; } = new();
    /// <summary>Winks over a hidden find once the party has noticed it.</summary>
    [Export] public PackedScene GlintScene { get; set; } = null!;

    /// <summary>A <see cref="Ungilded.Gathering.GatherSpot"/>, which takes its model from the room.</summary>
    [Export] public PackedScene GatherScene { get; set; } = null!;
    /// <summary>The kind of spot in assets/gathering/spots.json that each material of a room is.</summary>
    [Export] public Godot.Collections.Dictionary<string, string> GatherKinds { get; set; } = new();

    /// <summary>A <see cref="HazardSpot"/>.</summary>
    [Export] public PackedScene HazardSpotScene { get; set; } = null!;
    [Export] public Ungilded.Hazards.HazardLibrary Hazards { get; set; } = null!;
    /// <summary>Metres from which the party can notice a hazard.</summary>
    [Export] public float HazardReach { get; set; } = 4.5f;

    [Export] public int Floors { get; set; } = 3;
    [Export] public int RoomsPerFloor { get; set; } = 7;
    /// <summary>Minutes a room takes the first time.</summary>
    [Export] public int RoomMinutes { get; set; } = 10;
    /// <summary>Chance that new monsters have come into an empty room when the party is back in it.</summary>
    [Export(PropertyHint.Range, "0,1,0.01")] public float WandererChance { get; set; } = 0.1f;
    /// <summary>What each noise adds to <see cref="WandererChance"/> until monsters come.</summary>
    [Export(PropertyHint.Range, "0,1,0.01")] public float NoiseChance { get; set; } = 0.15f;
    /// <summary>Metres from which the party can notice a hidden find.</summary>
    [Export] public float SearchReach { get; set; } = 3.5f;
    /// <summary>Seconds the result of a roll on a find stays before the game goes on.</summary>
    [Export] public float RollHoldSeconds { get; set; } = 1.2f;
    /// <summary>Squares from which the party can notice a secret door.</summary>
    [Export] public int SecretReach { get; set; } = 3;
    /// <summary>The Perception DC of a secret door on a floor of danger 0.</summary>
    [Export] public int SecretDc { get; set; } = 14;
    /// <summary>Tiles a group of monsters wanders from its place.</summary>
    [Export] public int FoeRange { get; set; } = 3;
    [Export] public float ContactBlackSeconds { get; set; } = 0.1f;
    [Export] public float RevealSeconds { get; set; } = 0.4f;
    /// <summary>Width of the facts beside the floor map, to the map's 1.3.</summary>
    [Export] public float FactsShare { get; set; } = 0.35f;
    /// <summary>The camera's start yaw in every room, the same as a fight's.</summary>
    [Export] public float StartYaw { get; set; } = 45f;
}
