using System.Collections.Generic;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>What the controller's cursor moves over: squares, grid intersections (a burst), points
/// half a square apart (a cone or line), or squares with nothing to choose.</summary>
public enum PadAimKind { Look, Square, Corner, Point }

/// <summary>What the controller's cursor aims at now.</summary>
/// <param name="Home">The square of the creature that acts.</param>
/// <param name="Targets">The squares the next-target button visits.</param>
/// <param name="Legal">The aim points an area may start at. Empty when any square will do.</param>
/// <param name="Layers">The shoulders change the height of the move.</param>
public sealed record PadAim(PlayerTurnMode Mode, PadAimKind Kind, PF2eVec Home,
    IReadOnlyList<PF2eVec> Targets, IReadOnlyCollection<PF2eVec> Legal, bool Layers);
