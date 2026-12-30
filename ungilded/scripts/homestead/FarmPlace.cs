using Godot;

namespace Ungilded.Homestead;

public enum FarmPlaceUse { FillCan, Sleep, Plan, Cook, Trade, Collect, Forge, Fell, Gate, Chest, Store }

/// <summary>A spot on the farm the interact key works at, such as the well.</summary>
public partial class FarmPlace : Node3D
{
    [Export] public FarmPlaceUse Use { get; set; }
    [Export] public string Verb { get; set; } = "";

    /// <summary>Metres from the spot at which the key works.</summary>
    [Export] public float Reach { get; set; } = 1.5f;

    /// <summary>Metres over the spot the words stand.</summary>
    [Export] public float WordHeight { get; set; } = 1.4f;

    /// <summary>The project whose items are taken here, or the tree that stands here.</summary>
    [Export] public string Project { get; set; } = "";

    /// <summary>The tool the work takes, or empty, and what the key shows without it.</summary>
    [Export] public string Needs { get; set; } = "";
    [Export] public string NeedsText { get; set; } = "";

    /// <summary>There is nothing to do here now.</summary>
    public bool Shut { get; set; }

    /// <summary>What the light goes round.</summary>
    [Export] public MeshInstance3D[] Things { get; set; } = System.Array.Empty<MeshInstance3D>();
}
