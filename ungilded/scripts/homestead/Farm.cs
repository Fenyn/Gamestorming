using System;
using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Homestead;

public enum FarmAction { None, Clear, Till, Sow, Water, Harvest, Fill }

/// <summary>One square of the farm that is tilled. This is what a save keeps of it.</summary>
public sealed class FarmSquare
{
    public required int X { get; init; }
    public required int Y { get; init; }
    public string? Crop { get; set; }

    /// <summary>Day ends the crop has been wet for.</summary>
    public int Grown { get; set; }
    public bool Wet { get; set; }
}

/// <summary>The rules of the farm's ground: what grows wild on it, what a square lets the hero do, and what a night does to it.</summary>
public sealed class Farm
{
    /// <summary>Growth steps a crop is drawn in. The last is the ripe one.</summary>
    public const int Steps = 4;

    private readonly FarmData _data;
    private readonly char[][] _ground;
    private readonly Dictionary<(int X, int Y), FarmSquare> _tilled = new();

    public Farm(FarmData data)
    {
        _data = data;
        _ground = data.Ground.Select(row => row.ToCharArray()).ToArray();
        Layout = new(data, IsClear);
    }

    /// <summary>A tilled square changed.</summary>
    public event Action<FarmSquare>? Changed;

    /// <summary>A wild thing came up on a square.</summary>
    public event Action<int, int, string>? Grew;

    /// <summary>Squares from west to east and from north to south.</summary>
    public (int Wide, int Deep) Size => (_ground.Max(row => row.Length), _ground.Length);

    /// <summary>What the player put on the farm.</summary>
    public FarmLayout Layout { get; }

    public IEnumerable<FarmSquare> Tilled => _tilled.Values;

    /// <summary>Everything wild that stands on the farm, by its kind of spot.</summary>
    public IEnumerable<(int X, int Y, string Kind)> Wild
    {
        get
        {
            for (int y = 0; y < _ground.Length; y++)
                for (int x = 0; x < _ground[y].Length; x++)
                    if (_data.Wild.TryGetValue(_ground[y][x].ToString(), out string? kind)) yield return (x, y, kind);
        }
    }

    /// <summary>The tilled square there, or null.</summary>
    public FarmSquare? At(int x, int y) => _tilled.GetValueOrDefault((x, y));

    /// <summary>Whether something wild stands on the square.</summary>
    public bool IsWild(int x, int y) => _data.Wild.ContainsKey(Letter(x, y).ToString());

    /// <summary>Whether the square is water.</summary>
    public bool IsWater(int x, int y) => Letter(x, y) == FarmGround.Water;

    /// <summary>Whether the map keeps the square for itself, so nothing can ever be done there.</summary>
    public bool IsShut(int x, int y) => Letter(x, y) == FarmGround.Shut;

    /// <summary>Whether the square is open ground with nothing on it.</summary>
    public bool IsBare(int x, int y) => IsClear(x, y) && Layout.At(x, y) == null;

    /// <summary>Whether neither a wild thing nor tilled earth is in the way there.</summary>
    private bool IsClear(int x, int y) => Letter(x, y) is FarmGround.Open or FarmGround.Kept && At(x, y) == null;

    public bool IsRipe(FarmSquare square) => _data.Crop(square.Crop) is { } crop && square.Grown >= crop.WateredDays;

    /// <summary>The growth step to draw, 1 to <see cref="Steps"/>, or 0 with nothing sown.</summary>
    public int StepOf(FarmSquare square)
    {
        if (_data.Crop(square.Crop) is not { } crop) return 0;
        return IsRipe(square) ? Steps : 1 + Math.Min(Steps - 2, square.Grown * (Steps - 1) / crop.WateredDays);
    }

    /// <summary>What a tool does at a square.</summary>
    public FarmAction ActionOf(ToolData tool, int x, int y)
    {
        if (tool.Works.Contains(ToolWork.Till) && IsBare(x, y)) return FarmAction.Till;
        if (!tool.Works.Contains(ToolWork.Water)) return FarmAction.None;
        return IsWater(x, y) ? FarmAction.Fill : At(x, y) is { Wet: false } ? FarmAction.Water : FarmAction.None;
    }

