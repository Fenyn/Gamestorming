namespace Ungilded.Fx;

public enum MarkSize { Small, Medium, Big }

/// <summary>What one effect scene leaves, as tools/vfx/marks/build_marks.py worked it out.</summary>
/// <param name="Behind">Metres from the effect back to where it started.</param>
/// <param name="Palette">A key of <see cref="ThreeMarkTable.Palettes"/>.</param>
/// <param name="FromCreature">It starts at a creature, which stays clean.</param>
/// <param name="Also">A second kind that marks the floor too, for an ability with a character of its own.</param>
/// <param name="Cracks">The effect draws its own cracks, and the lasting ones take their place.</param>
/// <param name="Late">Seconds until it lands, when it falls or is thrown.</param>
/// <param name="Sweep">Seconds it takes to cross its area, or 0 for the usual time of its shape.</param>
public sealed record MarkEntry(string Kind, MarkSize Size, MarkShape Shape, float Reach, float Behind, string Palette, bool FromCreature, bool Cracks, string? Also = null, float Late = 0, float Sweep = 0);
