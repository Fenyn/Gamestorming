using Godot;
using System.Threading;
using System.Threading.Tasks;

namespace Ungilded.UI;

/// <summary>
/// Shows each resolved d20 without rolling gameplay dice. A pixel die rolls across the panel, takes in its modifiers
/// and makes way for the result, and then the damage dice of a hit roll and make way for the damage; a result the engine sent with no die fills the row directly; with the dice reveal off only the settled row
/// shows. In a fight <see cref="CenterRoll"/> plays the same beats over the board.
/// One roll shows at a time: <see cref="Ungilded.Combat.RollDirector"/> hands each over as the board reaches it and
/// awaits its outcome.
/// A click, Enter or Esc skips a beat to the settled row.
/// </summary>
public partial class DiceRollPanel : PanelContainer
{
    private enum Phase { Idle, Beat, Settled }

    protected sealed class Pending
    {
        public required CombatRoll Roll;
        public required string Context;
        public required TaskCompletionSource Result;
        /// <summary>The damage dice have made way for the number, or there are none to roll.</summary>
        public bool DiceDone;
        public RollDamage? Damage;
        /// <summary>The roll's place in the combat log, or null for its newest action.</summary>
        public LogSpot? Place;
        /// <summary>Its result has shown before; only its damage is new.</summary>
        public bool Again;
    }

    protected RollDie _die = null!;
    protected DamageDice _dice = null!;
    protected RollModifiers _modifiers = null!;
    private RollFaceView _from = null!;
    private RollFaceView _to = null!;
    private Label _label = null!;
    private Label _outcome = null!;
    protected Pending? _current;
    private Phase _phase;
    protected Tween? _tween;
    private bool _animationsEnabled = true;

    [Export] public bool AnimationsEnabled
    {
        get => _animationsEnabled;
        set { _animationsEnabled = value; if (!value) ClearRoll(); }
    }

    /// <summary>Multiplier on every beat, hold and fade: 1.25 plays them a quarter slower.</summary>
    public float Pace { get; set; } = 1f;

    protected Tween NewTween() => CreateTween().SetSpeedScale(1f / Pace);

    /// <summary>True from the outcome's arrival until the row fades.</summary>
    public bool ResultShowing { get; private set; }

    /// <summary>True while the row shows the finished roll.</summary>
    public bool Settled => _phase == Phase.Settled;

    /// <summary>The action the showing roll belongs to, as the log titled it.</summary>
    public string Context { get; private set; } = "";

    /// <summary>The die's own number while it shows, or 0.</summary>
    public int DieNumber => _die.Number;

    /// <summary>The total on the die once its modifiers have joined it.</summary>
    public int? DieTotal => _die.Total;

    /// <summary>The two sides of the roll on show, or of the last one.</summary>
    public RollFighter? FromSide => _last?.Roll.Card.From;
    public RollFighter? ToSide => _last?.Roll.Card.To;

    /// <summary>The roll on show, or null.</summary>
    public CombatRoll? Showing => _current?.Roll;

    /// <summary>Wait until the roll on show has reached its outcome.</summary>
    public async Task WaitForResultsAsync(CancellationToken token = default)
    {
        token.ThrowIfCancellationRequested();
        if (_current != null) await _current.Result.Task.WaitAsync(token);
    }

    /// <summary>Wait until the roll on show is in the log, or <paramref name="lead"/> seconds before that.</summary>
    public virtual Task WaitForLandingAsync(float lead = 0, CancellationToken token = default) => Task.CompletedTask;

    public override void _Ready()
    {
        _die = GetNode<RollDie>("%Die");
        _dice = GetNode<DamageDice>("%DamageDice");
        _modifiers = GetNode<RollModifiers>("%Modifiers");
        BindRow();
        ClearRoll();
    }

    protected virtual void BindRow()
    {
        _from = GetNode<RollFaceView>("%From");
        _to = GetNode<RollFaceView>("%To");
        _label = GetNode<Label>("%RollLabel");
        _outcome = GetNode<Label>("%RollOutcome");
        _damage = GetNode<Control>("%RollDamage");
        _damageAmount = GetNode<Label>("%DamageAmount");
        _damageTypes = GetNode<Label>("%DamageTypes");
    }

