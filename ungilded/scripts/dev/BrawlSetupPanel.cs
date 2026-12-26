using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Dev;

/// <summary>Picks both sides of a brawl, the hero level and the board.</summary>
public partial class BrawlSetupPanel : Control
{
    public event Action<BrawlLineup>? FightRequested;

    [Export] public string[] BoardNames { get; set; } = Array.Empty<string>();
    [Export] public string[] BoardBiomes { get; set; } = Array.Empty<string>();

    private BrawlRoster _roster = null!;
    private BrawlLineup _lineup = new();
    private readonly List<BrawlPick> _shown = new();
    private ItemList _creatures = null!, _heroes = null!, _allies = null!, _enemies = null!;
    private LineEdit _search = null!;
    private CheckBox _artOnly = null!;
    private SpinBox _level = null!;
    private OptionButton _board = null!;
    private Button _fight = null!;

    public void Open(BrawlRoster roster, BrawlLineup lineup)
    {
        _roster = roster;
        _lineup = lineup;
        _heroes.Clear();
        foreach (var hero in roster.Heroes) _heroes.AddItem(hero.Label);
        _level.Value = lineup.HeroLevel;
        _board.Select(Math.Max(0, Array.IndexOf(BoardBiomes, lineup.Biome)));
        ListCreatures();
        ListSides();
        Show();
        _search.GrabFocus();
    }

    public override void _Ready()
    {
        _creatures = GetNode<ItemList>("%Creatures");
        _heroes = GetNode<ItemList>("%Heroes");
        _allies = GetNode<ItemList>("%Allies");
        _enemies = GetNode<ItemList>("%Enemies");
        _search = GetNode<LineEdit>("%Search");
        _artOnly = GetNode<CheckBox>("%ArtOnly");
        _level = GetNode<SpinBox>("%HeroLevel");
        _board = GetNode<OptionButton>("%Board");
        _fight = GetNode<Button>("%Fight");
        var rooms = PF2e.MapGen.RoomCatalog.All.Values;
        BoardNames = BoardNames.Concat(rooms.Select(room => room.Name)).ToArray();
        BoardBiomes = BoardBiomes.Concat(rooms.Select(room => room.Id)).ToArray();
        foreach (string board in BoardNames) _board.AddItem(board);

        _search.TextChanged += _ => ListCreatures();
        _search.TextSubmitted += _ => { if (_shown.Count > 0) Add(_lineup.Enemies, _shown[0].Id); };
        _artOnly.Toggled += _ => ListCreatures();
        _creatures.ItemActivated += i => Add(_lineup.Enemies, _shown[(int)i].Id);
        GetNode<Button>("%AddEnemy").Pressed += () => { foreach (int i in _creatures.GetSelectedItems()) Add(_lineup.Enemies, _shown[i].Id); };
        GetNode<Button>("%AddAlly").Pressed += () => { foreach (int i in _creatures.GetSelectedItems()) Add(_lineup.Allies, _shown[i].Id); };
        _heroes.ItemActivated += i => Add(_lineup.Allies, _roster.Heroes[(int)i].Id);
        GetNode<Button>("%AddHero").Pressed += () => { foreach (int i in _heroes.GetSelectedItems()) Add(_lineup.Allies, _roster.Heroes[i].Id); };
        _allies.ItemActivated += i => Remove(_lineup.Allies, (int)i);
        _enemies.ItemActivated += i => Remove(_lineup.Enemies, (int)i);
        GetNode<Button>("%RemoveAlly").Pressed += () => { foreach (int i in _allies.GetSelectedItems()) Remove(_lineup.Allies, i); };
        GetNode<Button>("%RemoveEnemy").Pressed += () => { foreach (int i in _enemies.GetSelectedItems()) Remove(_lineup.Enemies, i); };
        GetNode<Button>("%ClearAllies").Pressed += () => { _lineup.Allies.Clear(); ListSides(); };
        GetNode<Button>("%ClearEnemies").Pressed += () => { _lineup.Enemies.Clear(); ListSides(); };
        _fight.Pressed += () =>
        {
            _lineup.HeroLevel = (int)_level.Value;
            _lineup.Biome = BoardBiomes[_board.Selected];
            FightRequested?.Invoke(_lineup);
        };
    }

    private void Add(List<string> side, string id) { side.Add(id); ListSides(); }

    private void Remove(List<string> side, int index) { side.RemoveAt(index); ListSides(); }

    private void ListCreatures()
    {
        _shown.Clear();
        _creatures.Clear();
        string[] words = _search.Text.Split(' ', StringSplitOptions.RemoveEmptyEntries);
        foreach (var pick in _roster.Creatures.Where(p => (p.HasArt || !_artOnly.ButtonPressed)
            && words.All(w => p.Label.Contains(w, StringComparison.OrdinalIgnoreCase))))
        {
            _shown.Add(pick);
            _creatures.AddItem(pick.Label);
        }
    }

    private void ListSides()
    {
        Fill(_allies, _lineup.Allies);
        Fill(_enemies, _lineup.Enemies);
        bool hero = _lineup.Allies.Any(id => _roster.Find(id)!.IsHero);
        _fight.Disabled = !hero || _lineup.Enemies.Count == 0;
        _fight.TooltipText = _fight.Disabled ? "Needs at least one hero and one enemy." : "";
    }

    private void Fill(ItemList list, List<string> ids)
    {
        list.Clear();
        foreach (string id in ids) list.AddItem(_roster.Find(id)!.Label.Trim());
    }
}
