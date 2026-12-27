using System.Collections.Generic;

namespace Ungilded.Content;

/// <summary>Where one body stood as a <see cref="WaveFight"/> ended: metres from the north-west corner of the map the fight's board
/// lies on (x east, z south), and the way it faced on the same axes. <see cref="Art"/> names the creature whose sprite it wears.</summary>
public readonly record struct FightBody(float X, float Z, float FaceX, float FaceZ, string Art = "");

/// <summary>Where the camera of a fight stood: the point it turns about (metres on the map, and over its floor), its angles in degrees, its
/// distance, and how far that point sits from the middle of the picture, in picture heights.</summary>
public readonly record struct FightView(float X, float Up, float Z, float Yaw, float Pitch, float Distance, float ShiftX, float ShiftY);

/// <summary>How a <see cref="WaveFight"/> ended, for the scene that goes on from there. Plain data, no Godot types.</summary>
public sealed record WaveFightEnd
{
    public required FightBody Player { get; init; }
    public required FightBody Friend { get; init; }
    public bool PlayerFell { get; init; }
    public bool FriendFell { get; init; }

    /// <summary>The fight stopped on the hit of a bite, with <see cref="Attacker"/> in the middle of its strike.</summary>
    public bool Bitten { get; init; }

    /// <summary>The picture of the fight as it stopped, for a scene that goes on from it. Null: the screen goes black between them.</summary>
    public FightView? View { get; init; }

    /// <summary>The enemies still on their feet.</summary>
    public required IReadOnlyList<FightBody> Standing { get; init; }

    /// <summary>The one in <see cref="Standing"/> that hit or grabbed the Friend, or when the Player dropped the nearest that may bite him.</summary>
    public required int Attacker { get; init; }
}
