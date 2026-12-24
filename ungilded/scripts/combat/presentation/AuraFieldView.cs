using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using PF2e.Grid;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Auras;
using PF2e.RuleEvents.Features;
using PF2e.RuleEvents.Features.Spells.Auras;
using PF2e.Spellcasting.Zones;
using PF2e.Utilities;
using Ungilded.Fx;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>Every lasting aura on the board, drawn on the squares its rules reach: monsters' auras, the heroes' own and
/// spells such as Bless, and the ice, sand or gas some breaths leave. It walks with its creature. Auras of one kind that meet are drawn as one. No rules.</summary>
public partial class AuraFieldView : Node3D
{
    [Export] public PackedScene FieldScene { get; set; } = null!;
    [Export] public AuraLooks Looks { get; set; } = null!;

    /// <summary>An aura wider than this has no edge on any board (Easily Misled reaches 1,000 feet).</summary>
    private const int WidestFeet = 300;

    private readonly record struct Emitter(string Kind, AuraLook Look, UnitVisual3D Unit, int Squares);
    private readonly record struct Source(PF2eVec Square, int Width, int Squares)
    {
        public bool Reaches(PF2eVec tile) => AreaCalculator.GetPF2eDistance(Square, Width, tile, 1) <= Squares;
        public float From(float x, float y) => new Vector2(x - Square.x - Width * 0.5f, y - Square.y - Width * 0.5f).Length();
    }

    /// <summary>Squares that stay where they were laid.</summary>
    private readonly record struct Patch(int Id, int Feet, IReadOnlyCollection<PF2eVec> Tiles, PF2eVec Center);

    private sealed class Kind
    {
        public AuraField Field = null!;
        public int Drawn;
        public AuraLook Look = null!;
        public readonly List<Source> Sources = new();
        public readonly List<Patch> Placed = new();
    }

    private readonly Dictionary<string, Kind> _kinds = new();
    private List<Emitter> _emitters = new();
    private TerrainHeightMap _height = TerrainHeightMap.Flat;

    /// <summary>Kinds of aura on the board. Dev spikes read it.</summary>
    public int FieldCount => _kinds.Count(kind => kind.Value.Sources.Count + kind.Value.Placed.Count > 0);

    /// <summary>The squares one kind of aura covers. Dev spikes read it.</summary>
    public IReadOnlyCollection<PF2eVec> TilesOf(string kind)
        => _kinds.TryGetValue(kind, out var shown) && shown.Sources.Count + shown.Placed.Count > 0 ? shown.Field.Tiles : Array.Empty<PF2eVec>();

    /// <summary>Set the aura's shaders up now, so the first Bless of a fight does not hold a frame (as SpellVfxWarmup does).</summary>
    public override void _Ready() => FieldScene.Instantiate().Free();

    public void SetHeightMap(TerrainHeightMap height)
    {
        _height = height;
        foreach (var kind in _kinds.Values) kind.Drawn = 0;
    }

    /// <summary>Look through the creatures' features for auras that are on. Call when their state may have changed.</summary>
    public void Scan(IReadOnlyList<UnitVisual3D> units)
    {
        _emitters = units.Where(unit => unit.Presence is not (TokenPresence.Hidden or TokenPresence.Swallowed) && unit.Character.Health?.IsDead != true)
            .SelectMany(unit => On(unit, units)).Distinct().ToList();
    }

    private IEnumerable<Emitter> On(UnitVisual3D unit, IReadOnlyList<UnitVisual3D> units)
    {
        var owner = unit.Character;
        foreach (var feature in owner.Features?.ActiveFeatures ?? (IReadOnlyList<CharacterFeature>)Array.Empty<CharacterFeature>())
        {
            if (feature is ISaveAuraProvider saves)
                foreach (var aura in saves.GetActiveSaveAuras(owner))
                    if (Make(aura.RadiusFeet, AuraLooks.Harmful, aura.AuraId, aura.Traits) is { } made) yield return made;
            if (feature is IAuraProvider rolls)
                foreach (var aura in rolls.GetActiveAuras(owner))
                    // One that no creature here answers to, such as Undying Conviction without undead, stays off the board.
                    if ((aura.AffectsAllies || aura.AffectsEnemies) && units.Any(other => other.Character != owner && Affects(aura, owner, other.Character))
                        && Make(aura.RadiusFeet, aura.BonusAmount < 0 ? AuraLooks.Harmful : AuraLooks.Helpful, aura.AuraId, null) is { } made) yield return made;
            if (feature is LuminescentAuraFeature light && light.IsLit(owner) && Make(light.Feet, AuraLooks.Other, feature.FeatureId, null) is { } glow) yield return glow;
            if (feature is SacrilegiousAuraFeature profane && profane.IsOn(owner) && Make(profane.RadiusFeet, AuraLooks.Harmful, feature.FeatureId, null) is { } dread) yield return dread;
            if (feature is HushFeature quiet && Make(quiet.Feet, AuraLooks.Other, feature.FeatureId, null) is { } still) yield return still;
            if (feature is BalefulGlowFeature head && head.IsLit(owner) && Make(head.BrightFeet, AuraLooks.Other, feature.FeatureId, null) is { } flame) yield return flame;
        }

        Emitter? Make(int feet, string plain, string id, IEnumerable<string>? traits)
            => feet is > 0 and <= WidestFeet && Looks.Find((traits ?? Enumerable.Empty<string>()).Select(t => "trait:" + t).Prepend(id).Append(plain)) is { } found
                ? new Emitter(found.Id, found.Look, unit, feet / PF2eRules.FeetPerTile) : null;
    }

