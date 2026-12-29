using System;
using Godot;

namespace Ungilded.Homestead;

/// <summary>How one kind of thing on the farm looks. A scene stands round the middle of its squares.</summary>
[GlobalClass]
public partial class PieceLook : Resource
{
    [Export] public string Kind { get; set; } = "";

    /// <summary>One of these, by the square it is on.</summary>
    [Export] public PackedScene[] Scenes { get; set; } = Array.Empty<PackedScene>();

    /// <summary>What stands there on the day it is being built.</summary>
    [Export] public PackedScene? Works { get; set; }
}
