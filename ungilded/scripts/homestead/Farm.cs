using System;
using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Homestead;

public enum SquareGround { Bare, Weeds, Stone, Stump, Tilled }

public enum FarmAction { None, Clear, Till, Sow, Water, Harvest }

/// <summary>One square of an open field.</summary>
public sealed class FarmSquare
{
    public required int X { get; init; }
    public required int Y { get; init; }
    public SquareGround Ground { get; set; }
    public string? Crop { get; set; }

    /// <summary>Day ends the crop has been wet for.</summary>
    public int Grown { get; set; }
    public bool Wet { get; set; }
}

/// <summary>The rules of the fields: what a square lets the hero do, and what a night does to it.</summary>
public sealed class Farm
{
    /// <summary>Growth steps a crop is drawn in. The last is the ripe one.</summary>
    public const int Steps = 4;

    private readonly FarmData _data;
    private readonly Dictionary<(int X, int Y), FarmSquare> _squares = new();
    private readonly HashSet<string> _open = new();
    private readonly HashSet<string> _selfWatering = new();

    public Farm(FarmData data)
    {
        _data = data;
        foreach (var field in data.Fields.Where(f => f.Open)) Open(field.Id);
    }

    /// <summary>A square changed.</summary>
    public event Action<FarmSquare>? Changed;

    public IEnumerable<FarmSquare> Squares => _squares.Values;
    public IReadOnlyCollection<string> OpenFields => _open;
    public IReadOnlyCollection<string> SelfWateringFields => _selfWatering;

    /// <summary>The square there, or null outside the open fields.</summary>
    public FarmSquare? At(int x, int y) => _squares.GetValueOrDefault((x, y));

    /// <summary>Open a field with the ground its data gives it.</summary>
    public void Open(string id)
    {
        if (_data.Fields.FirstOrDefault(f => f.Id == id) is not { } field || !_open.Add(id)) return;
        for (int y = 0; y < field.Height; y++)
            for (int x = 0; x < field.Width; x++)
            {
                var square = new FarmSquare { X = field.X + x, Y = field.Y + y, Ground = GroundOf(field.Ground?[y][x] ?? '.') };
                _squares[(square.X, square.Y)] = square;
                Changed?.Invoke(square);
            }
    }

    /// <summary>From now on this field's squares count as watered at each day end.</summary>
    public void WaterItself(string id)
    {
        if (!_selfWatering.Add(id)) return;
        foreach (var square in Squares.Where(SelfWatered)) Changed?.Invoke(square);
    }

    public bool IsWet(FarmSquare square) => square.Wet || SelfWatered(square);

    public bool IsRipe(FarmSquare square) => _data.Crop(square.Crop) is { } crop && square.Grown >= crop.WateredDays;

    /// <summary>The growth step to draw, 1 to <see cref="Steps"/>, or 0 with nothing sown.</summary>
    public int StepOf(FarmSquare square)
    {
        if (_data.Crop(square.Crop) is not { } crop) return 0;
        return IsRipe(square) ? Steps : 1 + Math.Min(Steps - 2, square.Grown * (Steps - 1) / crop.WateredDays);
    }

    /// <summary>What a tool does at this square.</summary>
    public FarmAction ActionOf(ToolData tool, FarmSquare square) => square.Ground switch
    {
        SquareGround.Weeds when tool.Works.Contains(ToolWork.Weeds) => FarmAction.Clear,
        SquareGround.Stone when tool.Works.Contains(ToolWork.Stone) => FarmAction.Clear,
        SquareGround.Stump when tool.Works.Contains(ToolWork.Stump) => FarmAction.Clear,
        SquareGround.Bare when tool.Works.Contains(ToolWork.Till) => FarmAction.Till,
        SquareGround.Tilled when tool.Works.Contains(ToolWork.Water) && !IsWet(square) => FarmAction.Water,
        _ => FarmAction.None,
    };

    public void Clear(FarmSquare square) => Change(square, s => s.Ground = SquareGround.Bare);

    public void Till(FarmSquare square) => Change(square, s => s.Ground = SquareGround.Tilled);

    public void Sow(FarmSquare square, CropData crop) => Change(square, s => (s.Crop, s.Grown) = (crop.Id, 0));

    public void Water(FarmSquare square) => Change(square, s => s.Wet = true);

    /// <summary>Take the ripe crop. The square stays tilled.</summary>
    public CropData? Harvest(FarmSquare square)
    {
        if (!IsRipe(square) || _data.Crop(square.Crop) is not { } crop) return null;
        Change(square, s => (s.Crop, s.Grown) = (null, 0));
        return crop;
    }

    /// <summary>A wet crop grows by a day, a dry one waits, and the earth dries.</summary>
    public void EndDay()
    {
        foreach (var square in Squares)
        {
            if (square.Crop != null && !IsRipe(square) && IsWet(square)) square.Grown++;
            Change(square, s => s.Wet = false);
        }
    }

    public void Restore(IEnumerable<string> open, IEnumerable<string> selfWatering, IEnumerable<FarmSquare> squares)
    {
        foreach (string id in open) Open(id);
        foreach (string id in selfWatering) _selfWatering.Add(id);
        foreach (var saved in squares)
            if (At(saved.X, saved.Y) is { } square)
                Change(square, s => (s.Ground, s.Crop, s.Grown, s.Wet) = (saved.Ground, _data.Crop(saved.Crop)?.Id, saved.Grown, saved.Wet));
    }

    private void Change(FarmSquare square, Action<FarmSquare> how)
    {
        how(square);
        Changed?.Invoke(square);
    }

    private bool SelfWatered(FarmSquare square) => square.Ground == SquareGround.Tilled && _selfWatering.Count > 0
        && _data.Fields.Any(f => f.Holds(square.X, square.Y) && _selfWatering.Contains(f.Id));

    private static SquareGround GroundOf(char letter) => letter switch
    {
        'w' => SquareGround.Weeds,
        's' => SquareGround.Stone,
        't' => SquareGround.Stump,
        _ => SquareGround.Bare,
    };
}
