using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Homestead;

/// <summary>Draws the squares of the open fields: weeds, stones and stumps, dry and wet soil, and the crops.</summary>
public partial class FarmPlots : Node3D
{
    private static readonly StringName Sway = "sway";

    [Export] public Mesh DrySoil { get; set; } = null!;
    [Export] public Mesh WetSoil { get; set; } = null!;
    [Export] public CropLook[] Crops { get; set; } = Array.Empty<CropLook>();
    [Export] public PackedScene[] Weeds { get; set; } = Array.Empty<PackedScene>();
    [Export] public PackedScene[] Stones { get; set; } = Array.Empty<PackedScene>();
    [Export] public PackedScene[] Stumps { get; set; } = Array.Empty<PackedScene>();

    /// <summary>Metres the soil lies over the map's floor.</summary>
    [Export] public float SoilHeight { get; set; } = 0.02f;

    /// <summary>How far a plant may stand from the square's middle, metres, and how much its size may differ.</summary>
    [Export] public float Stray { get; set; } = 0.05f;
    [Export] public float SizeSpread { get; set; } = 0.1f;

    /// <summary>Degrees a plant may be turned out of its row.</summary>
    [Export] public float Turn { get; set; } = 10f;

    private readonly Dictionary<(int, int), Node3D> _drawn = new();
    private Farm _farm = null!;

    public void Draw(Farm farm)
    {
        _farm = farm;
        farm.Changed += Redraw;
        foreach (var square in farm.Squares) Redraw(square);
    }

    public override void _ExitTree()
    {
        if (_farm != null) _farm.Changed -= Redraw;
    }

    private void Redraw(FarmSquare square)
    {
        if (_drawn.Remove((square.X, square.Y), out var old)) old.QueueFree();
        if (square.Ground == SquareGround.Bare) return;
        var place = new Node3D { Position = new Vector3(square.X + 0.5f, 0f, square.Y + 0.5f) };
        var chance = new Random(square.X * 7919 + square.Y * 104729);
        AddChild(place);
        _drawn[(square.X, square.Y)] = place;
        switch (square.Ground)
        {
            case SquareGround.Weeds: Stand(place, Weeds, chance); break;
            case SquareGround.Stone: Stand(place, Stones, chance); break;
            case SquareGround.Stump: Stand(place, Stumps, chance); break;
            default: Till(place, square, chance); break;
        }
    }

    private static void Stand(Node3D place, PackedScene[] kinds, Random chance)
    {
        var thing = kinds[chance.Next(kinds.Length)].Instantiate<Node3D>();
        thing.RotationDegrees = Vector3.Up * chance.Next(360);
        place.AddChild(thing);
    }

    private void Till(Node3D place, FarmSquare square, Random chance)
    {
        // Half the squares lie the other way round, so the rows do not repeat.
        var soil = Lay(place, _farm.IsWet(square) ? WetSoil : DrySoil, Vector3.Up * SoilHeight);
        if (chance.Next(2) == 0) soil.RotationDegrees = Vector3.Up * 180f;
        if (Crops.FirstOrDefault(c => c.Crop == square.Crop) is not { } look) return;
        float Off() => (chance.NextSingle() * 2f - 1f) * Stray;
        var plant = Lay(place, look.Steps[_farm.StepOf(square) - 1], new Vector3(Off(), SoilHeight, Off()));
        plant.RotationDegrees = Vector3.Up * (chance.Next(2) * 180f + (chance.NextSingle() - 0.5f) * Turn);
        plant.Scale = Vector3.One * (1f + (chance.NextSingle() * 2f - 1f) * SizeSpread);
        plant.SetInstanceShaderParameter(Sway, look.Sway);
    }

    private static MeshInstance3D Lay(Node3D place, Mesh mesh, Vector3 at)
    {
        var made = new MeshInstance3D { Mesh = mesh, Position = at };
        place.AddChild(made);
        return made;
    }
}
