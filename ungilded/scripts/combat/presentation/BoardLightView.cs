using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using PF2e.Spellcasting.Zones;
using PF2e.Utilities;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>A lamp for each light the rules put on the board that nothing else draws: the Light cantrip, a glowing
/// monster, a zone of bright light, a torch in the hand or on the ground. Placed torches and the scripted lantern bring their own.
/// The radii come from the rules. No rules here.</summary>
public partial class BoardLightView : Node3D
{
    [Export] public PackedScene LampScene { get; set; } = null!;
    /// <summary>Lamp colours by the light's name, in kebab case.</summary>
    [Export] public Godot.Collections.Dictionary<string, Color> Tints { get; set; } = new();
    [Export] public Color PlainTint { get; set; } = new(1f, 0.9f, 0.72f);
    /// <summary>Lamps that cast shadows, the widest first. Each one draws the board six times more.</summary>
    [Export] public int ShadowLamps { get; set; } = 2;

    private readonly record struct Shine(object Source, string Name, Vector3 Place, float Bright, float Reach);

    private readonly Dictionary<object, BoardLamp> _lamps = new();
    private readonly HashSet<LightSource> _drawnElsewhere = new();
    private TerrainHeightMap _height = TerrainHeightMap.Flat;

    /// <summary>Lamps now lit. Dev spikes read it.</summary>
    public int LampCount => _lamps.Values.Count(lamp => !lamp.Leaving);

    /// <summary>The reach in metres of the lamps now lit. Dev spikes read it.</summary>
    public IEnumerable<(Vector3 Place, float Bright, float Reach)> Lamps => _lamps.Values.Where(lamp => !lamp.Leaving).Select(lamp => (lamp.GlobalPosition, lamp.Bright, lamp.Reach));

    public void SetHeightMap(TerrainHeightMap height) => _height = height;

    /// <summary>The lights that already have a lamp in the scene: wall torches and the scripted lantern.</summary>
    public void SetDrawnElsewhere(IEnumerable<LightSource> sources)
    {
        _drawnElsewhere.Clear();
        _drawnElsewhere.UnionWith(sources);
    }

    /// <param name="unitOf">The token of a creature, or null without one.</param>
    public void Draw(EncounterLighting? lighting, SpellZoneRegistry? zones, Func<ICharacter, UnitVisual3D?> unitOf, float delta)
    {
        var shining = new Dictionary<object, Shine>();
        if (lighting != null)
        {
            foreach (var source in lighting.AllSources())
                if (!_drawnElsewhere.Contains(source) && Sheds(source, lighting) && PlaceOf(source.Carrier, source.Position, unitOf) is { } place)
                    shining[source] = new(source, source.Name, place, Metres(source.BrightRadiusFeet, source.Width), Metres(source.DimRadiusFeet, source.Width));
            var lit = (zones?.Zones ?? (IReadOnlyList<SpellZone>)Array.Empty<SpellZone>())
                .Where(zone => zone.Definition.Light is { Kind: SpellZoneLightKind.Bright or SpellZoneLightKind.Dim } && !zone.Ended && zone.Tiles.Count > 0 && Sheds(zone, lighting)).ToList();
            foreach (var zone in lit)
            {
                bool bright = zone.Definition.Light!.Kind == SpellZoneLightKind.Bright;
                // A spell with bright light inside dim light is two zones around one creature, and one lamp.
                bool Pair(SpellZone other) => zone.Placement.Anchor != null && other.Placement.Anchor == zone.Placement.Anchor && other.Caster == zone.Caster
                    && other.Definition.Light!.Kind != zone.Definition.Light!.Kind;
                if (!bright && lit.Any(Pair) || Middle(zone, unitOf) is not { } place) continue;
                float reach = Reach(zone, place);
                shining[zone] = new(zone, zone.Name, place, bright ? reach : 0, lit.Where(Pair).Select(other => Reach(other, place)).Append(reach).Max());
            }
        }

        var shadowed = shining.Values.OrderByDescending(shine => shine.Reach).Take(ShadowLamps).Select(shine => shine.Source).ToHashSet();
        foreach (var shine in shining.Values)
        {
            if (!_lamps.TryGetValue(shine.Source, out var lamp))
            {
                lamp = LampScene.Instantiate<BoardLamp>();
                AddChild(lamp);
                lamp.Begin(Tints.TryGetValue(shine.Name.ToLowerInvariant().Replace("'", "").Replace(' ', '-'), out var tint) ? tint : PlainTint);
                _lamps[shine.Source] = lamp;
            }
            lamp.Follow(shine.Place, shine.Bright, shine.Reach, shadowed.Contains(shine.Source), delta);
        }
        foreach (var (source, lamp) in _lamps.ToArray())
        {
            if (shining.ContainsKey(source) || !lamp.FadeOut(delta)) continue;
            lamp.QueueFree();
            _lamps.Remove(source);
        }
    }

    /// <summary>Magical darkness puts out a light it outranks, as the rules' own light map has it.</summary>
    private static bool Sheds(LightSource source, EncounterLighting lighting)
        => source.Lit && source.DimRadiusFeet > 0 && (source.Carrier?.AltitudeFeet ?? 0) >= 0
            && lighting.DarknessRankAt(source.Position) is var dark && (dark == 0 || source.Magical && source.Rank > dark);

    private static bool Sheds(SpellZone zone, EncounterLighting lighting)
        => lighting.DarknessRankAt(zone.Placement.Anchor?.GridPosition ?? zone.Placement.Origin) is var dark
            && (dark == 0 || (zone.Definition.Light!.Rank > 0 ? zone.Definition.Light.Rank : zone.Rank) > dark);

    /// <summary>From <paramref name="place"/> to the far side of the zone's farthest square, in metres.</summary>
    private static float Reach(SpellZone zone, Vector3 place)
        => zone.Tiles.Max(tile => new Vector2(tile.x + 0.5f - place.X, tile.y + 0.5f - place.Z).Length()) + 0.5f;

    private Vector3? PlaceOf(ICharacter? carrier, PF2eVec tile, Func<ICharacter, UnitVisual3D?> unitOf)
    {
        if (carrier == null) return new Vector3(tile.x + 0.5f, _height.CenterY(tile), tile.y + 0.5f);
        // A creature no hero has noticed gives nothing away.
        return unitOf(carrier) is { Presence: not (TokenPresence.Hidden or TokenPresence.Swallowed) } unit ? unit.Position : null;
    }

    private Vector3? Middle(SpellZone zone, Func<ICharacter, UnitVisual3D?> unitOf)
    {
        if (zone.Placement.Anchor is { } anchor) return PlaceOf(anchor, anchor.GridPosition, unitOf);
        float x = (float)zone.Tiles.Average(tile => tile.x) + 0.5f, z = (float)zone.Tiles.Average(tile => tile.y) + 0.5f;
        return new Vector3(x, _height.CenterY(new PF2eVec(Mathf.FloorToInt(x), Mathf.FloorToInt(z))), z);
    }

    /// <summary>The circle that holds the same squares as the rules' radius, from the middle of a creature
    /// <paramref name="width"/> squares wide, in metres. The rules count every second diagonal twice, so their area has cut corners
    /// and the circle is a little smaller than the radius. Fitted for 10 to 60 feet: exact to 30, 8 squares off at 40.</summary>
    public static float Metres(int feet, int width) => feet <= 0 ? 0 : 0.92f * feet / PF2eRules.FeetPerTile + 0.69f * width - 0.04f;
}
