using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using Ungilded.Combat;

namespace Ungilded.Dev;

/// <summary>Lists the abilities of the chosen creature as buttons, with the controls of the running brawl.</summary>
public partial class BrawlFightPanel : Control
{
    public event Action<ICharacter, BrawlAbility, ICharacter, BrawlRolls>? AbilityPressed;
    public event Action<ICharacter, ICharacter>? HoldPressed;
    public event Action<ICharacter>? KillPressed;
    public event Action? RestartPressed;
    public event Action? PartiesPressed;
    public event Action? OptionsChanged;

    [Export] public string[] KindNames { get; set; } = Array.Empty<string>();
    /// <summary>Hover text for each <see cref="BrawlCue"/>.</summary>
    [Export] public string[] CueHints { get; set; } = Array.Empty<string>();

    private readonly List<Button> _abilityButtons = new();
    private List<ICharacter> _creatures = new(), _targets = new();
    private OptionButton _creature = null!, _target = null!, _rolls = null!;
    private Container _list = null!;
    private Button _template = null!, _hold = null!, _kill = null!, _collapse = null!;
    private Label _heading = null!, _status = null!;
    private CheckBox _act = null!, _undying = null!;
    private CombatSession? _session;

    public bool CreaturesAct => _act.ButtonPressed;
    public bool NobodyDies => _undying.ButtonPressed;
    public ICharacter? Creature => _creature.Selected >= 0 && _creature.Selected < _creatures.Count ? _creatures[_creature.Selected] : null;
    private ICharacter? Target => _target.Selected >= 0 && _target.Selected < _targets.Count ? _targets[_target.Selected] : null;
    public string Status { get => _status.Text; set => _status.Text = value; }

    public override void _Ready()
    {
        _creature = GetNode<OptionButton>("%Creature");
        _target = GetNode<OptionButton>("%Target");
        _rolls = GetNode<OptionButton>("%Rolls");
        _list = GetNode<Container>("%Abilities");
        _template = GetNode<Button>("%AbilityTemplate");
        _heading = GetNode<Label>("%KindTemplate");
        _status = GetNode<Label>("%Status");
        _hold = GetNode<Button>("%Hold");
        _kill = GetNode<Button>("%Kill");
        _collapse = GetNode<Button>("%Collapse");
        _act = GetNode<CheckBox>("%CreaturesAct");
        _undying = GetNode<CheckBox>("%NobodyDies");
        var body = GetNode<Control>("%Body");

        _creature.ItemSelected += _ => { ListTargets(); ListAbilities(); };
        _hold.Pressed += () => { if (Creature is { } c && Target is { } t) HoldPressed?.Invoke(c, t); };
        _kill.Pressed += () => { if (Creature is { } c) KillPressed?.Invoke(c); };
        GetNode<Button>("%Restart").Pressed += () => RestartPressed?.Invoke();
        GetNode<Button>("%Parties").Pressed += () => PartiesPressed?.Invoke();
        _act.Toggled += _ => OptionsChanged?.Invoke();
        _undying.Toggled += _ => OptionsChanged?.Invoke();
        _collapse.Pressed += () => { body.Visible = !body.Visible; _collapse.Text = body.Visible ? "Hide" : "Show"; ResetSize(); };
    }

    public void Bind(CombatSession session)
    {
        _session = session;
        _status.Text = "";
        Refresh();
    }

    /// <summary>Drops the dead and adds whoever joined. The chosen creature and target stay chosen while they live.</summary>
    public void Refresh()
    {
        if (_session == null) return;
        var kept = Creature;
        _creatures = _session.Team2.Concat(_session.Team1).Where(c => c.CreatureStats != null && !c.Health.IsDead).ToList();
        _creature.Clear();
        foreach (var creature in _creatures) _creature.AddItem(NameOf(creature));
        if (_creatures.Count > 0) _creature.Select(Math.Max(0, _creatures.IndexOf(kept!)));
        ListTargets();
        if (kept == null || Creature != kept || _abilityButtons.Count == 0) ListAbilities();
    }

    public void SetReady(bool ready)
    {
        foreach (var button in _abilityButtons) button.Disabled = !ready;
        _hold.Disabled = _kill.Disabled = !ready || Creature == null;
    }

    public string NameOf(ICharacter unit)
    {
        string letter = _session?.Letters.LetterFor(unit) ?? "";
        return letter.Length > 0 && !unit.Name.EndsWith(" " + letter) ? $"{unit.Name} {letter}" : unit.Name;
    }

    private void ListTargets()
    {
        var kept = Target;
        _target.Clear();
        _targets = _session!.Team1.Concat(_session.Team2).Where(c => Creature != null && c.TeamId != Creature.TeamId && !c.Health.IsDead).ToList();
        foreach (var target in _targets) _target.AddItem(NameOf(target));
        if (_targets.Count > 0) _target.Select(Math.Max(0, _targets.IndexOf(kept!)));
    }

    private void ListAbilities()
    {
        foreach (var child in _list.GetChildren()) { _list.RemoveChild(child); child.QueueFree(); }
        _abilityButtons.Clear();
        if (Creature is not { } creature) return;
        var abilities = _session!.Query(() => BrawlAbilities.Of(creature));
        foreach (var group in abilities.GroupBy(a => a.Kind))
        {
            var heading = (Label)_heading.Duplicate();
            heading.Text = KindNames[(int)group.Key];
            heading.Show();
            _list.AddChild(heading);
            foreach (var ability in group) _list.AddChild(ButtonFor(ability));
        }
    }

    private Button ButtonFor(BrawlAbility ability)
    {
        var button = (Button)_template.Duplicate();
        button.Text = ability.Name;
        button.Show();
        if (ability.Kind == BrawlAbilityKind.Passive)
        {
            button.Disabled = true;
            return button;
        }
        button.TooltipText = CueHints[(int)ability.Cue];
        button.Pressed += () =>
        {
            if (Creature is { } c && Target is { } t) AbilityPressed?.Invoke(c, ability, t, (BrawlRolls)_rolls.Selected);
        };
        _abilityButtons.Add(button);
        return button;
    }
}
