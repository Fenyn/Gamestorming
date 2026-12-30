using System.Collections.Generic;
using System.Linq;
using Ungilded.UI;
using Godot;
using PF2e.Conditions;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>The turn order strip: built from the engine's order, its rows follow the HP and the
/// conditions the board has shown, and a death drops its chip once the death has played.</summary>
public partial class TurnStripProjector : Node
{
    [Export] public TurnOrderBar TurnBar { get; set; } = null!;
    [Export] public HeroFaceStrip HeroFaces { get; set; } = null!;
    [Export] public EncounterOwner Encounter { get; set; } = null!;
    [Export] public CombatBoard Board { get; set; } = null!;

    /// <summary>Seconds between refreshes of the timeline rows' HP and conditions.</summary>
    [Export] public double RefreshSeconds { get; set; } = 0.1;

    /// <summary>A unit that left the fight keeps its token here until its death has played.</summary>
    public GodotPresenter3D? Presenter { get; set; }

    /// <summary>Refresh calls and strip renders since the scene was built, for the turn rows spike.</summary>
    public int RefreshCount { get; private set; }
    public int RenderCount { get; private set; }

    public IReadOnlyList<UnitView> Rows => _rows;

    private IReadOnlyList<UnitView> _rows = System.Array.Empty<UnitView>();
    private HashSet<int> _pickIds = new();
    private int _wrap = -1;
    private int _round;
    private bool _conditionsDirty;
    private double _untilRefresh;

    /// <summary>The conditions each unit's row shows; they change as their events play.</summary>
    private readonly ShownConditions _shownConditions = new();

    private CombatSession? Session => Encounter.Session;

    /// <summary>Combatant ids the strip offers while the player picks a Delay slot.</summary>
    public void SetPickable(IEnumerable<int> ids) => _pickIds = new HashSet<int>(ids);

    /// <summary>Start showing <paramref name="unit"/>'s current conditions.</summary>
    public void Track(ICharacter unit)
    {
        _shownConditions.Sync(unit);
        ShowBadges(unit);
    }

    /// <summary>The badges beside the unit's HP bar follow the same list as its row.</summary>
    private void ShowBadges(ICharacter unit) => RowUnit(unit.UniqueId)?.Badges.Show(_shownConditions.For(unit));

    public void Reset()
    {
        _shownConditions.Clear();
        _rows = System.Array.Empty<UnitView>();
        _pickIds.Clear();
        // The next fight's intro shows the HUD before its first turn.
        TurnBar.Render(_rows);
        HeroFaces.Render(System.Array.Empty<HeroFaceView>());
    }

    public void Tick(double delta)
    {
        if (Session == null) return;
        _untilRefresh -= delta;
        if (_untilRefresh > 0) return;
        _untilRefresh = RefreshSeconds;
        Refresh();
    }

    /// <summary>Rebuild the strip from the engine's order and set the board's timeline numbers.
    /// False when there is no order (the encounter has not started, or has ended).</summary>
    public bool Rebuild()
    {
        var session = Session;
        var order = session?.TurnOrder;
        if (session == null || order == null || order.Count == 0) return false;

        var current = session.CurrentEntry;
        var delayed = session.DelayedEntries ?? System.Array.Empty<PF2e.TurnManagement.TurnEntry>();
        var views = new List<UnitView>(order.Count + delayed.Count);
        // The strip starts at the actor; the combatants before it act next round.
        int start = System.Math.Max(0, order.ToList().FindIndex(entry => entry == current));
        int wrapIndex = -1;
        var seen = new HashSet<ICharacter>();
        for (int i = 0; i < order.Count; i++)
        {
            if (start > 0 && start + i == order.Count) wrapIndex = views.Count;
            var entry = order[(start + i) % order.Count];
            // A ridden creature's own turn passes, so its rider's row stands for both.
            if (PF2e.Mounted.MountedRules.KeepsOwnTurn(entry.Character)) continue;
            // A creature lying in wait gives nothing away.
            if (PF2e.Utilities.LurkRules.IsLurking(entry.Character)) continue;
            // A Delay returns after the next turn of a creature with two in the order.
            bool next = entry == current || seen.Add(entry.Character);
            var view = ViewFor(session, entry, current);
            views.Add(next ? view : view with { IsPickable = false });
            if (!next) continue;
            // A delayer shows at the slot it returns to, right after its anchor.
            foreach (var waiting in delayed)
                if (waiting.ReturnAfter == entry.Character)
                    views.Add(ViewFor(session, waiting, current, delayed: true));
        }
        _wrap = wrapIndex;
        _round = session.RoundNumber + 1;
        _conditionsDirty = false;
        TurnBar.Render(views, _wrap, _round);
        NumberPlates();
        _rows = views;
        RenderFaces(session);
        return true;
    }

    /// <summary>The heroes the player commands, in party order, with the HP the board has shown.</summary>
    private void RenderFaces(CombatSession session) => HeroFaces.Render(session.Team1.Where(session.CanCommand)
        .Select(hero => new HeroFaceView(hero.UniqueId, hero.Name, UnitPortraits.For(hero.Id, ""),
            RowUnit(hero.UniqueId)?.ShownHp ?? hero.Health?.CurrentHP ?? 0, hero.Health?.MaxHP ?? 0,
            session.IsAiToggled(hero), Board.Units.ShownDead(hero), DyingValue(hero)))
        .ToList());

    private int DyingValue(ICharacter hero) => _shownConditions.For(hero).FirstOrDefault(mark => mark.IconKey == nameof(Condition.Dying))?.Value ?? 0;

    public override void _Ready() => TurnBar.RowsRefitted += NumberPlates;

