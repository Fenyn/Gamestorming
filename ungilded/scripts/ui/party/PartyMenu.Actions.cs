using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Content;
using Ungilded.Settings;

namespace Ungilded.UI;

/// <summary>Actions: choose one, then the hero it is for.</summary>
public partial class PartyMenu
{
    /// <summary>The roll panel's pace for each Combat speed option. A little quicker than a fight's.</summary>
    [Export] public float SlowRollPace { get; set; }
    [Export] public float NormalRollPace { get; set; }
    [Export] public float FastRollPace { get; set; }

    public PartyActionsPage Actions { get; private set; } = null!;

    /// <summary>The fight's roll panel.</summary>
    public DiceRollPanel Dice { get; private set; } = null!;

    /// <summary>True until a check has reached its outcome. The keys only skip it then.</summary>
    public bool Rolling { get; private set; }

    private float RollPace => UserSettings.CombatSpeed switch
    {
        CombatSpeed.Slow => SlowRollPace,
        CombatSpeed.Fast => FastRollPace,
        _ => NormalRollPace,
    };

    private bool Treats(int hero) => Actions.LitAction is { } action && _source.Actions.CanHelp(action.Id, Party[hero]);

    private string TreatedMark(int hero) => Actions.LitAction is { } action && _source.Actions.Used(action.Id, Party[hero]) ? Actions.TreatedText : "";

    private bool AnyoneTreated => Enumerable.Range(0, Party.Count).Any(Treats);

    private void WireActions()
    {
        Actions = GetNode<PartyActionsPage>("%ActionsPage");
        Dice = GetNode<DiceRollPanel>("%DiceRoll");
        Actions.List.Chosen += _ => BeginTreat();
        Actions.List.Lit += _ => ShowHints();
    }

    private void BeginTreat()
    {
        if (Page != PartyPage.Actions || !AnyoneTreated) return;
        ShowPage(PartyPage.Treat);
        PointAtWorstHurt(Treats);
        ShowPatients();
    }

    private void ShowPatients()
    {
        Stage.ShowPlates(gain: i => _source.Actions.MostHealing(Actions.LitAction!.Id, Party[i]), mark: TreatedMark);
        ShowHints();
    }

    /// <summary>The party has the result before the die rolls, so leaving the menu can't undo it. The screen shows it once the dice land.</summary>
    private async Task Treat()
    {
        int hero = Stage.Index;
        if (Actions.LitAction is not { } action || _source.Actions.Do(action.Id, Party[hero]) is not { } result) return;
        (Dice.AnimationsEnabled, Dice.Pace) = (UserSettings.DiceReveal, RollPace);
        Rolling = true;
        ShowHints();
        await Dice.ShowRoll(FieldActionRoll.Check(result, Party[hero]), action.Name, FieldActionRoll.Change(result));
        Rolling = false;
        if (!Visible || Page != PartyPage.Treat) return;
        Stage.ShowPlates(mark: TreatedMark);
        if (result.HpChange != 0) Stage.Figures[hero].Pop($"{result.HpChange:+0;-0} HP", bad: result.HpChange < 0, hold: true);
        PartyChanged?.Invoke();
        Page = PartyPage.Actions;
        Actions.Show(_source.Actions.All(), keep: true);
        Actions.List.Active = true;
        ShowHints();
    }

    /// <summary>Take the last check and its number off the screen.</summary>
    private void ClearOutcome()
    {
        Stage.ClearPops();
        Dice.ClearRoll();
    }

    private void EndTreat()
    {
        Stage.ShowPlates(mark: TreatedMark);
        Page = PartyPage.Actions;
        Actions.List.Active = true;
        ShowHints();
    }
}
