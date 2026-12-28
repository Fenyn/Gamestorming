using System.Collections.Generic;
using Godot;
using PF2e.Data;

namespace Ungilded.Combat;

/// <summary>One known fact as the ghost page shows it.</summary>
/// <param name="Colour">Its own colour, for a weakness, or null for the colour of the result.</param>
public sealed record StudyFact(CreatureKnowledgeField Field, string Value, Color? Colour);

/// <summary>What the journal holds about a creature as its study begins. It never carries a fact the party has not learned.</summary>
/// <param name="Level">Shown only once every fact is known.</param>
public sealed record StudySubject(string Name, int Level, IReadOnlyList<StudyFact> Known);
