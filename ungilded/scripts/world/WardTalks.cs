using Godot;
using Godot.Collections;

namespace Ungilded.World;

/// <summary>What one person, thing or shut door says over the story, in story order. The file has the name of their node
/// (<see cref="FieldSegment.StepsFolder"/>).</summary>
[GlobalClass]
public partial class WardTalks : Resource
{
    [Export] public Array<TalkEntry> Entries { get; set; } = new();
}
