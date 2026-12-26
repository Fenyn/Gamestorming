using Godot;
using PF2e.Data;

namespace Ungilded.Terrain;

/// <summary>One skill that works on a <see cref="RoomFind"/>.</summary>
[GlobalClass]
public partial class RoomFindWay : Resource
{
    [Export] public Skill Skill { get; set; }

    /// <summary>"Pick the lock".</summary>
    [Export] public string Verb { get; set; } = "";
}
