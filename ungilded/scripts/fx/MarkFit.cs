using System.Collections.Generic;
using Godot;

namespace Ungilded.Fx;

/// <summary>Makes a kind's look fit one effect: its area, its colours and how much it may leave.</summary>
public static class MarkFit
{
    private const float ConeSweepSeconds = 0.35f, BurstSweepSeconds = 0.18f;
    private static readonly string[] OwnCracks = { "Pattern" };
    /// <summary>Loose slabs of a big quake, and how long they lie before they shrink off the broken floor.</summary>
    private const string OwnSlabs = "Slab*";
    private static readonly Vector2 SlabSeconds = new(0.34f, 0.3f);

    public static ThreeMarkLook Fit(ThreeMarkLook kind, MarkEntry entry)
    {
        var look = (ThreeMarkLook)kind.Duplicate();
        (look.Shape, look.Reach, look.SourceBehind, look.SourceIsCreature, look.Weight) = (entry.Shape, entry.Reach, entry.Behind, entry.FromCreature, (int)entry.Size);
        // These belong to the one effect the look was drawn for.
        (look.Families, look.Replaces, look.Crumbles) = (System.Array.Empty<string>(), System.Array.Empty<string>(), "");
        look.SweepSeconds = entry.Sweep > 0 ? entry.Sweep : entry.Shape is MarkShape.Cone or MarkShape.Line ? ConeSweepSeconds : BurstSweepSeconds;
        if (entry.Shape == MarkShape.Line) look.LightCount = 2;
        if (entry.Cracks && entry.Size != MarkSize.Small && look.Ground is (GroundMarkKind.Cracks or GroundMarkKind.Broken)) look.Replaces = OwnCracks;
        if (entry.Cracks && entry.Size == MarkSize.Big) (look.Crumbles, look.CrumbleSeconds) = (OwnSlabs, SlabSeconds);
        Tint(look, entry.Palette);
        if (entry.Size == MarkSize.Big) return look;

        bool small = entry.Size == MarkSize.Small;
        look.BodyCover *= small ? 0.9f : 0.95f;
        look.BodySeconds *= new Vector3(1, small ? 0.75f : 0.85f, small ? 0.8f : 0.9f);
        look.BodyHeatSeconds *= small ? 0.85f : 0.9f;
        look.LightCount = small ? 0 : Mathf.Min(look.LightCount, 1);
        look.LightPeak *= look.Gutters ? 1 : 0.5f;
        look.LightSeconds *= look.Gutters ? 0.5f : 0.7f;
        look.LightRange = Mathf.Min(look.LightRange, 5);
        if (small) { look.Gutters = false; look.Ground = GroundMarkKind.None; }
        look.GroundOpacity *= 0.85f;
        look.GroundHeatSeconds *= 0.85f;
        look.GroundSeconds = new Vector3(2.6f, 1.8f, 0);
        look.FaintShare = 0;
        look.Rubble /= 3;
        return look;
    }

    private static void Tint(ThreeMarkLook look, string palette)
    {
        // Blood is red whatever drew it.
        if (look.Bleeds) return;
        // A fire of another colour keeps its soot and changes its glow.
        bool recoloured = palette.Contains('_');
        if (look.Tint == MarkTint.Own && !recoloured || !ThreeMarkTable.Palettes.TryGetValue(palette, out var paint)) return;
        look.BodyGlow = look.GroundGlow = paint.Glow;
        look.LightColour = Gradient(paint.Glow.Lerp(Colors.White, 0.35f), paint.Glow, paint.Pale);
        if (look.Tint != MarkTint.All) return;
        (look.BodyDark, look.BodyPale) = (paint.Dark, paint.Pale);
        (look.GroundDark, look.GroundPale) = (paint.Dark, paint.Pale);
    }

    private static Gradient Gradient(Color first, Color main, Color last)
        => new() { Offsets = new[] { 0f, 0.25f, 1f }, Colors = new[] { Full(first), Full(main), Full(last) } };

    /// <summary>The colour at full brightness, since the energy sets how bright the lamp is.</summary>
    private static Color Full(Color colour)
    {
        float peak = Mathf.Max(0.01f, Mathf.Max(colour.R, Mathf.Max(colour.G, colour.B)));
        return new Color(colour.R / peak, colour.G / peak, colour.B / peak);
    }
}
