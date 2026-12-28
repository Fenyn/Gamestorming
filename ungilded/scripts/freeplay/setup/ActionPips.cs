using System.Linq;
using Godot;

namespace Ungilded.Freeplay.Setup;

/// <summary>The action cost of an option: a diamond for each action, or a turned arrow for a reaction.</summary>
public partial class ActionPips : Control
{
    [Export] public int Cell { get; set; } = 2;
    [Export] public int DiamondCells { get; set; } = 9;
    [Export] public int GapCells { get; set; } = 1;
    /// <summary>The width of the dash between the fewest and the most actions.</summary>
    [Export] public int DashCells { get; set; } = 6;

    private static readonly string[] Arrow = ["..XXXXX..", ".XX...XX.", "XX.....XX", ".......XX", "...X..XX.", "..XXXXX..", ".XXXXX...", "..XX.....", "...X....."];

    /// <summary>The cost shown until <see cref="Show"/> sets another.</summary>
    [Export] public int Actions { get; set; }

    private SetupCost? _cost;
    private Color _tint = Colors.White;
    [Export] public Color Tint { get => _tint; set { _tint = value; QueueRedraw(); } }

    public override void _Ready() { if (Actions > 0) Show(new SetupCost(Actions)); }

    public void Show(SetupCost? cost)
    {
        _cost = cost;
        Visible = cost != null;
        CustomMinimumSize = new Vector2(cost == null ? 0 : cost.Reaction ? DiamondCells : Wide(cost.Actions) + (cost.Most > 0 ? DashCells + Wide(cost.Most) : 0), DiamondCells) * Cell;
        QueueRedraw();
    }

    private int Wide(int diamonds) => diamonds * DiamondCells + (diamonds - 1) * GapCells;

    public override void _Draw()
    {
        if (_cost == null) return;
        float top = Mathf.Floor((Size.Y - DiamondCells * Cell) / 2);
        if (_cost.Reaction)
        {
            foreach (var (row, y) in Arrow.Select((row, y) => (row, y)))
                for (int x = 0; x < row.Length; x++) if (row[x] == 'X') Fill(x, y, 1);
            return;
        }
        int half = DiamondCells / 2;
        Diamonds(_cost.Actions, 0);
        if (_cost.Most == 0) return;
        Fill(Wide(_cost.Actions) + 1, half, DashCells - 2);
        Diamonds(_cost.Most, Wide(_cost.Actions) + DashCells);

        void Diamonds(int count, int from)
        {
            for (int n = 0; n < count; n++)
                for (int y = 0; y < DiamondCells; y++)
                {
                    int reach = half - Mathf.Abs(y - half);
                    Fill(from + n * (DiamondCells + GapCells) + half - reach, y, reach * 2 + 1);
                }
        }

        void Fill(int x, int y, int width) => DrawRect(new Rect2(x * Cell, top + y * Cell, width * Cell, Cell), Tint);
    }
}
