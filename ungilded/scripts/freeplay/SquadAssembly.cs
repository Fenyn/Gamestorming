using System;
using System.Linq;
using Godot;

namespace Ungilded.Freeplay;

/// <summary>Squad framing and navigation. Build and unlock rules stay in the director.</summary>
public partial class SquadAssembly : Control
{
    [Export] public Ungilded.UI.ItemIconCatalog ItemIcons { get; set; } = null!;
    [Export] public PackedScene CardScene { get; set; } = null!;
    [Export] public PackedScene RosterRowScene { get; set; } = null!;
    [Export] public PackedScene ChoiceScene { get; set; } = null!;
    [Export] public Vector2 StagePanelEdges { get; set; }
    [Export] public Rect2 SpellbookLeftBounds { get; set; }
    [Export] public Rect2 SpellbookDetailBounds { get; set; }
    [Export] public Rect2 SpellbookSubtitleBounds { get; set; }
    private Vector2 _libraryPanelEdges;
    private Rect2 _leftBounds;
    private Rect2 _middleBounds;
    private Rect2 _subtitleBounds;
    private int _firstReadySlot = -1;
    private ButtonGroup _rosterGroup = new();
    public event Action<int>? EditRequested;
    public event Action<int>? ReadinessRequested;
    public event Action<int>? ReplaceRequested;
    public event Action<int, FreeplayEquipmentSlot>? EquipmentRequested;
    public event Action<int>? SpellbookRequested;
    public event Action<int>? SpellRankRequested;
    public event Action? DepartRequested;
    public event Action? BackRequested;
    public event Action? UnlocksRequested;
    public event Action? HeroesRequested;
    public event Action? BlueprintsRequested;
    public event Action? AchievementsRequested;
    public event Action? BestiaryRequested;
    public event Action? TitleRequested;
    public VBoxContainer Left => GetNode<VBoxContainer>("%DetailLeftRows");
    public VBoxContainer Middle => GetNode<VBoxContainer>("%DetailMiddleRows");
    public VBoxContainer Right => GetNode<VBoxContainer>("%DetailRightRows");
    public VBoxContainer SpellbookResources => GetNode<VBoxContainer>("%SpellbookResources");
    public SpellbookSlotBar SlotBar => GetNode<SpellbookSlotBar>("%SpellbookSlotBar");
    public SpellbookRanks SpellRanks => GetNode<SpellbookRanks>("%SpellbookRanks");
    public SquadStage Stage => GetNode<SquadStage>("%SquadStage");
    public bool IsDetail => GetNode<Control>("%Details").Visible;
    public override void _Ready()
    {
        _libraryPanelEdges = new(GetNode<Control>("%DetailLeft").AnchorRight, GetNode<Control>("%DetailRight").AnchorLeft);
        _leftBounds = Bounds(GetNode<Control>("%DetailLeft"));
        _middleBounds = Bounds(GetNode<Control>("%DetailMiddle"));
        _subtitleBounds = Bounds(GetNode<Control>("%DetailSubtitle"));
        SpellRanks.RankRequested += rank => SpellRankRequested?.Invoke(rank);
        GetNode<Button>("%DepartureNotice").Pressed += () => { if (_firstReadySlot >= 0) ReadinessRequested?.Invoke(_firstReadySlot); };
        GetNode<Button>("%Depart").Pressed += () => DepartRequested?.Invoke();
        GetNode<Button>("%Back").Pressed += () => BackRequested?.Invoke();
        GetNode<Button>("%Unlocks").Pressed += () => UnlocksRequested?.Invoke();
        GetNode<Button>("%Heroes").Pressed += () => HeroesRequested?.Invoke();
        GetNode<Button>("%Blueprints").Pressed += () => BlueprintsRequested?.Invoke();
        GetNode<Button>("%Achievements").Pressed += () => AchievementsRequested?.Invoke();
        GetNode<Button>("%Bestiary").Pressed += () => BestiaryRequested?.Invoke();
        WireCharacterNavigation();
        GetNode<Button>("%UnlocksMenu").Pressed += () => ToggleCollection("%UnlocksPopup");
        GetNode<Button>("%JournalMenu").Pressed += () => ToggleCollection("%JournalPopup");
        GetNode<Button>("%CampTitle").Pressed += () => TitleRequested?.Invoke();
    }
    public void Present(FreeplayProgress progress, int levelXp, int maximumLevel, string notice)
    {
        SetDetail(false);
        Stage.ShowParty(progress.Party);
        int unassignedTotal = 0;
        _firstReadySlot = -1;
        GetNode<Label>("%CampStatus").Text = $"Level {progress.StartingLevel}   /   Party {progress.Party.Count} / 4";
        GetNode<Label>("%ProgressText").Text = progress.StartingLevel < maximumLevel
            ? $"Roster XP   {progress.Experience} / {levelXp * progress.StartingLevel}" : "Roster level   Max";
        GetNode<ProgressBar>("%RosterProgress").Value = progress.StartingLevel < maximumLevel
            ? 100.0 * progress.Experience / (levelXp * progress.StartingLevel) : 100;
        GetNode<Label>("%CampNotice").Text = notice;
        GetNode<Button>("%Depart").Disabled = progress.Party.Count != 4;
        var cards = GetNode<HBoxContainer>("%Cards"); ClearRows(cards);
        for (int i = 0; i < 4; i++)
        {
            int slot = i;
            var card = CardScene.Instantiate<SquadCard>(); cards.AddChild(card);
            card.EditRequested += () => { if (slot < progress.Party.Count) EditRequested?.Invoke(slot); };
            card.ReadinessRequested += () => { if (slot < progress.Party.Count) ReadinessRequested?.Invoke(slot); };
            card.ReplaceRequested += () => ReplaceRequested?.Invoke(slot);
            card.EquipmentRequested += equipment => { if (slot < progress.Party.Count) EquipmentRequested?.Invoke(slot, equipment); };
            card.SpellbookRequested += () => { if (slot < progress.Party.Count) SpellbookRequested?.Invoke(slot); };
            if (slot >= progress.Party.Count) { card.Empty(slot); continue; }
            var hero = FreeplayRoster.Find(progress.Party[i]); var build = progress.PreviewBuild(hero.Id);
            var character = Presets.PresetCharacters.BuildFreeplay(build, progress.StartingLevel);
            string offHand = character.Equipment.MainHandWeapon?.Hands == PF2e.Data.HandRequirement.TwoHands ? "Two hands"
                : character.Equipment.HasShieldEquipped ? "Shield" : FreeplayEquipment.OffHandName(FreeplayEquipment.OffHandId(build));
            int missing = FreeplayReadiness.UnassignedChoices(build, progress.StartingLevel, progress.OpenFor(hero.Id));
            card.Present(hero.Name, hero.Class, Presets.RosterFeats.Name(build.Weapon),
                string.IsNullOrEmpty(FreeplayEquipment.ArmorId(build)) ? "Robes" : Presets.RosterFeats.Name(FreeplayEquipment.ArmorId(build)),
                offHand, progress.StartingLevel, character.Health.MaxHP,
                character.Spellcasting != null, missing);
            card.PresentIcons(ItemIcon(build.Weapon), ItemIcon(FreeplayEquipment.ArmorId(build)),
                character.Equipment.MainHandWeapon?.Hands == PF2e.Data.HandRequirement.TwoHands ? null
                : ItemIcon(character.Equipment.HasShieldEquipped ? hero.Shield ?? "wooden-shield" : FreeplayEquipment.OffHandId(build)));
            if (missing > 0 && _firstReadySlot < 0) _firstReadySlot = slot;
            unassignedTotal += missing;
        }
        GetNode<Button>("%DepartureNotice").Disabled = unassignedTotal == 0;
        GetNode<Button>("%DepartureNotice").TooltipText = unassignedTotal == 0 ? "" : "Choose an unassigned feat";
        GetNode<Button>("%DepartureNotice").Text = unassignedTotal == 0 ? ""
            : $"{unassignedTotal} unassigned choice{(unassignedTotal == 1 ? "" : "s")}";
    }
    public void Detail(string title, string subtitle, bool library = false)
    {
        SetDetail(true);
        ResetCharacterLayout();
        SlotBar.Clear();
        SpellRanks.Visible = false;
        SetBounds(GetNode<Control>("%DetailLeft"), _leftBounds);
        SetBounds(GetNode<Control>("%DetailMiddle"), _middleBounds);
        SetBounds(GetNode<Control>("%DetailSubtitle"), _subtitleBounds);
        GetNode<Control>("%DetailRight").Visible = true;
        GetNode<Label>("%DetailTitle").Text = title;
        GetNode<Label>("%DetailSubtitle").Text = subtitle;
        foreach (var row in new[] { Left, Middle, Right }) ClearRows(row);
        ClearRows(SpellbookResources);
        SetSpellbookResourcesVisible(false);
        Left.AddThemeConstantOverride("separation", 4);
        Right.AddThemeConstantOverride("separation", 10);
        _rosterGroup = new();
        GetNode<Control>("%DetailMiddle").Visible = library;
        var edges = library ? _libraryPanelEdges : StagePanelEdges;
        GetNode<Control>("%DetailLeft").AnchorRight = edges.X;
        GetNode<Control>("%DetailRight").AnchorLeft = edges.Y;
        GetNode<ColorRect>("%LibraryShade").Visible = library;
    }
    public void OpenSpellbook(string title, string context)
    {
        SpellRanks.Visible = true;
        SetBounds(GetNode<Control>("%DetailSubtitle"), SpellbookSubtitleBounds);
        SetBounds(GetNode<Control>("%DetailLeft"), SpellbookLeftBounds);
        SetBounds(GetNode<Control>("%DetailMiddle"), SpellbookDetailBounds);
        if (GetNode<Control>("%CharacterTabs").Visible)
        {
            GetNode<Control>("%DetailLeft").AnchorTop = EquipmentChoicesBounds.Position.Y;
            GetNode<Control>("%DetailMiddle").AnchorTop = EquipmentChoicesBounds.Position.Y;
        }
        GetNode<Control>("%DetailRight").Visible = false;
        GetNode<ScrollContainer>("%DetailLeftScroll").ScrollVertical = 0;
        GetNode<ScrollContainer>("%DetailMiddleScroll").ScrollVertical = 0;
        SlotBar.Present(title, context);
    }
    public AssemblyChoice AddChoice(Node parent, string title, string context, string state, bool selected,
        ButtonGroup group, Action choose, string tooltip = "", bool acquired = false)
    {
        var row = ChoiceScene.Instantiate<AssemblyChoice>(); parent.AddChild(row);
        row.ButtonGroup = group; row.TooltipText = tooltip;
        row.Present(title, context, state, selected, acquired); row.Pressed += choose; return row;
    }
    public void SetSpellbookResourcesVisible(bool visible)
    {
        SpellbookResources.Visible = visible;
        GetNode<Control>("%SpellbookResourceDivider").Visible = visible;
    }
    public void AddRosterRow(FreeplayHero hero, string status, bool selected, Action choose)
    {
        Left.AddThemeConstantOverride("separation", 5);
        var row = RosterRowScene.Instantiate<Button>(); Left.AddChild(row);
        row.GetNode<Label>("%RowName").Text = hero.Name;
        row.GetNode<Label>("%RowClass").Text = hero.Class;
        row.GetNode<Label>("%RowStatus").Text = status;
        row.ButtonGroup = _rosterGroup; row.ButtonPressed = selected;
        bool unavailable = status == "Locked";
        BrowseRowStyle.Apply(row, unavailable);
        void RefreshColors()
        {
            var color = BrowseRowStyle.TextColor(row, unavailable);
            row.GetNode<Label>("%RowName").AddThemeColorOverride("font_color", color);
            row.GetNode<Label>("%RowClass").AddThemeColorOverride("font_color", color);
            row.GetNode<Label>("%RowStatus").AddThemeColorOverride("font_color", color);
        }
        row.Toggled += _ => RefreshColors();
        RefreshColors();
        row.Pressed += choose;
    }
    public void SetActive(bool active)
    {
        Visible = active;
        GetNode<SubViewport>("%StageViewport").RenderTargetUpdateMode = active ? SubViewport.UpdateMode.Always : SubViewport.UpdateMode.Disabled;
    }
    /// <summary>The room and the party alone, behind another page.</summary>
    public void ShowStage()
    {
        SetDetail(true);
        GetNode<Control>("%Details").Hide();
        SetActive(true);
    }
    public void ShowError(string message)
    {
        if (IsDetail) GetNode<Label>("%DetailSubtitle").Text = message;
        else GetNode<Label>("%CampNotice").Text = message;
    }
    private void SetDetail(bool detail)
    {
        GetNode<Control>("%UnlocksPopup").Hide();
        GetNode<Control>("%JournalPopup").Hide();
        GetNode<Control>("%Details").Visible = detail;
        GetNode<Control>("%Camp").Visible = !detail;
    }
    public Texture2D? ItemIcon(string id) => ItemIcons.Icons.TryGetValue(id, out var icon) ? icon : null;