    private static bool Affects(in AuraEffect aura, ICharacter owner, ICharacter other)
        => (other.TeamId == owner.TeamId ? aura.AffectsAllies : aura.AffectsEnemies) && aura.TargetPredicate?.Invoke(owner, other) != false;

    /// <summary>True for a zone with a look of its own, which <see cref="SpellZoneMesh3D"/> leaves to this view.</summary>
    public bool Shows(SpellZone zone) => LookOf(zone) != null;

    private (string Id, AuraLook Look)? LookOf(SpellZone zone)
        => zone.Definition.Key is { } key && SpellAuras.For(zone) == null ? Looks.Find(new[] { AuraLooks.Zone + key }) : null;

    /// <param name="unitOf">The token of a creature, or null without one.</param>
    public void Draw(IReadOnlyList<SpellAura> spells, IReadOnlyList<SpellZone> zones, BattleGrid? grid, Func<ICharacter, UnitVisual3D?> unitOf)
    {
        foreach (var kind in _kinds.Values) { kind.Sources.Clear(); kind.Placed.Clear(); }
        foreach (var emitter in _emitters)
            if (GodotObject.IsInstanceValid(emitter.Unit)) Of(emitter.Kind, emitter.Look).Sources.Add(new Source(SquareOf(emitter.Unit), emitter.Unit.Character.TileWidth, emitter.Squares));
        foreach (var aura in spells)
        {
            if (aura.HasEnded || Looks.Find(new[] { aura.SpellId, Plain(aura.Disposition) }) is not { } found) continue;
            Lay(found, aura.Zone, aura.Anchor, aura.Center);
        }
        foreach (var zone in zones)
            if (!zone.Ended && LookOf(zone) is { } look && !StillWhole(zone.Caster)) Lay(look, zone, zone.Placement.Anchor, zone.Placement.Origin);

        // Its cloud comes when the board shows it burst.
        bool StillWhole(ICharacter? caster) => caster != null && DispersalRules.IsDispersed(caster) && unitOf(caster) is { SeenToDisperse: false };

        void Lay((string Id, AuraLook Look) found, SpellZone zone, ICharacter? anchor, PF2eVec centre)
        {
            var unit = anchor == null ? null : unitOf(anchor);
            if (unit is { Presence: TokenPresence.Hidden or TokenPresence.Swallowed }) return;
            var kind = Of(found.Id, found.Look);
            if (unit == null) kind.Placed.Add(new Patch(zone.Id, zone.Placement.SizeFeet, zone.Tiles, centre));
            else kind.Sources.Add(new Source(SquareOf(unit), anchor!.TileWidth, zone.Placement.SizeFeet / PF2eRules.FeetPerTile));
        }

        foreach (var (id, kind) in _kinds.ToArray())
        {
            if (kind.Sources.Count + kind.Placed.Count == 0 || grid == null)
            {
                kind.Field.End();
                _kinds.Remove(id);
                continue;
            }
            Cover(kind, grid);
        }
    }

    private void Cover(Kind kind, BattleGrid grid)
    {
        var hash = new HashCode();
        foreach (var source in kind.Sources) hash.Add(source);
        foreach (var aura in kind.Placed) { hash.Add(aura.Id); hash.Add(aura.Feet); }
        int now = hash.ToHashCode() | 1;
        if (now == kind.Drawn) return;
        kind.Drawn = now;
        bool Inside(PF2eVec tile) => kind.Sources.Any(source => source.Reaches(tile)) || kind.Placed.Any(aura => aura.Tiles.Contains(tile));
        var tiles = grid.AllTiles.Where(tile => !tile.IsBlocked).Select(tile => tile.GridPosition).Where(Inside).ToList();
        kind.Field.Cover(tiles, _height, (x, y) => kind.Sources.Select(source => source.From(x, y))
            .Concat(kind.Placed.Select(aura => new Vector2(x - aura.Center.x - 0.5f, y - aura.Center.y - 0.5f).Length())).Min(), Inside);
    }

    private Kind Of(string id, AuraLook look)
    {
        if (_kinds.TryGetValue(id, out var kind)) return kind;
        var field = FieldScene.Instantiate<AuraField>();
        AddChild(field);
        field.Begin(look);
        return _kinds[id] = new Kind { Field = field, Look = look };
    }

    /// <summary>The square a token stands on this frame, while it walks as well.</summary>
    private static PF2eVec SquareOf(UnitVisual3D unit)
    {
        float half = unit.Character.TileWidth * 0.5f;
        return new PF2eVec(Mathf.RoundToInt(unit.Position.X - half), Mathf.RoundToInt(unit.Position.Z - half));
    }

    private static string Plain(SpellZoneDisposition disposition) => disposition switch
    {
        SpellZoneDisposition.Harmful => AuraLooks.Harmful,
        SpellZoneDisposition.Helpful => AuraLooks.Helpful,
        _ => AuraLooks.Other,
    };
}
