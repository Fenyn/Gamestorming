using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

public partial class FieldPeople
{
    private readonly List<(string Screen, DoorHours Hours)> _hours = new();

    /// <summary>True when an exit is shut now: by a moment that shuts them all, or by its hours.</summary>
    /// <param name="lines">What the player gets to hear, or null for a label.</param>
    /// <param name="caller">Who says it, or null for lines that belong to the door.</param>
    internal bool ShutsDoor(string screen, string exit, out TalkEntry? lines, out WardPerson? caller)
    {
        (lines, caller) = (null, null);
        if (_moment != null)
        {
            lines = TalkEntry.Now(_moment.ExitTalks, State);
            return true;
        }
        var hours = _hours.Where(found => found.Screen == screen && found.Hours.Exit == exit).Select(found => found.Hours).ToList();
        if (hours.Count == 0 || hours.Any(span => span.IsOpen(State))) return false;
        caller = hours.Select(span => CalledBy(span.Calls)).FirstOrDefault(person => person != null);
        lines = caller != null ? TalkOf(caller) : TalkEntry.Now(hours.SelectMany(span => span.ShutTalks.Length > 0 ? span.ShutTalks : TalksOf(span.Name)), State);
        return true;
    }

    private WardPerson? CalledBy(StringName id) =>
        id.IsEmpty ? null : _people.Values.FirstOrDefault(person => person.PersonId == id && TalkOf(person) != null);
}
