using System;
using Godot;

namespace Ungilded.World;

/// <summary>What a story step, a played spot and a shut gate change in more than one part of a field.</summary>
public partial class FieldSegment
{
    /// <summary>Screen id and exit id of a shut exit the leader tried.</summary>
    public event Action<string, string>? GateRefused;

    /// <summary>Count a step as done. What it swaps changes at once; the rest follows once the party is free
    /// (<see cref="FieldPeople.SettleSteps"/>).</summary>
    public void MarkStep(string step)
    {
        if (!State.MarkStep(step)) return;
        People.ShowSwaps();
        Actors.ShowThings();
        People.GiveLantern();
    }

    /// <summary>Count a spot as played and open whatever it gated.</summary>
    public void MarkPlayed(string screen, string spot)
    {
        State.PlayedSpots.Add((screen, spot));
        Gates.OpenGates();
        Gates.SetStays();
        Interactions.SetGlints();
    }

    /// <summary>Show what the played spots emptied, but not what the beat <paramref name="keepFor"/> takes from a body.</summary>
    public void SetLooted(string keepFor = "")
    {
        Interactions.ShowLooted(keepFor);
        Gates.SetStays();
        Interactions.SetGlints();
    }

    private void RefuseGate(string screen, string exitId, Vector3 at)
    {
        GD.Print($"[FieldSegment] exit {screen}:{exitId} is shut");
        bool keyed = Rules.ExitData(screen, exitId).Keyed;
        Cue.ShowLabel(keyed ? Gates.LockedText : Gates.FloodedText, at);
        if (keyed) Audio.SoundBoard.Instance?.Play("gate_locked");
        Framing.NoteDrowned(Water.HasFlood(screen, exitId) ? at : null);
        GateRefused?.Invoke(screen, exitId);
    }

    private void OnGateBumped(FieldGate gate)
    {
        if (Blocked || Gates.Unlock(gate.ScreenId, gate.ExitId)) return;
        if (Gates.IsNewPush(gate.ScreenId, gate.ExitId)) RefuseGate(gate.ScreenId, gate.ExitId, Floor.ExitCentre(gate.ScreenId, gate.ExitId));
    }
}
