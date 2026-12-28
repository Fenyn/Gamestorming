using Godot;

namespace Ungilded.Freeplay;

/// <summary>The expedition chrome: the stat strip along the top, the Menu panel with Abandon run and
/// Title, and the party cards along the bottom.</summary>
public partial class FreeplayDirector
{
    [Export] public PackedScene HeroCardScene { get; set; } = null!;

    private RunStatTile _dayTile = null!, _timeTile = null!, _threatTile = null!;
    private RunStatTile _levelTile = null!, _goldTile = null!, _potionTile = null!;
    private Control _stats = null!, _runMenu = null!, _abandonConfirm = null!, _rightColumn = null!, _leftColumn = null!;
    private float _leftShare;
    private Button _menuButton = null!, _abandonButton = null!;
    private HBoxContainer _partyStrip = null!;

    private void WireRunHeader()
    {
        _stats = GetNode<Control>("%Stats");
        _dayTile = GetNode<RunStatTile>("%DayTile");
        _timeTile = GetNode<RunStatTile>("%TimeTile");
        _threatTile = GetNode<RunStatTile>("%ThreatTile");
        _levelTile = GetNode<RunStatTile>("%LevelTile");
        _goldTile = GetNode<RunStatTile>("%GoldTile");
        _potionTile = GetNode<RunStatTile>("%PotionTile");
        _partyStrip = GetNode<HBoxContainer>("%PartyStrip");
        _rightColumn = GetNode<Control>("%Right");
        _leftColumn = GetNode<Control>("%Left");
        _leftShare = _leftColumn.SizeFlagsStretchRatio;
        _runMenu = GetNode<Control>("%RunMenu");
        _abandonConfirm = GetNode<Control>("%AbandonConfirm");
        _menuButton = GetNode<Button>("%MenuButton");
        _abandonButton = GetNode<Button>("%AbandonButton");
        _menuButton.Toggled += SetRunMenu;
        _abandonButton.Pressed += () => { _abandonButton.Visible = false; _abandonConfirm.Visible = true; };
        GetNode<Button>("%AbandonNo").Pressed += () => SetRunMenu(false);
        GetNode<Button>("%AbandonYes").Pressed += () => Guard(AbandonRun);
    }

    private void SetRunMenu(bool open)
    {
        _menuButton.SetPressedNoSignal(open);
        _runMenu.Visible = open;
        _abandonButton.Visible = true;
        _abandonConfirm.Visible = false;
    }

    /// <summary>End the expedition and return to party building; banked progress stays.</summary>
    public void AbandonRun()
    {
        SetRunMenu(false);
        EndRun(false, abandoned: true);
    }

    /// <summary>Offer Abandon run in the Esc pause menu while a fight runs, or withdraw it.</summary>
    private void SetPauseAbandon(bool offered)
    {
        if (UI.PauseMenu.Instance is not { } menu) return;
        if (offered) menu.AbandonRun = AbandonFromCombat;
        else if (menu.AbandonRun == AbandonFromCombat) menu.AbandonRun = null;
    }

    /// <summary>Abandon from the pause menu mid-fight: tear the encounter down, then end the run as
    /// <see cref="AbandonRun"/> does. The fight's result is never recorded.</summary>
    public void AbandonFromCombat() => Guard(() =>
    {
        SetPauseAbandon(false);
        _combat?.EndHostedEncounter();
        _combatFinished = false;
        Session.Run.PendingOutcome = null;
        AbandonRun();
    });

    /// <summary>The strip and Menu show only while an expedition runs; Abandon run hides once it is
    /// lost, where the defeat screen's button takes over.</summary>
    private void ResetRunChrome()
    {
        SetRunMenu(false);
        bool running = Session.Progress.Run != null;
        _stats.Visible = running;
        _menuButton.Visible = running;
        _abandonButton.Disabled = !running || Session.Run.Defeated;
        _partyStrip.Visible = false;
        _rightColumn.Visible = true;
        _leftColumn.SizeFlagsStretchRatio = _leftShare;
        foreach (var child in _partyStrip.GetChildren()) { _partyStrip.RemoveChild(child); child.QueueFree(); }
        _heroCards.Clear();
    }

    private readonly System.Collections.Generic.List<RunHeroCard> _heroCards = new();

    /// <summary>The hero cards along the bottom, in party order, as the last refresh drew them. Spikes read them.</summary>
    public System.Collections.Generic.IReadOnlyList<RunHeroCard> HeroCards => _heroCards;

    private void PresentRunStats(FreeplayRun run)
    {
        _dayTile.Present($"{run.Day}");
        _timeTile.Present($"{run.Hours % 24:00}:00");
        _threatTile.Present($"{run.Threat}", null, run.Dungeon == null ? "Threat rises each day. Travel and rest advance time."
            : "The level of the monsters. It rises by 1 on each floor and with rest.");
        _potionTile.Present($"{run.Potions}", null, "Healing potions. Each restores 1d8 HP outside combat.");
        if (Home != null) { PresentTripStats(run); return; }
        if (run.Level >= MaximumLevel) _levelTile.Present($"{run.Level}");
        else
        {
            int needed = Session.Rules.PartyXpRequired(run.Level);
            _levelTile.Present($"{run.Level}", (float)run.Experience / needed, $"XP {run.Experience} / {needed}");
        }
        _goldTile.Present($"{run.Gold}", null, "Run gold. It expires when the expedition ends; 25 gold banks 1 point on return.");
    }

    private RunHeroCard AddHeroCard()
    {
        var card = HeroCardScene.Instantiate<RunHeroCard>();
        _partyStrip.AddChild(card);
        _heroCards.Add(card);
        _partyStrip.Visible = true;
        return card;
    }
}
