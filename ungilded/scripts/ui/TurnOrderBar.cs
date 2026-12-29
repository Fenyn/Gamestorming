using System;
using System.Collections.Generic;
using System.Linq;
using Ungilded.Combat;
using Godot;

namespace Ungilded.UI;

/// <summary>
/// The FFT combat timeline down the left edge: one portrait tile per combatant, numbered from the
/// current actor (1) onward, stacked bottom-up so the actor sits by the unit card. Each tile has a
/// team-coloured frame, a thin HP strip and up to two condition icons then "+N"; a "Round N" divider
/// marks where the order wraps. Rows past <see cref="MaxHeight"/>, or that a tall unit card leaves no room for, drop from the far end. Dead
/// combatants dim; a delayed combatant shows faded at the slot it returns to. The board plates carry
/// the same numbers (<see cref="Numbers"/>). Passive: the one thing it takes back is a click on a
/// tile offered as a Delay slot (<see cref="UnitView.IsPickable"/>), raised as <see cref="ChipPressed"/>.
/// </summary>
public partial class TurnOrderBar : VBoxContainer
{
    public event Action<int>? ChipPressed;

    /// <summary>A tile that is not a Delay pick was clicked: the combatant's id, to inspect it.</summary>
    public event Action<int>? UnitPressed;

    /// <summary>The "Auto" tag on a hero's tile was clicked: the hero's id, to stop its autobattle.</summary>
    public event Action<int>? AutoPressed;

    [Export] public PackedScene? ChipScene { get; set; }
    [Export] public ConditionIconSet? Icons { get; set; }
    [Export] public int MaxMarks { get; set; } = 3;
    [Export] public int MarkIconSize { get; set; } = 32;
    [Export] public float MaxHeight { get; set; } = 560;
    [Export] public float DividerHeight { get; set; } = 24;

    /// <summary>Stack the actor at the bottom and later turns above it, as FFT does.</summary>
    [Export] public bool BottomUp { get; set; } = true;

    /// <summary>The unit cards in the corner under the timeline. The timeline ends above the tallest one shown.</summary>
    [Export] public Control[] CardsBelow { get; set; } = [];

    /// <summary>Pixels kept free under the timeline, so cards up to that height never move it.</summary>
    [Export] public float RestBottom { get; set; } = 216;
    [Export] public float CardGap { get; set; } = 8;

    /// <summary>A card's height changed how many rows fit, so <see cref="Numbers"/> changed outside a render.</summary>
    public event Action? RowsRefitted;

    private IReadOnlyList<UnitView> _units = Array.Empty<UnitView>();
    private int _wrapIndex = -1, _nextRound;
    private float _fittedHeight;

    private readonly Dictionary<int, int> _numbers = new();

    /// <summary>Timeline number (1 = acting now) by combatant id, as last rendered.</summary>
    public IReadOnlyDictionary<int, int> Numbers => _numbers;

    private readonly Dictionary<int, int> _hps = new();

    /// <summary>HP each tile shows, by combatant id, as last rendered.</summary>
    public IReadOnlyDictionary<int, int> HpShown => _hps;
    [Export(PropertyHint.Range, "0,1,0.05")] public float DeadAlpha { get; set; } = 0.45f;
    [Export(PropertyHint.Range, "0,1,0.05")] public float DelayedAlpha { get; set; } = 0.7f;

    private const string DelayedPrefix = "~ ";

    private VBoxContainer _row = null!;

    public Control Row => _row;

    private Control _title = null!;

    /// <summary>The drawn timeline, heading included. The bar itself spans the screen height.</summary>
    public Rect2 ContentRect => _title.GetGlobalRect().Merge(_row.GetGlobalRect());

    /// <summary>The hover on the timeline's heading.</summary>
    public const string TitleTooltip = "Turn order. Each hero takes their own turn with 3 actions.";

