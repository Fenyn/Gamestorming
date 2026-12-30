using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using PF2e.Data;
using Ungilded.UI;

namespace Ungilded.Combat;

/// <summary>
/// The target's card on the board beside the creature, with an arrow from the acting creature and one from the card; a
/// small tag for each creature when a cast affects several. The cards' content comes from <see cref="UnitCardProjector"/> and
/// <see cref="ForecastPresenter"/>; this node places it each frame, off the HUD panels and the creatures. Nothing here takes the mouse.
/// </summary>
public partial class BoardCardPresenter : Node
{
    [Export] public UnitCardProjector Cards { get; set; } = null!;
    [Export] public ForecastPresenter Forecasts { get; set; } = null!;
    [Export] public HudGeometry Geometry { get; set; } = null!;
    [Export] public HudSelection Selection { get; set; } = null!;
    [Export] public EncounterOwner Encounter { get; set; } = null!;
    [Export] public CombatBoard Board { get; set; } = null!;
    [Export] public HudRoot Hud { get; set; } = null!;
    [Export] public HeroFaceStrip HeroFaces { get; set; } = null!;
    [Export] public TileReadout TileReadout { get; set; } = null!;
    [Export] public ReactionPromptPanel Prompt { get; set; } = null!;
    [Export] public DiceRollPanel Dice { get; set; } = null!;
    [Export] public AimLines Lines { get; set; } = null!;
    [Export] public Control Tags { get; set; } = null!;
    [Export] public AreaActionPanel ActionPanel { get; set; } = null!;
    [Export] public PackedScene TagScene { get; set; } = null!;
    [Export] public PackedScene ChipScene { get; set; } = null!;

    [Export] public float LineSeconds { get; set; } = 0.12f;
    [Export] public float OpenSeconds { get; set; } = 0.1f;
    [Export] public float SwapSeconds { get; set; } = 0.08f;

    /// <summary>The least pause between two moves of a card something covers.</summary>
    [Export] public float RepickSeconds { get; set; } = 0.25f;

    /// <summary>A target seen again within this time swaps in without the opening.</summary>
    [Export] public float SwapGraceSeconds { get; set; } = 0.15f;

    /// <summary>Pixels a creature may move on screen before its card follows.</summary>
    [Export] public float Slack { get; set; } = 1.5f;

    [Export] public float PanelGap { get; set; } = 8f;
    [Export] public float EdgeMargin { get; set; } = 12f;
    [Export] public float LeastLine { get; set; } = 28f;

    /// <summary>More creatures than this get their chance beside the HP bar in place of a tag.</summary>
    [Export] public int MostTags { get; set; } = 8;

    private readonly List<(ICharacter Creature, IReadOnlyList<CreatureKnowledgeField> Fields)> _learned = new();
    private readonly BoardSpace _space = new();
    private int _holds;
    private ICharacter? _hpOf;
    private int? _hpShown;

    public bool Held => _holds > 0;

    private UnitInspectPanel Card => Cards.TargetCard;

    public override void _Ready()
    {
        _rows = Card.GetNode<BoardCardRows>("%BoardCardRows");
        Encounter.Stopping += Reset;
        Cards.BandChanged += OnBandChanged;
        HideAll();
    }

    public override void _ExitTree()
    {
        Encounter.Stopping -= Reset;
        Cards.BandChanged -= OnBandChanged;
    }

    /// <summary>Hide the card, the tags, the arrows and the action panel. Counted; the target stays.</summary>
    public void Hold()
    {
        _holds++;
        HideAll();
    }

    public void Release()
    {
        if (_holds == 0 || --_holds > 0) return;
        var learned = _learned.ToArray();
        _learned.Clear();
        foreach (var (creature, fields) in learned) ShowLearned(creature, fields);
    }

    /// <summary>Refresh the card's facts and light the rows of <paramref name="fields"/> once, on the last release while
    /// held. Nothing when the card does not show <paramref name="creature"/>.</summary>
    public void ShowLearned(ICharacter creature, IReadOnlyList<CreatureKnowledgeField> fields)
    {
        if (Held) { _learned.Add((creature, fields)); return; }
        if (!ReferenceEquals(Cards.TargetCardUnit, creature)) return;
        Encounter.Session?.Run(Cards.Refresh);
        // The card takes its new size before the light plays, so the row does not move under it.
        _rows.FitWidth();
        Card.Size = Card.GetCombinedMinimumSize();
        foreach (var field in fields) Card.FlashKnowledgeRow(UnitInspectFactory.CardLabel(field), KnowledgeStudy.LearnedInk);
    }

