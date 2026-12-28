using System;
using System.Collections.Generic;
using Godot;

namespace Ungilded.Freeplay.Setup;

/// <summary>A choice from a plain list that changes the build at once: gear, a daily choice or a signature spell.</summary>
public sealed class OptionSlot(SetupState state, string key, string title) : SetupSlot(state, key)
{
    public string Value { get; init; } = "";
    public string Lead { get; init; } = "";
    public string Meta { get; init; } = "";
    public string Hover { get; init; } = "";
    public Texture2D? Icon { get; init; }
    public bool Dim { get; init; }
    public string? Chosen { get; init; }
    public required Func<IReadOnlyList<SetupSection>> Options { get; init; }
    public required Func<string, SetupDetail> Describe { get; init; }
    public required Func<string, FreeplayBuild> With { get; init; }

    public override SetupItem Row => new(Key, Value) { Lead = Lead, Icon = Icon, Hover = Hover, Tone = Dim ? SetupTone.Dim : SetupTone.Plain };
    public override string Title => title;
    public override string Note => Meta;
    public override string? Current => Chosen;
    public override IReadOnlyList<SetupSection> Choices(SetupDraft draft) => Options();
    public override SetupDetail Detail(string choice, SetupDraft draft) => Describe(choice);
    public override bool Act(string choice, SetupDraft draft) => Describe(choice).Enabled && State.Set(With(choice));
}
