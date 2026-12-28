using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Combat;

namespace Ungilded.Fx;

/// <summary>Turns the red spray of a wound into chips, slime or whatever else the struck creature is made of. The spray keeps its
/// shape, timing and size. Start the game with --red-spray to have every creature bleed.</summary>
public static class WoundSpray
{
    private const string Switch = "--red-spray";
    private const float MostGapMetres = 0.7f;
    private static readonly HashSet<string> Wounds = new() { "hit", "pierce", "blunt", "blood" };
    private static readonly string[] Darks = { "deep", "dark", "stain", "vein" }, Mains = { "tint", "mid" }, Brights = { "core", "bright" };
    // Teeth, claws and signs belong to the attacker.
    private static readonly HashSet<string> Sprays = new() { "mote", "star", "cut", "mark", "strand", "glow" };

    public static void Watch(Node3D layer, Func<IEnumerable<UnitVisual3D>> units)
    {
        if (OS.GetCmdlineUserArgs().Contains(Switch)) return;
        void OnEffect(Node node)
        {
            if (node is StockSpellFx effect && ThreeMarkTable.Entries.TryGetValue(effect.Family, out var entry) && entry.Shape == MarkShape.One && Wounds.Contains(entry.Kind))
            {
                if (FleshAt(units(), effect.GroundPosition) is { } flesh) Turn(effect.Effect, flesh);
            }
            else if (node is HitSpark spark && Red(spark.Tint) && FleshAt(units(), spark.Position) is { } other) spark.Tint = other.Main;
        }
        layer.ChildEnteredTree += OnEffect;
        // The layer outlives a fight, and the next fight watches it anew.
        var owner = new Node();
        layer.AddChild(owner);
        owner.TreeExiting += () => layer.ChildEnteredTree -= OnEffect;
    }

    private static Flesh? FleshAt(IEnumerable<UnitVisual3D> units, Vector3 at)
    {
        static float Gap(UnitVisual3D unit, Vector3 at) => new Vector2(unit.Position.X - at.X, unit.Position.Z - at.Z).Length();
        var near = units.Where(GodotObject.IsInstanceValid).MinBy(unit => Gap(unit, at));
        return near != null && Gap(near, at) < MostGapMetres ? Flesh.Of(near.Character) : null;
    }

    // Every effect scene has materials of its own, so they can change in place.
    private static void Turn(Node effect, Flesh flesh)
    {
        foreach (var part in effect.FindChildren("*", nameof(GeometryInstance3D), true, false).OfType<GeometryInstance3D>())
        {
            if (part.MaterialOverride is not ShaderMaterial { Shader: { } shader } paint) continue;
            string kind = shader.ResourcePath.GetFile().GetBaseName();
            if (!Sprays.Contains(kind) || !Darks.Concat(Mains).Any(name => Colour(paint, name) is { } colour && Red(colour))) continue;
            Set(paint, Darks, flesh.Dark);
            Set(paint, Mains, flesh.Main);
            Set(paint, Brights, kind == "mote" ? flesh.Main.Lerp(flesh.Bright, 0.3f) : flesh.Bright);
            if (kind == "mote" && paint.GetShaderParameter("shape").AsInt32() == 0) paint.SetShaderParameter("shape", flesh.Speck);
        }
    }

    private static void Set(ShaderMaterial paint, string[] names, Color colour)
    {
        foreach (string name in names)
            if (Colour(paint, name) is { } old) paint.SetShaderParameter(name, new Color(colour, old.A));
    }

    private static Color? Colour(ShaderMaterial paint, string name)
        => paint.GetShaderParameter(name) is { VariantType: Variant.Type.Color } value ? value.AsColor() : null;

    private static bool Red(Color colour) => colour.R > 0.1f && colour.G < colour.R * 0.25f && colour.B < colour.R * 0.3f;
}
