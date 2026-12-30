using Godot;
using Godot.Collections;
using PF2e.Data;

namespace Ungilded.Terrain;

/// <summary>How the party deals with a <see cref="RoomFind"/>.</summary>
public enum RoomFindKind
{
    /// <summary>A hero says a line about it.</summary>
    Look,
    /// <summary>The party has to notice it first. Then it is free to take.</summary>
    Search,
    /// <summary>One hero tries a skill on it.</summary>
    Use,
    /// <summary>Something to carry home from a trip, free once the room is safe.</summary>
    Gather,
}

/// <summary>Something in a room the party can look at, search or use.</summary>
[GlobalClass]
public partial class RoomFind : Resource
{
    [Export] public string Id { get; set; } = "";
    [Export] public string Name { get; set; } = "";
    [Export] public RoomFindKind Kind { get; set; }
    /// <summary>The file name, without its ending, of the piece this is about. The nearest one gets the light. Empty where a piece names
    /// this find itself (<see cref="RoomPieces.Find"/>), or the thing is part of the floor, a wall or the theme.</summary>
    [Export] public string Model { get; set; } = "";
    [Export] public Vector3 Place { get; set; }
    [Export] public Vector3 MirroredPlace { get; set; }

    /// <summary>What a hero says, for a <see cref="RoomFindKind.Look"/>.</summary>
    [Export] public string Line { get; set; } = "";

    /// <summary>What they say on a trip from the homestead, or empty for <see cref="Line"/>.</summary>
    [Export] public string TripLine { get; set; } = "";

    /// <summary>The skills to choose from and what each does here, for a <see cref="RoomFindKind.Use"/>.</summary>
    [Export] public Array<RoomFindWay> Ways { get; set; } = new();

    /// <summary>The stash item a <see cref="RoomFindKind.Gather"/> gives, by its id in assets/homestead/trips.json.</summary>
    [Export] public string Material { get; set; } = "";

    /// <summary>The sound of success.</summary>
    [Export] public string Sound { get; set; } = "pickup";

    /// <summary>Metres above the floor the key cue floats, or 0 for the field's own height.</summary>
    [Export] public float CueHeight { get; set; }

    public Vector3 PlaceIn(bool mirrored) => mirrored ? MirroredPlace : Place;
}
