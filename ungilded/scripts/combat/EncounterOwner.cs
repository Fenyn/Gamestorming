using System;
using System.Threading;
using System.Threading.Tasks;
using Ungilded.Tutorial;
using Godot;
using PF2e.Data;

namespace Ungilded.Combat;

/// <summary>
/// Owns one encounter at a time: the <see cref="CombatSession"/> (and through it the
/// <see cref="EngineEncounterScope"/>), the player-turn controller, the cancellation source and the
/// running loop. Stop cancels before it tears the session down, so a loop parked in a presenter wait
/// or on the player-turn gate unwinds without resuming on freed nodes.
/// </summary>
public partial class EncounterOwner : Node
{
    private CancellationTokenSource? _cts;

    /// <summary>The running encounter's session, or null between encounters.</summary>
    public CombatSession? Session { get; private set; }

    /// <summary>The running encounter's player-turn controller, or null between encounters.</summary>
    public PlayerTurnController? Controller { get; private set; }

    /// <summary>True from <see cref="Begin"/> until <see cref="Stop"/>.</summary>
    public bool Running => _cts != null;

    public CancellationToken Token => _cts?.Token ?? CancellationToken.None;

    /// <summary>Raised first in <see cref="Stop"/>, before the cancel: per-encounter subscriptions detach.</summary>
    public event Action? Stopping;

    /// <summary>Raised after the cancel and before the session teardown: views release their waits.</summary>
    public event Action? Cancelled;

    public bool IsCurrent(CombatSession session) => ReferenceEquals(Session, session);

    /// <summary>Set up a new session and its controller. Call <see cref="Stop"/> and
    /// <see cref="Release"/> on the previous encounter first. The session is current before its
    /// setup runs, so a setup that throws is still torn down by the next Stop.</summary>
    public CombatSession Begin(CombatSetup setup, ICreatureKnowledgeProvider? knowledge, TutorialHooks? tutorial)
    {
        if (Session != null) throw new InvalidOperationException("Release the previous encounter before a new one begins.");
        var session = new CombatSession();
        Session = session;
        session.Setup(setup, knowledge, tutorial);
        foreach (string correction in session.SetupCorrections)
            GD.PushWarning($"[CombatScene] {correction}");
        Controller = new PlayerTurnController(session.PlayerActions);
        _cts = new CancellationTokenSource();
        return session;
    }

    /// <summary>Start the encounter loop without awaiting it. The loop owns its error and
    /// cancellation handling; a fault that still escapes is logged as an editor error.</summary>
    public void Run(Func<CancellationToken, Task> loop)
    {
        loop(Token).ContinueWith(
            t => GD.PushError($"[CombatScene] Encounter loop faulted unexpectedly: {t.Exception}"),
            TaskContinuationOptions.OnlyOnFaulted);
    }

    /// <summary>Cancel the loop and release the session's engine services. Null-tolerant and
    /// idempotent; the events are raised on every call.</summary>
    public void Stop()
    {
        Stopping?.Invoke();
        _cts?.Cancel();
        Cancelled?.Invoke();
        Session?.Teardown();
        _cts?.Dispose();
        _cts = null;
    }

    /// <summary>Forget the stopped session, so handlers that still hold it see a stale session.</summary>
    public void ReleaseSession() => Session = null;

    /// <summary>End player control and forget the stopped session and controller.</summary>
    public void Release()
    {
        Controller?.EndControl();
        Controller = null;
        Session = null;
    }
}
