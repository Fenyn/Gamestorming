using System;
using System.Collections.Generic;
using Godot;
using PF2e.Core;

namespace Ungilded.UI;

/// <summary>
/// The party on the menu: the pointed-at hero stands in front, large and lit, and the others stand
/// behind, smaller and dark. Pointing at another hero swaps them. Holds one to four heroes: a pair
/// uses <see cref="Pair"/>, three or four use <see cref="Crowd"/> with the plates in one row.
/// </summary>
public partial class PartyStage : Control
{
    [Export] public PackedScene FigureScene { get; set; } = null!;
    [Export] public PartyStageLayout Pair { get; set; } = null!;
    [Export] public PartyStageLayout Crowd { get; set; } = null!;
    [Export] public float CentreX { get; set; }
    /// <summary>The first hero's place beside a wide page, and the furthest right that any hero stands.</summary>
    [Export] public float BesideX { get; set; }
    [Export] public float MostX { get; set; }
    [Export] public float BackShade { get; set; }
    [Export] public float BackPlateAlpha { get; set; }

    public event Action<int>? Hovered;
    public event Action<int>? Clicked;

    private readonly List<PartyFigure> _figures = new();

    private bool _frontPlate = true, _beside;

    /// <summary>False on a page that shows the pointed-at hero's HP itself.</summary>
    public bool FrontPlate { set { _frontPlate = value; HidePlate(); } }

    /// <summary>True on a wide page: the row moves right, and closes up where it would leave the screen.</summary>
    public bool Beside
    {
        set
        {
            if (_beside == value) return;
            _beside = value;
            Point(Index);
        }
    }

    public int Index { get; private set; }
    public IReadOnlyList<PartyFigure> Figures => _figures;
    public ICharacter Pointed => _figures[Index].Hero;

    public void SetParty(IReadOnlyList<ICharacter> party)
    {
        foreach (var figure in _figures)
        {
            RemoveChild(figure);
            figure.QueueFree();
        }
        _figures.Clear();
        for (int i = 0; i < party.Count; i++)
        {
            int at = i;
            var figure = FigureScene.Instantiate<PartyFigure>();
            AddChild(figure);
            figure.SetHero(party[i]);
            figure.Hovered += () => Hovered?.Invoke(at);
            figure.Clicked += () => Clicked?.Invoke(at);
            _figures.Add(figure);
        }
        Point(0, animate: false);
        ShowPlates();
    }

    /// <summary>Bring the figures in from the right, the front one first.</summary>
    public void Enter()
    {
        for (int i = 0; i < _figures.Count; i++) _figures[i].Enter(Math.Abs(i - Index));
    }

    /// <summary>Bring hero <paramref name="index"/> to the front.</summary>
    public void Point(int index, bool animate = true)
    {
        Index = index;
        var layout = _figures.Count > 2 ? Crowd : Pair;
        float first = CentreX - (_figures.Count - 1) / 2f * layout.Spacing, spacing = layout.Spacing;
        if (_beside && first < BesideX)
        {
            first = BesideX;
            spacing = Math.Min(spacing, (MostX - first) / Math.Max(1, _figures.Count - 1));
        }
        float plate = Math.Min(layout.PlateWidth, spacing);
        for (int i = 0; i < _figures.Count; i++)
        {
            bool front = i == index;
            float x = first + i * spacing;
            float plateX = front ? x : x + Math.Sign(i - index) * layout.BackPlateNudge;
            _figures[i].Place(new FigureSpot(
                new Vector2(x, front ? layout.FrontFeet : layout.BackFeet),
                front ? layout.FrontScale : layout.BackScale,
                front ? 1f : BackShade,
                new Vector2(plateX, front ? layout.FrontPlateTop : layout.BackPlateTop),
                plate, front ? 1f : BackPlateAlpha), animate);
            _figures[i].Plate.Lit = front;
        }
        if (_figures.Count > 0) MoveChild(_figures[index], -1);
        HidePlate();
    }

    private void HidePlate()
    {
        for (int i = 0; i < _figures.Count; i++) _figures[i].Plate.Visible = _frontPlate || i != Index;
    }

    public void ClearPops()
    {
        foreach (var figure in _figures) figure.ClearPop();
    }

    /// <summary>Draw every plate and pose from the live heroes.</summary>
    /// <param name="gain">HP an item can restore to a hero.</param>
    /// <param name="count">An item count to show in place of "HP".</param>
    /// <param name="mark">A word at the end of a hero's name row.</param>
    public void ShowPlates(Func<int, int>? gain = null, Texture2D? icon = null, Func<int, string?>? count = null, Func<int, string>? mark = null)
    {
        for (int i = 0; i < _figures.Count; i++)
        {
            _figures[i].RefreshPose();
            _figures[i].Plate.Show(_figures[i].Hero, gain?.Invoke(i) ?? 0, icon, count?.Invoke(i), mark?.Invoke(i) ?? "");
        }
    }
}