    /// <summary>The wild thing on the square is gone.</summary>
    public void Clear(int x, int y)
    {
        if (_data.Wild.ContainsKey(Letter(x, y).ToString())) _ground[y][x] = FarmGround.Open;
    }

    public void Till(int x, int y)
    {
        if (!IsBare(x, y)) return;
        var square = _tilled[(x, y)] = new FarmSquare { X = x, Y = y };
        Changed?.Invoke(square);
    }

    public void Sow(FarmSquare square, CropData crop) => Change(square, s => (s.Crop, s.Grown) = (crop.Id, 0));

    public void Water(FarmSquare square) => Change(square, s => s.Wet = true);

    /// <summary>Take the ripe crop. The square stays tilled.</summary>
    public CropData? Harvest(FarmSquare square)
    {
        if (!IsRipe(square) || _data.Crop(square.Crop) is not { } crop) return null;
        Change(square, s => (s.Crop, s.Grown) = (null, 0));
        return crop;
    }

    /// <summary>A wet crop grows by a day, a dry one waits, the earth dries, and a few wild things come up.</summary>
    /// <param name="day">The day that ends. The same day grows the same things.</param>
    public void EndDay(int day)
    {
        foreach (var square in _tilled.Values.Where(s => s.Wet))
        {
            if (square.Crop != null && !IsRipe(square)) square.Grown++;
            Change(square, s => s.Wet = false);
        }
        var chance = new Random(day * 7919 + 17);
        foreach (var wild in _data.GrowsBack)
        {
            char letter = _data.Wild.First(w => w.Value == wild.Kind).Key[0];
            int have = _ground.Sum(row => row.Count(c => c == letter));
            for (int i = 0; i < wild.EachMorning && have < wild.Most; i++, have++)
                if (Free(chance) is (int x, int y)) Grow(x, y, letter);
        }
    }

    private (int X, int Y)? Free(Random chance)
    {
        for (int i = 0; i < 200; i++)
        {
            int y = chance.Next(_ground.Length), x = chance.Next(_ground[y].Length);
            if (_ground[y][x] == FarmGround.Open && IsBare(x, y)) return (x, y);
        }
        return null;
    }

    private void Grow(int x, int y, char letter)
    {
        _ground[y][x] = letter;
        Grew?.Invoke(x, y, _data.Wild[letter.ToString()]);
    }

    /// <summary>The wild things as rows of letters, for a save.</summary>
    public List<string> WildRows() => _ground.Select(row => new string(row.Select(c => _data.Wild.ContainsKey(c.ToString()) ? c : FarmGround.Open).ToArray())).ToList();

    /// <summary>Put back what a save kept. Ground the map has shut since then stays shut.</summary>
    /// <param name="shade">Whether the save knows the shade trees. In one that does not, they all stand.</param>
    public void Restore(IReadOnlyList<string> wild, IEnumerable<FarmSquare> tilled, bool shade)
    {
        for (int y = 0; y < Math.Min(wild.Count, _ground.Length); y++)
            for (int x = 0; x < Math.Min(wild[y].Length, _ground[y].Length); x++)
            {
                if (_ground[y][x] is FarmGround.Shut or FarmGround.Water || !shade && _ground[y][x] == FarmGround.Shade) continue;
                if (_data.Wild.ContainsKey(wild[y][x].ToString())) _ground[y][x] = wild[y][x];
                else Clear(x, y);
            }
        foreach (var square in tilled)
        {
            if (!IsBare(square.X, square.Y)) continue;
            square.Crop = _data.Crop(square.Crop)?.Id;
            _tilled[(square.X, square.Y)] = square;
            Changed?.Invoke(square);
        }
    }

    private char Letter(int x, int y) => y >= 0 && y < _ground.Length && x >= 0 && x < _ground[y].Length ? _ground[y][x] : FarmGround.Shut;

    private void Change(FarmSquare square, Action<FarmSquare> how)
    {
        how(square);
        Changed?.Invoke(square);
    }
}
