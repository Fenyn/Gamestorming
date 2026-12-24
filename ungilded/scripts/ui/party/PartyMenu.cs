using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using Ungilded.Autoload;
using Ungilded.Story;

namespace Ungilded.UI;

public enum PartyPage { Main, Items, Use, Give, Status, Journal, Options, Quit }

/// <summary>
/// The menu the player opens while exploring: Items, Status, Journal, Options and Quit beside the
/// party, with the pointed-at hero in front. The host decides when it may open, calls
/// <see cref="Open"/> and handles the events. Open, it pauses the tree and holds the modal stack.
/// The items flow is in PartyMenu.Items.cs, the keys in PartyMenu.Input.cs.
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

    private static readonly PartyPage[] CommandPages =
        { PartyPage.Items, PartyPage.Status, PartyPage.Journal, PartyPage.Options, PartyPage.Quit };

    private IPartySource _source = null!;
    private Control _commandPanel = null!, _optionsPage = null!, _quitPage = null!, _hintPanel = null!;
    private PartyRowList _commands = null!, _quitRows = null!;
    private OptionsPanel _options = null!;
    private KeyHintBar _hints = null!;
    private List<PartyPage> _offered = new();

    public PartyPage Page { get; private set; }
    public bool IsOpen => Visible;
    public PartyStage Stage { get; private set; } = null!;
    public PartyItemsPage Items { get; private set; } = null!;
    public PartyStatusPage Status { get; private set; } = null!;
    public PartyJournalPage Journal { get; private set; } = null!;
    public IReadOnlyList<PartyPage> Offered => _offered;
    public IReadOnlyList<string> HintCaptions => _hints.Captions;

    private IReadOnlyList<ICharacter> Party => _source.Party;

    public override void _Ready()
    {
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
        Status = GetNode<PartyStatusPage>("%StatusPage");
        Journal = GetNode<PartyJournalPage>("%JournalPage");

        _commands.Chosen += i => ShowPage(_offered[i]);
        _options.BackPressed += Back;
        _hints.Clicked += OnKey;
        foreach (var header in new[] { Items.Header, Status.Header }) header.KeyClicked += OnKey;
        Items.List.Chosen += _ => BeginUse();
        Items.List.Lit += _ => ShowHints();
        Stage.Hovered += i => { if (Page is PartyPage.Use or PartyPage.Give) PointAt(i); };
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

    public void Open(IPartySource source)
    {
        if (Visible) return;
        _source = source;
        ModalStack.Instance?.Push(this);
        GetTree().Paused = true;
        Show();
        _offered = CommandPages.Where(p => p != PartyPage.Journal || source.KnownCreatures.Count > 0).ToList();
        _commands.SetRows(_offered.Count, (row, i) => row.Text = _offered[i].ToString());
        Stage.SetParty(Party);
        ShowPage(PartyPage.Main);
    }

    public void Close()
    {
        if (!Visible) return;
        Hide();
        Release();
        Closed?.Invoke();
    }

    private void Release()
    {
        GetTree().Paused = false;
        ModalStack.Instance?.Pop(this);
    }

    private void Quit()
    {
        Close();
        QuitConfirmed?.Invoke();
    }

    private void ShowPage(PartyPage page)
    {
        Page = page;
        Stage.ShowPlates();
        bool items = page is PartyPage.Items or PartyPage.Use or PartyPage.Give;
        _commandPanel.Visible = page is PartyPage.Main or PartyPage.Quit || items;
        var column = page == PartyPage.Main ? CommandsAlone : CommandsBeside;
        _commandPanel.Position = new Vector2(column.X, _commandPanel.Position.Y);
        _commandPanel.Size = new Vector2(column.Y, 0);
        _commands.Active = page == PartyPage.Main;
        Items.Visible = items;
        Items.List.Active = page == PartyPage.Items;
        Status.Visible = page == PartyPage.Status;
        Journal.Visible = page == PartyPage.Journal;
        _optionsPage.Visible = page == PartyPage.Options;
        _quitPage.Visible = page == PartyPage.Quit;
        Stage.FrontPlate = page != PartyPage.Status;
        Stage.Visible = page is not (PartyPage.Options or PartyPage.Journal);
        _hintPanel.Visible = page != PartyPage.Options;
        switch (page)
        {
            case PartyPage.Items: ShowBag(keep: false); break;
            case PartyPage.Status: ShowSheet(); break;
            case PartyPage.Journal: Journal.Show(_source.KnownCreatures); break;
            case PartyPage.Options: _options.Open(); break;
            case PartyPage.Quit: _quitRows.Light(_quitRows.Rows.Count - 1); break;
        }
        ShowHints();
    }

    private void ShowSheet()
    {
        Status.Header.Show(Party.Select(h => h.Name).ToList(), Stage.Index);
        Status.Show(Stage.Pointed);
    }

    private void Back()
    {
        switch (Page)
        {
            case PartyPage.Main: Close(); break;
            case PartyPage.Use or PartyPage.Give: EndPick(); break;
            default: ShowPage(PartyPage.Main); break;
        }
    }

    /// <summary>Bring a hero to the front, and on a page about one hero show theirs.</summary>
    private void PointAt(int hero)
    {
        if (hero == Stage.Index || Page == PartyPage.Give && hero == _holder) return;
        Stage.Point(hero);
        if (Page == PartyPage.Items) ShowBag(keep: false);
        else if (Page == PartyPage.Status) ShowSheet();
        else if (Page is PartyPage.Use or PartyPage.Give) ShowPick();
    }

    private void StepHero(int by)
    {
        int next = Mathf.PosMod(Stage.Index + by, Party.Count);
        if (Page == PartyPage.Give && next == _holder) next = Mathf.PosMod(next + by, Party.Count);
        PointAt(next);
    }

    private void OnHeroClicked(int hero)
    {
        if (Page is PartyPage.Quit) return;
        PointAt(hero);
        if (Page is PartyPage.Use or PartyPage.Give && hero == Stage.Index) Confirm();
    }
}
