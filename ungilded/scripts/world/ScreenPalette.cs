using PF2e.Grid;

namespace Ungilded.World;

/// <summary>
/// Item ids of <c>assets/world/screen_palette.tres</c>, the MeshLibrary a field screen's GridMap is
/// painted with, and the GridMap orientations a ramp may take. Mirrors the palette table in
/// <c>engineering/screens.md</c>; change both together.
/// </summary>
public static class ScreenPalette
{
    public const int Floor = 0;
    public const int Wall = 1;
    public const int Pillar = 2;
    public const int Channel = 3;
    public const int Sludge = 4;
    public const int Bridge = 5;
    public const int Ramp = 6;

    /// <summary>Open-air items: a worn dirt road, a stone floor, a rock, a stone column and a flower patch.</summary>
    public const int Road = 7;
    public const int Paving = 8;
    public const int Rock = 9;
    public const int Column = 10;
    public const int Flowers = 11;

    /// <summary>Item names, index for index with the ids.</summary>
    public static readonly string[] Names = { "floor", "wall", "pillar", "channel", "sludge", "bridge", "ramp", "road", "paving", "rock", "column", "flowers" };

    /// <summary>GridMap orientation of a ramp whose high edge faces north (−Z).</summary>
    public const int RampHighNorth = 0;

    /// <summary>GridMap orientation of a ramp whose high edge faces east (+X).</summary>
    public const int RampHighEast = 22;

    /// <summary>GridMap orientation of a ramp whose high edge faces south (+Z).</summary>
    public const int RampHighSouth = 10;

    /// <summary>GridMap orientation of a ramp whose high edge faces west (−X).</summary>
    public const int RampHighWest = 16;

    /// <summary>Layout corner units per GridMap cell level: a cell is 0.25 m tall, a corner unit
    /// 0.125 m.</summary>
    public const int CornerUnitsPerLevel = 2;

    /// <summary>How far a field channel's water sits below its bank, corner units (0.5 m): deeper
    /// than a battle board's (<see cref="Ungilded.Content.SewerBoard.ChannelRecessUnits"/>), so the
    /// party cannot wade it and crosses on planks.</summary>
    public const int ChannelRecessUnits = 4;

    /// <summary>How far a ramp's high edge stands above its low edge: one PF2e elevation.</summary>
    public const int RampRiseUnits = TileCornerHeights.UnitsPerElevation;
}