    /// <summary>Hidden until the first render with combatants, so the intro shows no empty "Timeline".</summary>
    public override void _Ready()
    {
        _row = GetNode<VBoxContainer>("%Row");
        _title = GetNode<Control>("%Title");
        _title.TooltipText = TitleTooltip;
        Visible = false;
        foreach (var card in CardsBelow)
        {
            card.Resized += FitAboveCards;
            card.VisibilityChanged += FitAboveCards;
        }
        GetParentControl().Resized += FitAboveCards;
        FitAboveCards();
    }

    /// <summary>Height the rows may take between the heading and the cards below.</summary>
    private float RowsHeight => Math.Min(MaxHeight, GetParentAreaSize().Y + OffsetBottom - OffsetTop
        - _title.GetCombinedMinimumSize().Y - GetThemeConstant("separation"));

    private void FitAboveCards()
    {
        float bottom = RestBottom;
        foreach (var card in CardsBelow)
            if (card.IsVisibleInTree())
                bottom = Math.Max(bottom, GetParentAreaSize().Y - card.Position.Y + CardGap);
        OffsetBottom = -bottom;
        if (_units.Count > 0 && !Mathf.IsEqualApprox(RowsHeight, _fittedHeight)) Callable.From(Refit).CallDeferred();
    }

    private void Refit()
    {
        if (!IsInsideTree() || Mathf.IsEqualApprox(RowsHeight, _fittedHeight)) return;
        Render(_units, _wrapIndex, _nextRound);
        RowsRefitted?.Invoke();
    }

    /// <summary>The heading's hover text, for the spikes.</summary>
    public string TitleHover => _title.TooltipText;

    /// <param name="wrapIndex">Index in <paramref name="units"/> where the next round starts; -1 for none.</param>
    public void Render(IReadOnlyList<UnitView> units, int wrapIndex = -1, int nextRound = 0)
    {
        if (ChipScene == null)
        {
            GD.PushError("[TurnOrderBar] ChipScene is not assigned.");
            return;
        }

        (_units, _wrapIndex, _nextRound) = (units, wrapIndex, nextRound);
        _numbers.Clear();
        _hps.Clear();
        Visible = units.Count > 0;
        var rows = new List<Control>(units.Count + 1);
        for (int i = 0; i < units.Count; i++)
        {
            if (i == wrapIndex) rows.Add(Divider(nextRound));
            _numbers.TryAdd(units[i].Id, i + 1);
            _hps[units[i].Id] = units[i].Hp;
            rows.Add(ChipFor(units[i], i + 1));
        }
        if (BottomUp) rows.Reverse();
        Place(rows);
        Cap();
    }

    /// <summary>The condition icons on the combatant's row, or null when the row shows none.</summary>
    public Control? MarksFor(int id)
    {
        foreach (var row in _row.GetChildren().OfType<Control>())
            if (row.HasMeta(IdMeta) && row.GetMeta(IdMeta).AsInt32() == id
                && row.GetNode<Control>("%Marks") is { } marks && marks.IsVisibleInTree())
                return marks;
        return null;
    }

    /// <summary>The "Auto" tag on the combatant's tile, or null while the tile shows none.</summary>
    public Button? AutoTagFor(int id)
        => _row.GetChildren().OfType<Control>()
            .Where(row => row.HasMeta(IdMeta) && row.GetMeta(IdMeta).AsInt32() == id)
            .Select(row => row.GetNode<Button>("%AutoTag")).FirstOrDefault(tag => tag.Visible);

    /// <summary>The rows in turn order, nearest turn first, whichever way they stack.</summary>
    public IEnumerable<Control> RowsInTurnOrder()
    {
        var rows = _row.GetChildren().OfType<Control>();
        return BottomUp ? rows.Reverse() : rows;
    }

    /// <summary>Every tile made and still in use, with what it shows, including those <see cref="Cap"/> took
    /// off the timeline. Building one costs about 2 ms and a render changes one or two, so the rest stay.</summary>
    private readonly Dictionary<Control, (UnitView Unit, int Number)> _chips = new();