    /// <summary>Back to nothing shown and nothing held, as an encounter stops.</summary>
    public void Reset()
    {
        _holds = 0;
        _learned.Clear();
        _cardFor = null;
        _groupKey = "";
        if (IsInstanceValid(Lines) && Lines.IsInsideTree()) HideAll();
    }

    /// <summary>The parts of the forecast a tip points at: the card with its chance and damage.</summary>
    public IEnumerable<Control> ForecastParts()
    {
        if (!Card.IsVisibleInTree()) yield break;
        yield return Card;
    }

    /// <summary>The rects of everything shown here but the card, which <see cref="HudGeometry"/> lists.</summary>
    public IEnumerable<Rect2> ExtraRects()
    {
        if (ActionPanel.IsVisibleInTree()) yield return ActionPanel.GetGlobalRect();
        foreach (var child in Tags.GetChildren())
            if (child is BoardTag { Visible: true } tag) yield return tag.GetGlobalRect();
    }

    public override void _Process(double delta)
    {
        if (Selection.ResolvingTargetId != null || Forecasts.ResolvingGroup != null)
            if (Encounter.Controller is not { Busy: true }) Encounter.Session?.Run(Forecasts.EndResolve);
        FollowHp();
        Layout((float)delta);
    }

    /// <summary>The card's HP drops on the frame the bar over its creature does.</summary>
    private void FollowHp()
    {
        var unit = Cards.TargetCardUnit;
        int? hp = unit != null ? Board.Units.ShownHp(unit) : null;
        if (hp != _hpShown && ReferenceEquals(unit, _hpOf)) Encounter.Session?.Run(Cards.RefreshBand);
        (_hpOf, _hpShown) = (unit, hp);
    }

    /// <summary>A new target takes its place at once, so a tip that points at the card finds it there.</summary>
    private void OnBandChanged()
    {
        if (Cards.TargetCardUnit is { } unit && !ReferenceEquals(unit, _cardFor)) Layout(0);
    }

    private void Layout(float delta)
    {
        if (Held || Encounter.Session == null || Selection.Finished || Selection.IntroPlaying)
        {
            HideAll();
            return;
        }
        ReadSpace();
        ReadAside();
        Lines.Begin();
        LayoutCard(delta);
        LayoutTags();
        ShowBodies();
    }

    private void HideAll()
    {
        ClearBodies();
        Lines.Begin();
        Card.Modulate = Colors.Transparent;
        ActionPanel.Visible = false;
        ClearTags();
    }

    private void ReadSpace()
    {
        _space.Screen = Hud.GetGlobalRect().Grow(-EdgeMargin);
        Geometry.HudPanels(_space.Panels, boardCard: false);
        void Add(Control panel) { if (panel.IsVisibleInTree()) _space.Panels.Add(panel.GetGlobalRect()); }
        Add(HeroFaces);
        Add(TileReadout);
        Add(Dice);
        var bar = Geometry.ActionBar;
        if (bar.AimRect.HasArea()) _space.Panels.Add(bar.AimRect);
        Add(bar.Decision.HintRow);
        if (Geometry.CommandPrompt.Hints.IsVisibleInTree()) _space.Panels.Add(Geometry.CommandPrompt.Hints.GetGlobalRect());
        if (Prompt.IsVisibleInTree()) _space.Panels.Add(Prompt.BoxRect);
        for (int i = 0; i < _space.Panels.Count; i++) _space.Panels[i] = _space.Panels[i].Grow(PanelGap);
        _space.Units.Clear();
        _space.Bodies.Clear();
        _space.Plates.Clear();
        var camera = Geometry.CameraRig.Camera;
        var units = Board.Units.Values.ToList();
        // What the action killed is off the board already, but its body still plays the hit.
        var struck = Forecasts.ResolvingGroup?.Targets.Select(t => t.TargetId) ?? Enumerable.Empty<int>();
        if (Cards.TargetCardUnit is { } target) struck = struck.Append(target.UniqueId);
        foreach (int id in struck)
            if (!Board.Units.ContainsKey(id) && Board.Units.Shown(id) is { } body) units.Add(body);
        foreach (var visual in units)
        {
            if (Geometry.UnitScreenRect(visual.Character) is not { } rect) continue;
            _space.Bodies[visual.Character.UniqueId] = rect.Grow(-Geometry.UnitPadding);
            if (visual.HpPlate.IsVisibleInTree() && !visual.HpPlate.Muted)
                rect = rect.Merge(_space.Plates[visual.Character.UniqueId] = visual.HpPlate.ScreenRect(camera, visual.HpPlate.Nudge));
            if (visual.Badges.ScreenRect(camera) is { } badges) rect = rect.Merge(badges);
            if (visual.Plate.PlateVisible) rect = rect.Merge(visual.Plate.PlateRect(camera));
            _space.Units[visual.Character.UniqueId] = rect;
        }
    }
}