    public void ClearRoll()
    {
        _tween?.Kill();
        _tween = null;
        ClearDie();
        _dice.Clear();
        _current?.Result.TrySetResult();
        _current = null;
        _phase = Phase.Idle;
        ResultShowing = false;
        _last = null;
        _pinned = false;
        _resting = _fading = false;
        _hold = HoldKind.None;
        PutAway();
    }

    /// <summary>Bring the whole row on screen for a roll. <paramref name="done"/>: it has no die left to throw.</summary>
    protected virtual void BringUp(bool done) => KeepUp();

    /// <summary>The whole row, back from a fade.</summary>
    protected virtual void KeepUp()
    {
        Modulate = Modulate with { A = 1 };
        Visible = true;
    }

    protected virtual void PutAway() => Visible = false;

    private void ClearDie()
    {
        _die.Clear();
        _modifiers.Clear();
    }

    public override void _ExitTree() => ClearRoll();

    /// <summary>Put a roll on the panel in place of the one there. The task ends once its outcome and damage are up.</summary>
    /// <param name="damage">The damage the row prints.</param>
    /// <param name="settled">Straight to the result, for a roll that has played already.</param>
    /// <param name="place">The line of the combat log the roll belongs to.</param>
    public Task ShowRoll(CombatRoll roll, string context, RollDamage? damage = null, bool settled = false, LogSpot? place = null)
    {
        var result = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        var next = new Pending { Roll = roll, Context = context, Result = result, Damage = damage, Place = place, Again = settled };
        Replacing();
        _tween?.Kill();
        _current?.Result.TrySetResult();
        Start(next, settled || !AnimationsEnabled);
        return result.Task;
    }

    /// <summary>Another roll takes the place of the one on show.</summary>
    protected virtual void Replacing() { }

    private void Start(Pending next, bool settled)
    {
        _resting = _fading = false;
        _current = next;
        _last = next;
        _hold = HoldKind.None;
        Context = next.Context;
        ResultShowing = false;
        ClearDie();
        _dice.Clear();
        next.DiceDone = !AnimationsEnabled || !(next.Damage?.Dice.Count > 0);
        FillRow(next.Roll, next.Damage);
        BringUp(next.DiceDone && (settled || !next.Roll.HasDie));
        _phase = Phase.Beat;
        if (settled)
        {
            ShowSettledRow();
            AfterResult();
        }
        else if (next.Roll.HasDie) BuildDie(next.Roll);
        else BuildShort();
    }

    /// <summary>The result is up: roll the damage dice, or finish the row.</summary>
    protected void AfterResult()
    {
        if (_current is { DiceDone: false }) RollDamageDice(_current);
        else Settle();
    }

    private void Settle()
    {
        Arrive();
        _tween = NewTween();
        AppendHoldAndFade();
    }

    /// <summary>The outcome and its damage have arrived: release the presenter.</summary>
    private void Arrive()
    {
        _phase = Phase.Settled;
        ResultShowing = true;
        _current?.Result.TrySetResult();
    }

    public override void _Input(InputEvent input)
    {
        if (_phase != Phase.Beat) return;
        if (!IsSkip(input)) return;
        Skip();
        GetViewport()?.SetInputAsHandled();
    }

    public static bool IsSkip(InputEvent input)
        => input is InputEventMouseButton { Pressed: true, ButtonIndex: MouseButton.Left or MouseButton.Right }
            || input.IsActionPressed(InputNames.Confirm) || input.IsActionPressed(InputNames.Decline);

    /// <summary>Jump the showing beat to the settled row and release the presenter.</summary>
    public virtual void Skip()
    {
        if (_phase != Phase.Beat || _current == null) return;
        _tween?.Kill();
        ClearDie();
        _dice.Clear();
        _current.DiceDone = true;
        ShowSettledRow();
        KeepUp();
        Settle();
    }
}
