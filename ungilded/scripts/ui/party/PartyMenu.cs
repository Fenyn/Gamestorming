using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using Ungilded.Autoload;
using Ungilded.Story;

namespace Ungilded.UI;

public enum PartyPage { Main, Items, Use, Give, Actions, Treat, Equipment, Equip, KeyItems, Read, Spellbook, Status, LevelUp, Journal, Options, Save, Quit }

/// <summary>
/// The menu the player opens while exploring: a column of pages beside the party, with the pointed-at hero in front. The host decides when it may open, calls
/// <see cref="Open"/> and handles the events. Open, it pauses the tree and holds the modal stack.
/// The items flow is in PartyMenu.Items.cs, the actions in PartyMenu.Actions.cs, the gear in PartyMenu.Equipment.cs, Level Up
/// and the Spellbook in PartyMenu.Heroes.cs, the keys in PartyMenu.Input.cs.
/// </summary>
public partial class PartyMenu : CanvasLayer
{
    /// <summary>Left edge and width of the command column alone, and beside a page.</summary>
    [Export] public Vector2 CommandsAlone { get; set; }
    [Export] public Vector2 CommandsBeside { get; set; }

    /// <summary>The menu closed and the field runs again.</summary>
    public event Action? Closed;

    /// <summary>The player confirmed Quit. The menu has closed.</summary>
    public event Action? QuitConfirmed;

    /// <summary>The player picked Save. The menu has closed.</summary>
    public event Action? SaveChosen;

    private static readonly PartyPage[] CommandPages =
        { PartyPage.Items, PartyPage.Actions, PartyPage.Equipment, PartyPage.KeyItems, PartyPage.Spellbook, PartyPage.Status, PartyPage.LevelUp, PartyPage.Journal, PartyPage.Options, PartyPage.Save, PartyPage.Quit };

    private IPartySource _source = null!;
    private bool _canSave;
    private IReadOnlyList<KeyItem> _keyItems = Array.Empty<KeyItem>();
    private Control _backdrop = null!, _commandPanel = null!, _optionsPage = null!, _quitPage = null!, _hintPanel = null!;
    private PartyRowList _commands = null!, _quitRows = null!;
    private OptionsPanel _options = null!;
    private KeyHintBar _hints = null!;
    private List<PartyPage> _offered = new();

    public PartyPage Page { get; private set; }
    public bool IsOpen => Visible;
    public PartyStage Stage { get; private set; } = null!;
    public PartyItemsPage Items { get; private set; } = null!;
    public PartyKeyItemsPage KeyItems { get; private set; } = null!;
    public PartyStatusPage Status { get; private set; } = null!;
    public PartyJournalPage Journal { get; private set; } = null!;
    public IReadOnlyList<KeyItem> HeldKeyItems => _keyItems;
    public IReadOnlyList<PartyPage> Offered => _offered;
    public IReadOnlyList<string> HintCaptions => _hints.Captions;

    private IReadOnlyList<ICharacter> Party => _source.Party;

    public override void _Ready()
    {
        _backdrop = GetNode<Control>("%Backdrop");
        _commandPanel = GetNode<Control>("%Commands");
        _commands = GetNode<PartyRowList>("%CommandRows");
        _optionsPage = GetNode<Control>("%OptionsPage");
        _options = GetNode<OptionsPanel>("%OptionsPanel");
        _quitPage = GetNode<Control>("%QuitPage");
        _quitRows = GetNode<PartyRowList>("%QuitRows");
        _hints = GetNode<KeyHintBar>("%Hints");
        _hintPanel = GetNode<Control>("%HintPanel");
        Stage = GetNode<PartyStage>("%Stage");
        Items = GetNode<PartyItemsPage>("%ItemsPage");
        KeyItems = GetNode<PartyKeyItemsPage>("%KeyItemsPage");
        Status = GetNode<PartyStatusPage>("%StatusPage");
        Journal = GetNode<PartyJournalPage>("%JournalPage");

        WireActions();
        WireEquipment();
        WireHeroPages();

        _commands.Chosen += i => { if (_offered[i] == PartyPage.Save) Save(); else ShowPage(_offered[i]); };
        _options.BackPressed += Back;
        _hints.Clicked += OnKey;
        foreach (var header in new[] { Items.Header, Status.Header }) header.KeyClicked += OnKey;
        Items.List.Chosen += _ => BeginUse();
        Items.List.Lit += _ => ShowHints();
        KeyItems.List.Chosen += _ => Read();
        KeyItems.List.Lit += _ => ShowHints();
        Stage.Hovered += i => { if (Page is PartyPage.Use or PartyPage.Give or PartyPage.Treat) PointAt(i); };
        Stage.Clicked += OnHeroClicked;
        string[] answers = { "Quit", "Cancel" };
        _quitRows.SetRows(answers.Length, (row, i) => row.Text = answers[i], answers.Length - 1);
        _quitRows.Chosen += i => { if (i == 0) Quit(); else Back(); };
        Hide();
    }