    private void ToggleCollection(string name)
    {
        var panel = GetNode<Control>(name);
        bool show = !panel.Visible;
        GetNode<Control>("%UnlocksPopup").Hide();
        GetNode<Control>("%JournalPopup").Hide();
        panel.Visible = show;
        if (show) GetNode<Button>(name == "%UnlocksPopup" ? "%Unlocks" : "%Bestiary").GrabFocus();
    }

    public override void _Input(InputEvent input)
    {
        if (!IsVisibleInTree() || IsDetail) return;
        var unlocks = GetNode<Control>("%UnlocksPopup");
        var journal = GetNode<Control>("%JournalPopup");
        if (!unlocks.Visible && !journal.Visible) return;
        if (input is InputEventKey { Pressed: true, Keycode: Key.Escape })
        {
            GetNode<Button>(unlocks.Visible ? "%UnlocksMenu" : "%JournalMenu").GrabFocus();
            unlocks.Hide(); journal.Hide();
            GetViewport().SetInputAsHandled();
        }
        else if (input is InputEventMouseButton { Pressed: true } mouse
            && !(unlocks.Visible && unlocks.GetGlobalRect().HasPoint(mouse.Position))
            && !(journal.Visible && journal.GetGlobalRect().HasPoint(mouse.Position))
            && !GetNode<Control>("%UnlocksMenu").GetGlobalRect().HasPoint(mouse.Position)
            && !GetNode<Control>("%JournalMenu").GetGlobalRect().HasPoint(mouse.Position))
        { unlocks.Hide(); journal.Hide(); }
    }

    public override void _UnhandledInput(InputEvent input)
    {
        if (!IsDetail || !GetNode<Button>("%Back").IsVisibleInTree() || !input.IsActionPressed(Ungilded.UI.InputNames.UiCancel)) return;
        GetViewport().SetInputAsHandled();
        BackRequested?.Invoke();
    }

    private static void ClearRows(Node node)
    {
        foreach (var child in node.GetChildren()) { node.RemoveChild(child); child.QueueFree(); }
    }
    private static Rect2 Bounds(Control control) => new(control.AnchorLeft, control.AnchorTop,
        control.AnchorRight - control.AnchorLeft, control.AnchorBottom - control.AnchorTop);

    private static void SetBounds(Control control, Rect2 bounds)
    {
        control.AnchorLeft = bounds.Position.X;
        control.AnchorTop = bounds.Position.Y;
        control.AnchorRight = bounds.End.X;
        control.AnchorBottom = bounds.End.Y;
    }
}
