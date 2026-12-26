using System.Collections.Generic;

namespace Ungilded.Content;

/// <summary>Where one body stood as a <see cref="WaveFight"/> ended: metres from the north-west corner of the map the fight's board
/// lies on (x east, z south), and the way it faced on the same axes. <see cref="Art"/> names the creature whose sprite it wears.</summary>
public readonly record struct FightBody(float X, float Z, float FaceX, float FaceZ, string Art = "");

/// <summary>How a <see cref="WaveFight"/> ended, for the scene that goes on from there. Plain data, no Godot types.</summary>
public sealed record WaveFightEnd
{
    public required FightBody Player { get; init; }
    public required FightBody Friend { get; init; }
    public bool PlayerFell { get; init; }

    /// <summary>The enemies still on their feet.</summary>
    public required IReadOnlyList<FightBody> Standing { get; init; }

    /// <summary>The one in <see cref="Standing"/> that hit or grabbed the Friend, or when the Player dropped the nearest that may bite him.</summary>
    public required int Attacker { get; init; }
}