    public override void _ExitTree()
    {
        if (Visible) Release();
    }

    /// <param name="keyItems">The story things the party holds now.</param>
    /// <param name="canSave">The menu offers Save.</param>
    public void Open(IPartySource source, IReadOnlyList<KeyItem> keyItems, bool canSave = false)
    {
        if (Visible) return;
        (_source, _keyItems, _canSave) = (source, keyItems, canSave);
        ModalStack.Instance?.Push(this);
        GetTree().Paused = true;
        Show();
        Stage.SetParty(Party);
        Offer(row: 0);
        Page = PartyPage.Main;
        MenuMotion.FadeIn(_backdrop);
        Stage.Enter();
        ShowPage(PartyPage.Main);
        MenuMotion.FadeIn(_commandPanel);
        _commands.Enter();
    }

    private void Offer(int row)
    {
        _offered = CommandPages.Where(HasContent).ToList();
        _commands.SetRows(_offered.Count, (command, i) => (command.Text, command.Marked) = (NameOf(_offered[i]), _offered[i] == PartyPage.LevelUp), row);
    }

    private bool HasContent(PartyPage page) => page switch
    {
        PartyPage.LevelUp or PartyPage.Spellbook => AnyoneHas(page),
        PartyPage.Actions => _source.Actions.All().Count > 0,
        PartyPage.Equipment => _source.CanChangeGear,
        PartyPage.KeyItems => _keyItems.Count > 0,
        PartyPage.Save => _canSave,
        PartyPage.Journal => _source.KnownCreatures.Count > 0,
        _ => true,
    };

    private static string NameOf(PartyPage page) => page switch
    {
        PartyPage.KeyItems => "Key Items",
        PartyPage.LevelUp => "Level Up",
        _ => page.ToString(),
    };

    public void Close()
    {
        if (!Visible) return;
        ClearOutcome();
        Hide();
        Release();
        Closed?.Invoke();
    }

    private void Release()
    {
        GetTree().Paused = false;
        ModalStack.Instance?.Pop(this);
    }

    private void Save()
    {
        Close();
        SaveChosen?.Invoke();
    }

    private void Quit()
    {
        Close();
        QuitConfirmed?.Invoke();
    }