    private void NumberPlates()
    {
        foreach (var (id, visual) in Board.Units)
            visual.SetTimelineNumber(TurnBar.Numbers.TryGetValue(id, out int number) ? number : 0);
    }

    private UnitView ViewFor(CombatSession session, PF2e.TurnManagement.TurnEntry entry, PF2e.TurnManagement.TurnEntry? current, bool delayed = false)
    {
        var c = entry.Character;
        return new UnitView
        {
            Name = c.Name,
            Letter = session.Letters.LetterFor(c),
            BaseName = session.Letters.BaseNameFor(c),
            Id = c.UniqueId,
            TeamId = c.TeamId,
            HeroId = c.CreatureStats == null ? c.Id : "",
            SpriteFolder = RowUnit(c.UniqueId)?.ShapeFolder ?? CombatBoard.EnemyFolderFor(session, c) ?? "",
            IsCurrent = entry == current,
            IsDead = Board.Units.ShownDead(c),
            IsDelayed = delayed,
            IsPickable = _pickIds.Contains(c.UniqueId),
            Autobattle = session.IsAutobattling(c),
            Initiative = entry.Initiative,
            Head = entry.Head,
            Hp = Board.Units.ShownHp(c) ?? c.Health?.CurrentHP ?? 0,
            MaxHp = c.Health?.MaxHP ?? 0,
            Conditions = _shownConditions.For(c),
        };
    }

    /// <summary>Conditions and HP change inside a turn; the rows follow them without rebuilding the
    /// order. Shown HP has no change signal, so the throttled poll compares it per row and renders
    /// only a row that differs. Conditions change when an event plays, which sets
    /// <see cref="_conditionsDirty"/>. A unit that left the fight keeps its token until its death
    /// has played, so its row follows that token.</summary>
    public void Refresh()
    {
        RefreshCount++;
        var rows = _rows;
        List<UnitView>? next = null;
        for (int i = 0; i < rows.Count; i++)
        {
            var row = rows[i];
            if (RowUnit(row.Id) is not { } unit) continue;
            bool hpChanged = row.Hp != unit.ShownHp;
            string folder = unit.Character.CreatureStats == null || Session is not { } fight ? row.SpriteFolder
                : unit.ShapeFolder ?? CombatBoard.EnemyFolderFor(fight, unit.Character) ?? "";
            var conditions = _conditionsDirty ? _shownConditions.For(unit.Character) : row.Conditions;
            bool conditionsChanged = _conditionsDirty && !SameMarks(row.Conditions, conditions);
            if (!hpChanged && !conditionsChanged && folder == row.SpriteFolder && row.IsDead == unit.ShownDead) continue;
            next ??= new List<UnitView>(rows);
            next[i] = row with { Hp = unit.ShownHp, Conditions = conditions, SpriteFolder = folder, IsDead = unit.ShownDead };
        }
        _conditionsDirty = false;
        if (next == null) return;
        _rows = next;
        RenderCount++;
        TurnBar.Render(next, _wrap, _round);
        if (Session is { } session) RenderFaces(session);
    }

    private static bool SameMarks(IReadOnlyList<ConditionMarkView> a, IReadOnlyList<ConditionMarkView> b)
    {
        if (a.Count != b.Count) return false;
        for (int i = 0; i < a.Count; i++)
            if (a[i] != b[i]) return false;
        return true;
    }

    public UnitVisual3D? RowUnit(int id)
        => Board.Units.TryGetValue(id, out var unit) || Presenter != null && Presenter.TryGetUnit(id, out unit)
            ? unit : null;

    /// <summary>Strip and condition upkeep after the presenter played <paramref name="evt"/>.</summary>
    public void AfterPresented(BattleEvent evt)
    {
        // A shot empties a crossbow and a Reload fills it.
        if (evt.Source is { } shooter && _shownConditions.SyncGear(shooter))
        {
            _conditionsDirty = true;
            ShowBadges(shooter);
            Refresh();
        }
        if (_shownConditions.Apply(evt))
        {
            _conditionsDirty = true;
            if (evt.Target is { } unit) ShowBadges(unit);
            Refresh();
            return;
        }
        switch (evt.Type)
        {
            // Every queued condition change plays before a turn edge, so the tracker is what was shown.
            case BattleEventType.TurnStarted or BattleEventType.TurnEnded:
                SyncShownConditions();
                _conditionsDirty = true;
                Refresh();
                break;
            // The engine took the creature out of the order when it died; its chip goes once the
            // death has played.
            case BattleEventType.CreatureDied:
                if (Rebuild()) break;
                Refresh();
                if (Session is { } ended) RenderFaces(ended);
                break;
        }
    }

    /// <summary>Show every unit's conditions as its tracker holds them now and redraw the rows.</summary>
    public void SyncConditions()
    {
        SyncShownConditions();
        _conditionsDirty = true;
        Refresh();
    }

    /// <summary>True when the board has shown the unit turn to stone.</summary>
    public bool ShowsPetrified(ICharacter unit) => Shows(unit, Condition.Petrified);

    /// <summary>True when the board has shown the unit gain the condition, and not lose it.</summary>
    public bool Shows(ICharacter unit, Condition condition) => _shownConditions.Has(unit, condition);

    /// <summary>The unit's bar has moved: its row follows at once.</summary>
    /// <param name="falls">Show what the rules tie to 0 HP as well.</param>
    public void HpShown(ICharacter unit, bool falls)
    {
        if (falls && _shownConditions.AtHp(unit, Board.Units.ShownHp(unit) ?? unit.Health?.CurrentHP ?? 0))
        {
            _conditionsDirty = true;
            ShowBadges(unit);
        }
        Refresh();
    }

    private void SyncShownConditions()
    {
        if (Session is not { } session) return;
        foreach (var unit in session.Team1.Concat(session.Team2)) Track(unit);
    }
}
