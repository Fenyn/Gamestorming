using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using Ungilded.Content;
using Ungilded.Freeplay;
using Ungilded.Story;

namespace Ungilded.UI;

/// <summary>One hero gains a level: a feat to choose on each step, the choices together, then the new numbers.</summary>
public partial class PartyLevelPage : Control
{
    private enum Stage { Choosing, Review, Gained }

    private const string ReviewStep = "Review";

    [Export] public PackedScene NumberScene { get; set; } = null!;
    [Export] public int MostRows { get; set; }
    [Export] public float RowHeight { get; set; }

    /// <summary>The hero has the level.</summary>
    public event Action? Gained;

    private readonly List<LevelPick> _picks = new();
    private readonly List<string> _slots = new();
    private RollLabel _numeral = null!;
    private Label _fact = null!, _was = null!;
    private Control _from = null!;
    private StepTrack _track = null!;
    private AccentRule _accent = null!;
    private Control _choicePanel = null!, _numbersPanel = null!;
    private RowScroll _scroll = null!;
    private VBoxContainer _numbers = null!;
    private ICharacter _hero = null!;
    private HeroLevels _levels = null!;
    private IReadOnlyList<FreeplayOption> _options = Array.Empty<FreeplayOption>();
    private Stage _stage;

    public PartyHeader Header { get; private set; } = null!;
    public PartyRowList List { get; private set; } = null!;
    public bool Choosing => _stage == Stage.Choosing;
    public bool Done => _stage == Stage.Gained;
    /// <summary>The step on the page, by name.</summary>
    public string Step => Choosing ? _slots[_picks.Count] : _stage.ToString();
    public IReadOnlyList<FreeplayOption> Options => _options;
    public string NumeralText => _numeral.Target;
    public IEnumerable<string> Lines => _numbers.GetChildren().OfType<GearNumberRow>().Where(r => r.Visible).Select(r => $"{r.Label} {r.Shown}");

    public override void _Ready()
    {
        Header = GetNode<PartyHeader>("%LevelHeader");
        List = GetNode<PartyRowList>("%FeatRows");
        _numeral = GetNode<RollLabel>("%Numeral");
        _was = GetNode<Label>("%WasLevel");
        _from = GetNode<Control>("%From");
        _fact = GetNode<Label>("%FeatFact");
        _track = GetNode<StepTrack>("%Track");
        _accent = GetNode<AccentRule>("%LevelAccent");
        _choicePanel = GetNode<Control>("%FeatChoices");
        _numbersPanel = GetNode<Control>("%LevelNumbersPanel");
        _numbers = GetNode<VBoxContainer>("%LevelNumbers");
        _scroll = GetNode<RowScroll>("%FeatScroll");
        List.Lit += i =>
        {
            _fact.Text = i < _options.Count ? _options[i].Description : "";
            _scroll.Reveal(i);
        };
    }

    public void Enter()
    {
        MenuMotion.SlideIn(GetNode<Control>("%LevelHead"));
        MenuMotion.SlideIn(_choicePanel, 2);
        List.Enter();
    }

    /// <summary>Start on the hero's next level.</summary>
    public void Show(ICharacter hero, HeroLevels levels)
    {
        (_hero, _levels) = (hero, levels);
        _picks.Clear();
        _slots.Clear();
        _slots.AddRange(levels.Slots());
        _was.Text = $"{levels.Level}";
        _from.Show();
        _numeral.Set($"{levels.Level + 1}", roll: false);
        _accent.Clear();
        ShowStep();
    }

    /// <summary>Take the lit feat, or the level once every feat is chosen. False when the hero already has it.</summary>
    public bool Accept()
    {
        if (Done) return false;
        if (_stage == Stage.Review) Gain();
        else
        {
            if (List.Index >= _options.Count) return true;
            _picks.Add(new() { Level = _levels.Level + 1, Slot = _slots[_picks.Count], Option = _options[List.Index].Id });
            ShowStep();
            Turn();
        }
        return true;
    }

    /// <summary>Go back one choice, with the old one lit. False on the first.</summary>
    public bool StepBack()
    {
        if (Done || _picks.Count == 0) return false;
        string was = _picks[^1].Option;
        _picks.RemoveAt(_picks.Count - 1);
        ShowStep();
        List.Light(Math.Max(0, _options.ToList().FindIndex(o => o.Id == was)));
        Turn();
        return true;
    }

    private void Turn()
    {
        MenuMotion.SlideIn(Choosing ? _choicePanel : _numbersPanel);
        if (Choosing) List.Enter();
    }

    private void ShowStep()
    {
        _stage = _picks.Count < _slots.Count ? Stage.Choosing : Stage.Review;
        _choicePanel.Visible = Choosing;
        _numbersPanel.Visible = !Choosing;
        _accent.Reach(_track.Show(_slots.Append(ReviewStep).ToList(), _picks.Count) / _accent.Size.X);
        if (Choosing) ShowOptions();
        else ShowRows(_picks.Count, (row, i) => row.ShowValue(_picks[i].Slot, FreeplayOptions.Find(_picks[i].Option).Name, roll: false));
    }

    private void ShowOptions()
    {
        _options = _levels.Options(_slots[_picks.Count], _picks);
        _scroll.Fit(_options.Count, MostRows, RowHeight);
        bool mixed = _options.Select(o => o.Level).Distinct().Count() > 1;
        List.SetRows(_options.Count, (row, i) =>
        {
            row.Text = _options[i].Name;
            row.CountText = mixed ? $"Level {_options[i].Level}" : "";
        });
    }

    private void Gain()
    {
        var was = LevelReading.Of(_hero);
        _levels.Take(_picks);
        _stage = Stage.Gained;
        var changes = LevelReading.Changes(was, LevelReading.Of(_hero));
        ShowRows(changes.Count, (row, i) =>
        {
            row.ShowValue(changes[i].Label, changes[i].Was, roll: false);
            row.ShowChange(changes[i], roll: true);
        });
        _track.Show(Array.Empty<string>(), 0);
        _from.Hide();
        MenuMotion.Punch(_numeral, "burst_percent");
        _accent.Wipe();
        Turn();
        Gained?.Invoke();
    }

    private void ShowRows(int count, Action<GearNumberRow, int> fill)
    {
        for (int i = _numbers.GetChildCount(); i < count; i++) _numbers.AddChild(NumberScene.Instantiate());
        for (int i = 0; i < _numbers.GetChildCount(); i++)
        {
            var row = _numbers.GetChild<GearNumberRow>(i);
            row.Visible = i < count;
            if (row.Visible) fill(row, i);
        }
        // A shorter list must not keep the last one's height.
        _numbersPanel.Size = new Vector2(_numbersPanel.Size.X, 0);
    }
}
