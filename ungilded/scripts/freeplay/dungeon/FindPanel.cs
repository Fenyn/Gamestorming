using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;
using Ungilded.Terrain;
using Ungilded.UI;

namespace Ungilded.Freeplay;

/// <summary>What a hazard changes in the choice.</summary>
/// <param name="Able">A hero can try a skill on it.</param>
/// <param name="CanSetOff">The party can set it off from a distance.</param>
public sealed record HazardOffer(Func<PF2eCharacter, Skill, bool> Able, bool CanSetOff);

/// <summary>The choice of who tries which skill on a find or a hazard, and the roll that comes of it.</summary>
public partial class FindPanel : CanvasLayer
{
    [Export] public PackedScene CellScene { get; set; } = null!;
    [Export] public PackedScene HeadScene { get; set; } = null!;

    /// <summary>Pixels between the choice and the side of the screen.</summary>
    [Export] public float SideMargin { get; set; } = 72f;

    private Control _box = null!;
    private Label _name = null!, _dc = null!;
    private Button _setOff = null!;
    private GridContainer _grid = null!;

    public DiceRollPanel Dice { get; private set; } = null!;

    /// <summary>A hero and a skill. </summary>
    public event Action<PF2eCharacter, Skill>? Chosen;
    public event Action? Closed;
    public event Action? SetOff;

    [Export(PropertyHint.MultilineText)] public string HazardHelp { get; set; } = "";

    public bool CanSetOff => _setOff.Visible;

    /// <summary>The choice is on screen, not a roll.</summary>
    public bool Choosing => _box.Visible;

    public override void _Ready()
    {
        _box = GetNode<Control>("%Box");
        _name = GetNode<Label>("%FindName");
        _dc = GetNode<Label>("%Dc");
        _grid = GetNode<GridContainer>("%Ways");
        Dice = GetNode<DiceRollPanel>("%Dice");
        GetNode<Button>("%Leave").Pressed += () => Closed?.Invoke();
        _setOff = GetNode<Button>("%SetOff");
        _setOff.Pressed += () => SetOff?.Invoke();
    }

    /// <summary>Stand at the side of the screen away from the thing.</summary>
    public void StandClearOf(Vector2 thing)
    {
        bool left = thing.X > _box.GetViewportRect().Size.X * 0.5f;
        _box.AnchorLeft = _box.AnchorRight = left ? 0f : 1f;
        _box.GrowHorizontal = left ? Control.GrowDirection.End : Control.GrowDirection.Begin;
        _box.OffsetLeft = _box.OffsetRight = left ? SideMargin : -SideMargin;
    }

    /// <param name="failed">Heroes who can't try it again.</param>
    public void Offer(RoomFind find, int dc, IReadOnlyList<PF2eCharacter> heroes, ICollection<string> failed, HazardOffer? hazard = null)
    {
        _setOff.Visible = hazard?.CanSetOff == true;
        if (hazard != null) _dc.TooltipText = HazardHelp;
        foreach (var child in _grid.GetChildren())
        {
            _grid.RemoveChild(child);
            child.QueueFree();
        }
        _name.Text = find.Name;
        _dc.Text = $"DC {dc}";
        _grid.Columns = find.Ways.Count + 1;
        Head("");
        foreach (var way in find.Ways) Head($"{way.Verb}\n{way.Skill}");
        Button? first = null;
        int best = int.MinValue;
        foreach (var hero in heroes)
        {
            Head(hero.Name);
            foreach (var way in find.Ways)
            {
                var cell = CellScene.Instantiate<Button>();
                int bonus = SkillCalculator.CalculateSkillBonus(hero, way.Skill);
                cell.Text = $"{bonus:+0;-0;+0}";
                cell.Alignment = HorizontalAlignment.Center;
                cell.Disabled = failed.Contains(hero.Id) || !FreeplaySession.CanAct(hero) || hazard?.Able(hero, way.Skill) == false;
                var skill = way.Skill;
                cell.Pressed += () => Chosen?.Invoke(hero, skill);
                _grid.AddChild(cell);
                if (cell.Disabled || bonus <= best) continue;
                (first, best) = (cell, bonus);
            }
        }
        _box.Visible = true;
        (first ?? GetNode<Button>("%Leave")).GrabFocus();
    }

    private void Head(string text)
    {
        var label = HeadScene.Instantiate<Label>();
        label.Text = text;
        _grid.AddChild(label);
    }

    /// <summary>Put the choice away and roll.</summary>
    public async System.Threading.Tasks.Task Roll(RoomFind find, ICharacter hero, SkillCheckResult check)
    {
        _box.Visible = false;
        int bonus = check.Total - check.D20Roll;
        await Dice.ShowRoll(new CombatRoll(check.SkillUsed.ToString(), check.D20Roll, RollChip.Signed(bonus), check.Total, "DC", check.TargetDC, check.Degree.ToString())
        {
            Card = new RollCard(new RollFighter(hero.Name, false, UnitPortraits.For(hero.Id, "")), null, check.SkillUsed.ToString()),
        }, find.Name);
    }

    public override void _UnhandledInput(InputEvent e)
    {
        if (!Choosing || !e.IsActionPressed(InputNames.UiCancel)) return;
        GetViewport().SetInputAsHandled();
        Closed?.Invoke();
    }
}
