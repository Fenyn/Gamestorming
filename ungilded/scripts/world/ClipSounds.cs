using System;
using Godot;

namespace Ungilded.World;

/// <summary>The sounds of someone's clips, each on its picture. In <see cref="ClipThing.Clips"/> 1 is the first of <see cref="Sounds"/>, 2 the
/// second, and 0 is silent.</summary>
public partial class ClipSounds : ClipThing
{
    /// <summary>Names in the sound bank.</summary>
    [Export] public string[] Sounds { get; set; } = Array.Empty<string>();

    protected override void Apply(float before, float sound)
    {
        if ((int)sound is > 0 and var place && place <= Sounds.Length) Audio.SoundBoard.Instance?.Play(Sounds[place - 1]);
    }
}
