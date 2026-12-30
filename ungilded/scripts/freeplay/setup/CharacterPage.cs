using System;
using System.Collections.Generic;
using System.Linq;
using Ungilded.Data;

namespace Ungilded.Freeplay.Setup;

/// <summary>Who the player's own hero is: name, class and look.</summary>
public static class CharacterPage
{
    public static IReadOnlyList<SetupSlotGroup> Groups(SetupState state) =>
    [
        new("", [new NameSlot(state), new ClassSlot(state)]), new("Look", OwnHeroLook.Parts.Select(part => new LookSlot(state, part)).ToArray()),
    ];

    /// <summary>Give the hero any look.</summary>
    public static void Randomize(SetupState state)
    {
        if (OwnHeroes.SetLook(state.Progress, OwnHeroLook.Random(Random.Shared))) state.Save();
    }
}

/// <summary>A part or a color of the hero's sprite. Left and right go through its options.</summary>
public sealed class LookSlot(SetupState state, LookPart part) : SetupSlot(state, $"look:{part.Id}")
{
    public override SetupItem Row => new(Key, OwnHeroLook.Word(Current!)) { Lead = part.Name };
    public override string Title => part.Name;
    public override string? Current => OwnHeroLook.Of(State.Progress.Own!.Look, part);
    public override bool AtOnce => true;

    public override IReadOnlyList<SetupSection> Choices(SetupDraft draft)
        => [new("", part.Options.Select(option => new SetupItem(option, OwnHeroLook.Word(option)) { Ticked = option == Current ? true : null }).ToArray())];

    public override SetupDetail Detail(string choice, SetupDraft draft)
        => new(OwnHeroLook.Word(choice), "") { Action = choice == Current ? "Chosen" : "Choose", Enabled = choice != Current };

    public override bool Act(string choice, SetupDraft draft)
    {
        if (!OwnHeroes.SetLook(State.Progress, new Dictionary<string, string> { [part.Id] = choice })) return false;
        State.Save();
        return true;
    }

    /// <summary>Take the option <paramref name="by"/> places on. The last one leads to the first.</summary>
    public void Step(int by)
    {
        int count = part.Options.Length;
        Act(part.Options[(Array.IndexOf(part.Options, Current) + by + count) % count], new());
    }
}
