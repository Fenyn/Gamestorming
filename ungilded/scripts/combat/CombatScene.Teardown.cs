using Godot;

namespace Ungilded.Combat;

/// <summary>Stopping an encounter and putting the scene back in the state StartEncounter expects.</summary>
public partial class CombatScene
{
    /// <summary>Release combat-owned objects without touching terrain supplied by a dungeon.</summary>
    public void EndHostedEncounter()
    {
        ResetEncounter();
        GetNode<FighterPop>("%FighterPop").Show(false);
        Audio.SoundBoard.Instance?.LeaveFight();
        SetPresentationVisible(false);
        ProcessMode = ProcessModeEnum.Disabled;
        _terrain.SetLookActive(false);
    }

    /// <summary>The torn-down session may still resume once on the sync context; with the lifetime's
    /// session released, its handlers see a stale session and leave the freed HUD alone.</summary>
    public override void _ExitTree()
    {
        Ungilded.Settings.UserSettings.Changed -= ApplyUserSettings;
        _tutorial.StopListening();
        Audio.SoundBoard.Instance?.LeaveFight();
        StopEncounter();
        _encounter.ReleaseSession();
    }

    /// <summary>
    /// Stop the encounter loop and unwire everything it owns: log subscription, cancellation source,
    /// and the session (engine globals). Node children are NOT touched — the scene may be leaving
    /// the tree, where re-parenting children is unsafe; <see cref="ResetEncounter"/> adds that step,
    /// terrain included.
    /// Null-tolerant and idempotent, so it is safe before the first encounter and twice in a row.
    /// </summary>
    private void StopEncounter() => _encounter.Stop();

    /// <summary>Before the cancel: per-encounter subscriptions detach.</summary>
    private void OnEncounterStopping()
    {
        _presenter?.StopSpellEffects();
        StopWatchingRolls();
        _logBridge?.Dispose();
        _logBridge = null;
        _hidden.Unwatch();
        _groundItems?.Watch(null, null);
    }

    /// <summary>After the cancel, before the session teardown. The loop may be parked in a presenter
    /// pacing delay, a tween wait or on the player-turn gate; the cancel released those, so the
    /// views can let go without the loop resuming on freed nodes.</summary>
    private void OnEncounterCancelled()
    {
        _cameraRig?.CancelIntro();
        _cameraRig?.RestorePlanningView(true);
        EndIntro();
        GetNodeOrNull<FallenMoment>("%FallenMoment")?.Stop();
        _dice?.ClearRoll();
        _inspectPanel?.Render(null);
    }

    /// <summary>
    /// Put the scene back in the state <see cref="StartEncounter"/> expects. On top of
    /// <see cref="StopEncounter"/> it frees the previous encounter's unit tokens, damage popups and
    /// effect nodes, drops the presenter's unit registry (which would otherwise hold freed visuals),
    /// releases the controller, and clears the terrain back to the flat placeholder board. Called at
    /// the top of every StartEncounter, so the first call runs against an empty scene and does nothing.
    /// A board <see cref="BuildBoardAhead"/> put up for <paramref name="next"/> stays.
    /// </summary>
    private void ResetEncounter(CombatSetup? next = null)
    {
        StopEncounter();
        _projector.Reset();
        _board.Units.Reset();

        _encounter.Release();

        // Registrations first, nodes second: the map must never hand out a freed visual.
        _strip.Presenter = null;
        _presenter?.ClearUnits();
        _presenter = null!;

        FreeChildren(_unitLayer);
        FreeChildren(_popupLayer);
        GetNode<Ungilded.Hazards.HazardBoardView>("%RoomHazards").Clear();

        // Terrain last, after the loop is released and the session is unwired: nothing may still be
        // resolving a position against the map when its meshes and collider go away. Clear also shows
        // the checker plane again, which a generated map hid.
        if (next == null || !ReferenceEquals(_ahead?.Setup, next))
        {
            DropBoardAhead();
            _terrain.Clear();
        }
        _board.Borrow(null);

        _victoryBanner.HideResult();
        EndHudSlide();
        _journalPanel.Hide();
        _tutorial.ResetPresentation();
        _focus.ReleaseHolds();
    }

    /// <summary>
    /// Free every child of <paramref name="parent"/> NOW. RemoveChild before QueueFree, because
    /// QueueFree alone leaves the node in the tree until the end of the frame, and the caller
    /// (and its tests) reads the child count immediately after.
    /// </summary>
    private static void FreeChildren(Node parent)
    {
        foreach (var child in parent.GetChildren())
        {
            parent.RemoveChild(child);
            child.QueueFree();
        }
    }
}