    /// <summary>The tile that already shows <paramref name="unit"/>, with its number and HP brought up to date, or a new one.</summary>
    private Control ChipFor(UnitView unit, int number)
    {
        foreach (var (chip, shown) in _chips)
        {
            if (!SameTile(shown.Unit, unit)) continue;
            if (shown.Number != number) chip.GetNode<Label>("%Number").Text = number.ToString();
            if (shown.Unit.Hp != unit.Hp) chip.GetNode<ProgressBar>("%HpBar").Value = Math.Clamp(unit.Hp, 0, Math.Max(1, unit.MaxHp));
            _chips[chip] = (unit, number);
            return chip;
        }
        var made = Chip(unit, number);
        _chips[made] = (unit, number);
        return made;
    }

    private static bool SameTile(UnitView a, UnitView b)
        => a.Id == b.Id && a with { Conditions = b.Conditions, Hp = b.Hp } == b && a.Conditions.SequenceEqual(b.Conditions);

    /// <summary>Show <paramref name="rows"/> in this order and free every other row.</summary>
    private void Place(List<Control> rows)
    {
        foreach (var old in _row.GetChildren().OfType<Control>().Union(_chips.Keys).Except(rows).ToList()) Drop(old);
        for (int i = 0; i < rows.Count; i++)
        {
            if (rows[i].GetParent() == null) _row.AddChild(rows[i]);
            if (rows[i].GetIndex() != i) _row.MoveChild(rows[i], i);
        }
    }

    private void Drop(Control row)
    {
        _chips.Remove(row);
        if (row.GetParent() == _row) _row.RemoveChild(row);
        row.QueueFree();
    }

    /// <summary>Tiles off the timeline have no parent to free them.</summary>
    public override void _ExitTree()
    {
        foreach (var chip in _chips.Keys.Where(chip => chip.GetParent() == null).ToList()) Drop(chip);
    }

    private Control Chip(UnitView unit, int number)
    {
        var chip = ChipScene!.Instantiate<Control>();
        chip.SetMeta(IdMeta, unit.Id);
        chip.GetNode<PanelContainer>("%Frame").ThemeTypeVariation = unit.IsCurrent ? ThemeNames.TurnChipActive
            : unit.IsPickable ? ThemeNames.TurnChipPick
            : unit.IsDelayed ? ThemeNames.TurnChipDelayed
            : unit.IsAlly ? ThemeNames.TurnChipAlly : ThemeNames.TurnChipEnemy;

        var numberLabel = chip.GetNode<Label>("%Number");
        numberLabel.Text = number.ToString();
        numberLabel.ThemeTypeVariation = unit.IsAlly ? ThemeNames.TimelineNumberAlly : ThemeNames.TimelineNumberEnemy;
        chip.GetNode<TextureRect>("%Portrait").Texture = UnitPortraits.For(unit.HeroId, unit.SpriteFolder);
        // Enemies keep the letter the log and the cards use, so "Goblin C" can be found on the timeline.
        chip.GetNode<Control>("%LetterBadge").Visible = !unit.IsAlly && unit.Letter.Length > 0;
        chip.GetNode<Label>("%Letter").Text = unit.Letter;

        string name = unit.Letter.Length > 0 && unit.BaseName.Length > 0 ? $"{unit.BaseName} {unit.Letter}" : unit.Name;
        var label = chip.GetNode<Label>("%Label");
        label.Text = unit.IsDelayed ? $"{DelayedPrefix}{name}" : name;

        var hpBar = chip.GetNode<ProgressBar>("%HpBar");
        hpBar.ThemeTypeVariation = unit.IsAlly ? ThemeNames.HpBarAlly : ThemeNames.HpBarEnemy;
        int maxHp = Math.Max(1, unit.MaxHp);
        hpBar.MaxValue = maxHp;
        hpBar.Value = Math.Clamp(unit.Hp, 0, maxHp);

        AddMarks(chip.GetNode<HBoxContainer>("%Marks"), unit.Conditions, ThemeNames.ChipLabel);

        var auto = chip.GetNode<Button>("%AutoTag");
        auto.Visible = unit.Autobattle;
        // While the tile is a Delay pick, the whole tile takes the click.
        if (unit.IsPickable) auto.MouseFilter = MouseFilterEnum.Ignore;
        int heroId = unit.Id;
        auto.Pressed += () => AutoPressed?.Invoke(heroId);

        if (unit.IsDead || unit.IsDelayed) chip.Modulate = Faded(unit.IsDead ? DeadAlpha : DelayedAlpha);
        chip.MouseFilter = MouseFilterEnum.Pass;
        string turn = unit.Head switch { 0 => name, 1 => $"{name}, first head", _ => $"{name}, second head" };
        chip.TooltipText = string.Join("\n", new[] { turn }.Concat(unit.Conditions.Select(c => c.Label)));

        if (unit.IsPickable)
        {
            chip.MouseFilter = MouseFilterEnum.Stop;
            chip.MouseDefaultCursorShape = CursorShape.PointingHand;
            chip.TooltipText = $"Delay until after {unit.Name}";
            int id = unit.Id;
            chip.GuiInput += @event =>
            {
                if (@event is not InputEventMouseButton { Pressed: true, ButtonIndex: MouseButton.Left }
                    && !@event.IsActionPressed(InputNames.UiAccept)) return;
                chip.AcceptEvent();
                ChipPressed?.Invoke(id);
            };
            WirePick(chip);
        }
        else
        {
            int id = unit.Id;
            chip.GuiInput += @event =>
            {
                if (@event is not InputEventMouseButton { Pressed: true, ButtonIndex: MouseButton.Left }) return;
                chip.AcceptEvent();
                UnitPressed?.Invoke(id);
            };
        }
        return chip;
    }

