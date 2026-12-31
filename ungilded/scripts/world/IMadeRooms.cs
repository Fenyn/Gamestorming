using System.Collections.Generic;
using PF2e.MapGen;
using Ungilded.Content;
using Ungilded.Data;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>Rooms made while the game runs (a dungeon), in place of painted screens. Each one stands on a floor of its
/// own, so one is built at a time, and its doorways lead to the others.</summary>
public interface IMadeRooms
{
    /// <summary>Read again each time a room is built.</summary>
    IReadOnlyList<ScreenDefinition> Definitions { get; }

    /// <summary>The party goes into a room. The call comes before the room is built.</summary>
    void Entering(string room, string exit);

    /// <summary>The scene of one room, with its exits and spots. It is not in the tree yet.</summary>
    ScreenScene Scene(string room);

    /// <summary>False for a square nobody walks on, in room squares: deep water, a boulder.</summary>
    bool CanStand(string room, PF2eVec square);

    FieldEncounter FightOf(string room, ScreenRoamerData mark);

    EnemySpriteDefinition? SpriteOf(FieldEncounter fight);

    /// <summary>What to say over a doorway that is shut, or null for one the party can use.</summary>
    string? ShutText(string room, string exit);

    /// <summary>A spot the party can use again and again, as a camp.</summary>
    bool Repeats(string room, string spot);

    /// <summary>False for a spot the party can't use now: a find nobody has noticed, or one that is used up.</summary>
    bool IsOpen(string room, string spot);

    /// <summary>A room as it looks now. In its definition the secret doors stand open.</summary>
    MapLayout Shown(string room);

    /// <summary>The exits of a room that are secret doors nobody has opened.</summary>
    IReadOnlyList<string> SecretExits(string room);

    /// <summary>The exit of the secret door that a spot opens, or null.</summary>
    string? SecretBehind(string room, string spot);

    /// <summary><see cref="Shown"/> with one of those doors open.</summary>
    MapLayout ShownWith(string room, string exit);

    /// <summary>The finds of a room that show as used up.</summary>
    IReadOnlyCollection<string> UsedFinds(string room);
}
