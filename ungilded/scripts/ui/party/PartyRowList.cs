using System;
using System.Collections.Generic;
using Godot;

namespace Ungilded.UI;

/// <summary>A column of <see cref="PartyRow"/>s with one lit. The mouse lights the row under it while
/// <see cref="Active"/>, and a click chooses at any time. The bar behind the lit row glides to the next one, and
/// <see cref="Enter"/> brings the rows in one after another.</summary>
public partial class PartyRowList : VBoxContainer
{
    private static readonly StringName Bar = "PartyRowBar", RestBar = "PartyRowRest", Panel = "panel";

    [Export] public PackedScene RowScene { get; set; } = null!;
    /// <summary>Show the lit row as an outline while another list is <see cref="Active"/>.</summary>
    [Export] public bool RestsWhenIdle { get; set; }

    public event Action<int>? Lit;
    public event Action<int>? Chosen;

    private readonly List<PartyRow> _rows = new();
    private Tween? _glide, _entering;
    private Rect2 _bar;
    private bool _active = true;
    /// <summary>Seconds since the rows began to come in. Negative once they all stand in place.</summary>
    private float _entered = -1f;

    public int Index { get; private set; }
    public bool Active { get => _active; set { _active = value; PaintLit(); QueueRedraw(); } }
    public IReadOnlyList<PartyRow> Rows => _rows;

    public override void _Ready() => SortChildren += OnSorted;

    /// <summary>Rebuild the rows and light <paramref name="index"/>, or the nearest row to it.</summary>
    public void SetRows(int count, Action<PartyRow, int> fill, int index = 0)
    {
        foreach (var row in _rows)
        {
            RemoveChild(row);
            row.QueueFree();
        }
        _rows.Clear();
        for (int i = 0; i < count; i++)
        {
            int at = i;
            var row = RowScene.Instantiate<PartyRow>();
            AddChild(row);
            fill(row, i);
            row.MouseEntered += () => { if (Active) Light(at); };
            row.Pressed += () => { Light(at); Chosen?.Invoke(at); };
            _rows.Add(row);
        }
        _glide?.Kill();
        Light(Math.Clamp(index, 0, Math.Max(0, count - 1)), glide: false);
        QueueRedraw();
    }

    public void Light(int index) => Light(index, glide: true);

    private void Light(int index, bool glide)
    {
        bool moved = index != Index;
        Index = index;
        PaintLit();
        if (glide && moved && index < _rows.Count) Glide();
        if (index < _rows.Count) Lit?.Invoke(index);
    }

    private bool Resting => RestsWhenIdle && !_active;

    private void PaintLit()
    {
        for (int i = 0; i < _rows.Count; i++) _rows[i].Lit = i == Index && !Resting;
    }

    private void Glide()
    {
        var from = _bar;
        _glide?.Kill();
        _glide = CreateTween().SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.Out);
        _glide.TweenMethod(Callable.From<float>(share =>
        {
            if (Index < _rows.Count) SetBar(new Rect2(from.Position.Lerp(Place(Index).Position, share), from.Size.Lerp(Place(Index).Size, share)));
        }), 0f, 1f, MenuMotion.Seconds(this, "glide"));
    }

    /// <summary>Bring the rows in from the left, each a little after the one above it.</summary>
    public void Enter()
    {
        _entering?.Kill();
        float last = Math.Max(0, _rows.Count - 1) * MenuMotion.Seconds(this, "stagger") + MenuMotion.Seconds(this, "slide");
        _entering = CreateTween();
        _entering.TweenMethod(Callable.From<float>(PlaceRows), 0f, last, last);
        _entering.TweenCallback(Callable.From(() => PlaceRows(-1f)));
        PlaceRows(0f);
    }

    private void PlaceRows(float entered)
    {
        _entered = entered;
        for (int i = 0; i < _rows.Count; i++)
        {
            float share = entered < 0 ? 1f : Mathf.Clamp((entered - i * MenuMotion.Seconds(this, "stagger")) / MenuMotion.Seconds(this, "slide"), 0f, 1f);
            float left = 1f - share;
            _rows[i].Position = new Vector2(-MenuMotion.Pixels(this, "row_pixels") * left * left * left, _rows[i].Position.Y);
            _rows[i].Modulate = new Color(1, 1, 1, share);
        }
    }

    /// <summary>The container has put the rows at the left edge, so a row still coming in goes back to its step.</summary>
    private void OnSorted()
    {
        if (_entered >= 0) PlaceRows(_entered);
        if (Index < _rows.Count && _glide?.IsRunning() != true) SetBar(Place(Index));
    }

    private Rect2 Place(int row) => new(0, _rows[row].Position.Y, Size.X, _rows[row].Size.Y);

    private void SetBar(Rect2 place)
    {
        _bar = place;
        QueueRedraw();
    }

    public override void _Draw()
    {
        if (Index < _rows.Count) DrawStyleBox(GetThemeStylebox(Panel, Resting ? RestBar : Bar), _bar);
    }

    /// <summary>Light the next row that way, from the last round to the first.</summary>
    public void Step(int by)
    {
        if (_rows.Count > 0) Light(Mathf.PosMod(Index + by, _rows.Count));
    }

    public void Choose()
    {
        if (Index < _rows.Count) Chosen?.Invoke(Index);
    }
}