    /// <summary>The first <see cref="MaxMarks"/> conditions as badges, the rest as "+N". The row's hover lists them all.</summary>
    private void AddMarks(HBoxContainer marks, IReadOnlyList<ConditionMarkView> conditions, StringName textVariation)
        => ConditionMarkRow.Fill(marks, conditions, Icons, MaxMarks, MarkIconSize, textVariation);

    /// <summary>The round divider. It carries a %Label like a tile so row readers treat both alike.</summary>
    private Control Divider(int round)
    {
        var label = new Label
        {
            Name = "Label",
            UniqueNameInOwner = true,
            Text = $"Round {round}",
            ThemeTypeVariation = ThemeNames.HintLabel,
            CustomMinimumSize = new Vector2(0, DividerHeight),
            VerticalAlignment = VerticalAlignment.Center,
            MouseFilter = MouseFilterEnum.Ignore,
        };
        var divider = new MarginContainer { MouseFilter = MouseFilterEnum.Ignore };
        divider.AddChild(label);
        label.Owner = divider;
        return divider;
    }

    /// <summary>Drop the farthest turns until the list fits: the top rows when stacking bottom-up.</summary>
    private void Cap()
    {
        _fittedHeight = RowsHeight;
        while (_row.GetChildCount() > 1 && _row.GetCombinedMinimumSize().Y > _fittedHeight)
        {
            RemoveRow(BottomUp ? 0 : _row.GetChildCount() - 1);
        }
        // A divider with no turns past it announces a round the list no longer shows.
        int edge = BottomUp ? 0 : _row.GetChildCount() - 1;
        if (_row.GetChildCount() > 1 && _row.GetChild(edge) is MarginContainer) RemoveRow(edge);
    }

    private const string IdMeta = "combatant_id";

    private void RemoveRow(int index)
    {
        var row = _row.GetChild<Control>(index);
        if (row.HasMeta(IdMeta) && _chips.TryGetValue(row, out var shown) && _numbers.GetValueOrDefault(shown.Unit.Id) == shown.Number)
            _numbers.Remove(shown.Unit.Id);
        if (_chips.ContainsKey(row)) _row.RemoveChild(row);
        else Drop(row);
    }

    private static Color Faded(float alpha) => new Color(1, 1, 1, alpha);
}
