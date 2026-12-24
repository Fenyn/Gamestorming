using Godot;
using Godot.Collections;

namespace Ungilded.World;

/// <summary>Which mode's fight a pack creature belongs to.</summary>
public enum PackMode { Both, Story, Tutorial }

/// <summary>One creature of an authored story pack on a field screen: it waits on its tile until
/// its story spot plays, then steps toward the party ahead of the spot's fight. Written by
/// <c>tools/world/paint_screen.gd</c> from a <c>pack:</c> header line.</summary>
public partial class PackMark : Marker3D
{
    /// <summary>The <see cref="Ungilded.Content.PrologueBestiary"/> creature id it shows.</summary>
    [Export] public string Creature { get; set; } = "";

    /// <summary>The id of the story spot on this screen whose fight the pack previews.</summary>
    [Export] public string Spot { get; set; } = "";

    /// <summary>The way it faces while it waits; Spot faces its story spot.</summary>
    [Export(PropertyHint.Enum, "N:0,E:1,S:2,W:3,Spot:-1")] public int Facing { get; set; } = -1;

    /// <summary>Tiles from this mark to the floor grate the creature climbs out of when its spot plays.
    /// Zero stands it in view from the start.</summary>
    [Export] public Vector2I GrateOffset { get; set; }

    /// <summary>More grates, as offsets like <see cref="GrateOffset"/>. A creature with several runs out of them as
    /// single small rats that gather on its tile (<see cref="SwarmGather"/>).</summary>
    [Export] public Array<Vector2I> MoreGrates { get; set; } = new();

    [Export] public PackMode Mode { get; set; }
}
