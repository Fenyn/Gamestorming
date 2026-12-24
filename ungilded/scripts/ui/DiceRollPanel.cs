using Godot;
using System.Threading;
using System.Threading.Tasks;

namespace Ungilded.UI;

/// <summary>
/// Shows each resolved d20 without rolling gameplay dice. A pixel die rolls across the panel and makes way for the
/// result; a result the engine sent with no die fills the row directly; with the dice reveal off only the settled row
/// shows.
/// One roll shows at a time: <see cref="Ungilded.Combat.RollDirector"/> hands each over as the board reaches it and
/// awaits its outcome.
/// A click, Enter or Esc skips a beat to the settled row.
/// </summary>
public partial class DiceRollPanel : PanelContainer
{
    private enum Phase { Idle, Beat, Settled }

    private sealed class Pending
    {
        public required CombatRoll Roll;
        public required string Context;
        public required TaskCompletionSource Result;
        public RollDamage? Damage;
    }

    private RollDie _die = null!;
    private RollFaceView _from = null!;
    private RollFaceView _to = null!;
    private Label _label = null!;
    private Label _outcome = null!;
    private Control _row = null!;
    private Pending? _current;
    private Phase _phase;
    private Tween? _tween;
    private bool _animationsEnabled = true;

    [Export] public bool AnimationsEnabled
    {
        get => _animationsEnabled;
        set { _animationsEnabled = value; if (!value) ClearRoll(); }
    }

    /// <summary>Multiplier on every beat, hold and fade: 1.25 plays them a quarter slower.</summary>
    public float Pace { get; set; } = 1f;

    private Tween NewTween() => CreateTween().SetSpeedScale(1f / Pace);

    /// <summary>True from the outcome's arrival until the row fades.</summary>
    public bool ResultShowing { get; private set; }

    /// <summary>True while the row shows the finished roll.</summary>
    public bool Settled => _phase == Phase.Settled;

    /// <summary>The action the showing roll belongs to, as the log titled it.</summary>
    public string Context { get; private set; } = "";

    /// <summary>The number the die shows, or 0 with no landed die on the panel.</summary>
    public int DieNumber => _die.Number;

    /// <summary>The roll on show, or null.</summary>
    public CombatRoll? Showing => _current?.Roll;

    /// <summary>Wait until the roll on show has reached its outcome.</summary>
    public async Task WaitForResultsAsync(CancellationToken token = default)
    {
        token.ThrowIfCancellationRequested();
        if (_current != null) await _current.Result.Task.WaitAsync(token);
    }

    public override void _Ready()
    {
        _die = GetNode<RollDie>("%Die");
        _from = GetNode<RollFaceView>("%From");
        _to = GetNode<RollFaceView>("%To");
        _label = GetNode<Label>("%RollLabel");
        _outcome = GetNode<Label>("%RollOutcome");
        _damage = GetNode<Control>("%RollDamage");
        _damageAmount = GetNode<Label>("%DamageAmount");
        _damageTypes = GetNode<Label>("%DamageTypes");
        _row = GetNode<Control>("%Row");
        ClearRoll();
    }

    public void ClearRoll()
    {
        _tween?.Kill();
        _tween = null;
        _die.Clear();
        _current?.Result.TrySetResult();
        _current = null;
        _phase = Phase.Idle;
        ResultShowing = false;
        _last = null;
        _pinned = false;
        _resting = false;
        _hold = HoldKind.None;
        Visible = false;
    }

    public override void _ExitTree() => ClearRoll();

    /// <summary>Put a roll on the panel in place of the one there. The task ends at its outcome.</summary>
    /// <param name="damage">The damage the row prints.</param>
    /// <param name="settled">Straight to the finished row, for a roll that has played already.</param>
    public Task ShowRoll(CombatRoll roll, string context, RollDamage? damage = null, bool settled = false)
    {
        var result = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        var next = new Pending { Roll = roll, Context = context, Result = result, Damage = damage };
        _tween?.Kill();
        _current?.Result.TrySetResult();
        Start(next, settled || !AnimationsEnabled);
        return result.Task;
    }

    private void Start(Pending next, bool settled)
    {
        _resting = false;
        _current = next;
        _last = next;
        _hold = HoldKind.None;
        Context = next.Context;
        ResultShowing = false;
        _die.Clear();
        FillRow(next.Roll, next.Damage);
        Modulate = Modulate with { A = 1 };
        Visible = true;
        _phase = Phase.Beat;
        _tween = NewTween();
        if (settled)
        {
            ShowSettledRow();
            Arrive();
        }
        else if (next.Roll.HasDie) BuildDie(next.Roll);
        else BuildShort();
        AppendHoldAndFade();
    }

    /// <summary>The outcome has arrived: release the presenter.</summary>
    private void Arrive()
    {
        _phase = Phase.Settled;
        ResultShowing = true;
        _current?.Result.TrySetResult();
    }

    public override void _Input(InputEvent input)
    {
        if (_phase != Phase.Beat) return;
        bool skip = input is InputEventMouseButton { Pressed: true, ButtonIndex: MouseButton.Left or MouseButton.Right }
            || input.IsActionPressed(InputNames.Confirm) || input.IsActionPressed(InputNames.Decline);
        if (!skip) return;
        Skip();
        GetViewport()?.SetInputAsHandled();
    }

    /// <summary>Jump the showing beat to the settled row and release the presenter.</summary>
    public void Skip()
    {
        if (_phase != Phase.Beat || _current == null) return;
        _tween?.Kill();
        _die.Clear();
        ShowSettledRow();
        Modulate = Modulate with { A = 1 };
        Arrive();
        _tween = NewTween();
        AppendHoldAndFade();
    }
}