    private void ShowPage(PartyPage page)
    {
        var was = Page;
        Page = page;
        ClearOutcome();
        Stage.ShowPlates();
        bool items = page is PartyPage.Items or PartyPage.Use or PartyPage.Give;
        bool actions = page is PartyPage.Actions or PartyPage.Treat;
        bool keyItems = page is PartyPage.KeyItems or PartyPage.Read;
        _commandPanel.Visible = page is PartyPage.Main or PartyPage.Quit || items || actions || keyItems;
        var column = page == PartyPage.Main ? CommandsAlone : CommandsBeside;
        MoveCommands(column);
        _commands.Active = page == PartyPage.Main;
        Items.Visible = items;
        Items.List.Active = page == PartyPage.Items;
        Actions.Visible = actions;
        Actions.List.Active = page == PartyPage.Actions;
        Equipment.Visible = page == PartyPage.Equipment;
        KeyItems.Visible = keyItems;
        KeyItems.Reading = page == PartyPage.Read;
        Status.Visible = page == PartyPage.Status;
        Spellbook.Visible = page == PartyPage.Spellbook;
        LevelUp.Visible = page == PartyPage.LevelUp;
        Journal.Visible = page == PartyPage.Journal;
        _optionsPage.Visible = page == PartyPage.Options;
        _quitPage.Visible = page == PartyPage.Quit;
        Stage.Beside = page == PartyPage.Spellbook;
        Stage.FrontPlate = page != PartyPage.Status;
        Stage.Visible = page is not (PartyPage.Options or PartyPage.Journal);
        _hintPanel.Visible = page != PartyPage.Options;
        if (page is PartyPage.LevelUp or PartyPage.Spellbook) FaceOwner(page);
        switch (page)
        {
            case PartyPage.Main when was == PartyPage.LevelUp: Offer(_commands.Index); break;
            case PartyPage.Items: ShowBag(keep: false); break;
            case PartyPage.Actions:
                Actions.Show(_source.Actions.All());
                Stage.ShowPlates(mark: TreatedMark);
                break;
            case PartyPage.KeyItems: KeyItems.Show(_keyItems, keep: was == PartyPage.Read); break;
            case PartyPage.Equipment:
                bool turning = was is PartyPage.Equipment or PartyPage.Equip;
                ShowGear(keep: turning, roll: turning);
                break;
            case PartyPage.Status: ShowSheet(roll: false); break;
            case PartyPage.LevelUp: ShowLevel(); break;
            case PartyPage.Spellbook: ShowSpells(); break;
            case PartyPage.Journal: Journal.Show(_source.KnownCreatures); break;
            case PartyPage.Options: _options.Open(); break;
            case PartyPage.Quit: _quitRows.Light(_quitRows.Rows.Count - 1); break;
        }
        if (page != was) EnterPage(page, was);
        ShowHints();
    }

    private void ShowSheet(bool roll)
    {
        Status.Header.Show(Party.Select(h => h.Name).ToList(), Stage.Index);
        Status.Show(Stage.Pointed, roll);
    }

    private void Back()
    {
        switch (Page)
        {
            case PartyPage.Main: Close(); break;
            case PartyPage.Use or PartyPage.Give: EndPick(); break;
            case PartyPage.Treat: EndTreat(); break;
            case PartyPage.Read: ShowPage(PartyPage.KeyItems); break;
            case PartyPage.Equip: EndEquip(); break;
            case PartyPage.LevelUp: BackFromLevel(); break;
            default: ShowPage(PartyPage.Main); break;
        }
    }

    private void Read()
    {
        if (KeyItems.CanRead) ShowPage(PartyPage.Read);
    }

    /// <summary>Bring a hero to the front, and on a page about one hero show theirs.</summary>
    private void PointAt(int hero)
    {
        if (Rolling || hero == Stage.Index || Page == PartyPage.Give && hero == _holder || !Has(Page, hero)) return;
        Stage.Point(hero);
        if (Page == PartyPage.Items) ShowBag(keep: false);
        else if (Page is PartyPage.Equipment or PartyPage.Equip) ShowPage(PartyPage.Equipment);
        else if (Page == PartyPage.Status) ShowSheet(roll: true);
        else if (Page == PartyPage.LevelUp) ShowLevel();
        else if (Page == PartyPage.Spellbook) ShowSpells();
        else if (Page is PartyPage.Use or PartyPage.Give) ShowPick();
        else if (Page == PartyPage.Treat) ShowPatients();
    }

    private void StepHero(int by)
    {
        if (Page is PartyPage.LevelUp or PartyPage.Spellbook)
        {
            PointAt(NextOwner(Page, by));
            ShowHints();
            return;
        }
        int next = Mathf.PosMod(Stage.Index + by, Party.Count);
        if (Page == PartyPage.Give && next == _holder) next = Mathf.PosMod(next + by, Party.Count);
        PointAt(next);
    }

    private void OnHeroClicked(int hero)
    {
        if (Page is PartyPage.Quit || Rolling) return;
        ClearOutcome();
        PointAt(hero);
        if (Page is PartyPage.Use or PartyPage.Give or PartyPage.Treat && hero == Stage.Index) Accept();
    }
}
