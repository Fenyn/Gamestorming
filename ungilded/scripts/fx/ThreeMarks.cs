using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using Ungilded.Combat;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Fx;

/// <summary>An effect also marks the creatures it reached, the light around it and the floor. It lives in the fight's effect layer,
/// which a new fight empties. Start the game with --no-three-marks to play the effects without it.</summary>
public partial class ThreeMarks : Node3D
{
    private const string ScenePath = "res://scenes/fx/marks/three_marks.tscn";
    private const string Switch = "--no-three-marks";

    [Export] public Godot.Collections.Array<ThreeMarkLook> Looks { get; set; } = new();
    /// <summary>One look for each kind in <see cref="ThreeMarkTable"/>, fitted to every effect of that kind.</summary>
    [Export] public Godot.Collections.Dictionary<string, ThreeMarkLook> Kinds { get; set; } = new();
    [Export] public PackedScene GroundScene { get; set; } = null!;
    [Export] public PackedScene LightScene { get; set; } = null!;
    /// <summary>Marks on the floor at once. The oldest goes first.</summary>
    [Export] public int MostGroundMarks { get; set; } = 6;
    [Export] public int MostLights { get; set; } = 4;
    private readonly List<GroundMark> _ground = new();
    private readonly List<MarkLight> _lights = new();
    private readonly Dictionary<string, ThreeMarkLook?> _fitted = new();
    private Func<IEnumerable<UnitVisual3D>> _units = Enumerable.Empty<UnitVisual3D>;
    private TerrainHeightMap _height = TerrainHeightMap.Flat;
    private MapLayout? _layout;
    private Texture2D? _floors;
    private Vector2I _size;
    private List<Light3D>? _lamps;
    private ulong _seed = 900;
    private bool _over;

    public static bool On => !OS.GetCmdlineUserArgs().Contains(Switch);

    public static void Watch(Node3D layer, Func<IEnumerable<UnitVisual3D>> units, TerrainHeightMap height,
        MapLayout? layout, int width, int depth, CombatSession session)
    {
        WoundSpray.Watch(layer, units);
        if (!On) return;
        var marks = GD.Load<PackedScene>(ScenePath).Instantiate<ThreeMarks>();
        (marks._units, marks._height, marks._layout, marks._size) = (units, height, layout, new(width, depth));
        layer.AddChild(marks);
        layer.ChildEnteredTree += marks.OnEffect;
        session.EncounterFinished += marks.OnFightOver;
        marks.TreeExiting += () => { session.EncounterFinished -= marks.OnFightOver; layer.ChildEnteredTree -= marks.OnEffect; };
    }

    private const float FightOverSeconds = 1.2f;
    private const float RenewSeconds = 0.5f;

    private void OnFightOver(PF2e.Core.BattleResult result)
    {
        _over = true;
        foreach (var mark in _ground.Where(IsInstanceValid)) mark.Leave(FightOverSeconds);
        _ground.Clear();
        foreach (var unit in _units().Where(IsInstanceValid)) unit.EndMark();
    }

    private void OnEffect(Node node)
    {
        if (node is StockSpellFx effect)
        {
            if (LookFor(effect.Family) is not { } own) return;
            var second = AlsoFor(effect.Family);
            void Start()
            {
                if (!IsInstanceValid(effect) || !effect.IsInsideTree()) return;
                Prepare(effect, own);
                float late = LateFor(effect);
                if (late > 0) GetTree().CreateTimer(late).Timeout += Land; else Land();
            }
            void Land()
            {
                if (_over || !IsInstanceValid(effect) || !effect.IsInsideTree()) return;
                if (second != null) Leave(effect, second);
                Leave(effect, own);
            }
            // Its own children are not ready yet.
            if (effect.PlaybackDelay > 0) GetTree().CreateTimer(effect.PlaybackDelay).Timeout += Start;
            else Callable.From(Start).CallDeferred();
            return;
        }
        // A line spell has one path, drawn apart from its impacts, and the burn follows it.
        if (node is not SpellLinkFx link || Looks.FirstOrDefault(look => look.Shape == MarkShape.Line) is not { } look
            || !look.Families.Any(family => link.SceneFilePath.GetFile().GetBaseName() == family)) return;
        var from = link.Position;
        var along = link.EndOffset;
        Callable.From(() => LeaveLine(look, from, along, link.Caught, link.User)).CallDeferred();
    }

    /// <summary>Seconds until the thing that falls or is thrown lands. The effect's own pause moves it back.</summary>
    private static float LateFor(StockSpellFx effect)
        => ThreeMarkTable.Entries.TryGetValue(effect.Family, out var entry) && entry.Late > 0 ? entry.Late + (entry.Late > effect.HoldAt ? effect.HoldSeconds : 0) : 0;

    /// <summary>The floor of the second kind, for an ability with a character of its own.</summary>
    private ThreeMarkLook? AlsoFor(string family)
    {
        string key = family + "+";
        if (_fitted.TryGetValue(key, out var known)) return known;
        ThreeMarkLook? look = null;
        if (ThreeMarkTable.Entries.TryGetValue(family, out var entry) && entry.Also is { } second && Kinds.TryGetValue(second, out var kind))
        {
            look = MarkFit.Fit(kind, entry with { Palette = "", Cracks = false, Reach = entry.Reach * (entry.Shape == MarkShape.One ? 1.5f : 1) });
            look.Body = BodyMarkKind.None;
            (look.LightCount, look.Gutters, look.Rubble) = (0, false, 0);
        }
        return _fitted[key] = look;
    }

    private ThreeMarkLook? LookFor(string family)
    {
        if (_fitted.TryGetValue(family, out var known)) return known;
        var look = Looks.FirstOrDefault(look => look.Families.Contains(family));
        if (look == null && ThreeMarkTable.Entries.TryGetValue(family, out var entry) && Kinds.TryGetValue(entry.Kind, out var kind)) look = MarkFit.Fit(kind, entry);
        return _fitted[family] = look;
    }

    private void LeaveLine(ThreeMarkLook look, Vector3 from, Vector3 along, IReadOnlySet<int>? caught, int? user)
    {
        var flat = new Vector2(along.X, along.Z);
        float reach = flat.Length();
        if (reach < 0.5f) return;
        Mark(look, from, flat / reach, reach, caught, user);
    }

    private static void Prepare(StockSpellFx effect, ThreeMarkLook look)
    {
        foreach (string layer in look.Replaces)
            if (effect.Effect.GetNodeOrNull<Node3D>(layer) is { } old) old.Hide();
        if (look.Crumbles.Length > 0) Crumble(effect, look);
    }

    private void Leave(StockSpellFx effect, ThreeMarkLook look)
    {
        // The burn of a line spell comes with its link.
        if (look.Families.Length > 0 && look.Shape == MarkShape.Line) return;
        var way = Vector2.Down.Rotated(-effect.CastYaw);
        if (look.Shape == MarkShape.One)
        {
            Mark(look, effect.GroundPosition, way, look.Reach * effect.FxScale, effect.Caught, null, effect);
            return;
        }
        float scale = look.Shape switch { MarkShape.Disc => effect.FxScale, MarkShape.Line => effect.Stretch, _ => 1 };
        var origin = effect.Position - new Vector3(way.X, 0, way.Y) * look.SourceBehind;
        Mark(look, origin, way, look.Reach * scale, effect.Caught, effect.User, effect);
    }

    /// <summary>Its slabs of floor fly as uneven lumps and shrink early, so the mark under them shows.</summary>
    private static void Crumble(StockSpellFx effect, ThreeMarkLook look)
    {
        var random = new RandomNumberGenerator { Seed = 7 };
        var tween = effect.CreateTween().SetParallel();
        foreach (var (piece, index) in effect.Effect.FindChildren(look.Crumbles, nameof(MeshInstance3D), true, false).OfType<MeshInstance3D>().Select((piece, index) => (piece, index)))
        {
            float size = piece.Mesh.GetAabb().GetLongestAxisSize() * random.RandfRange(0.16f, 0.46f);
            piece.Mesh = StoneChunks.Shape(index);
            var full = new Vector3(random.RandfRange(0.7f, 1.2f), random.RandfRange(0.6f, 1f), random.RandfRange(0.7f, 1.2f)) * size;
            // It breaks out of the floor small, so no flat corner lies there first.
            piece.Scale = full * 0.05f;
            tween.TweenProperty(piece, "scale", full, 0.16f);
            tween.TweenProperty(piece, "scale", Vector3.One * 0.001f, look.CrumbleSeconds.Y * random.RandfRange(0.7f, 1.4f)).SetDelay(look.CrumbleSeconds.X * random.RandfRange(0.6f, 1.2f));
        }
    }

    private void Mark(ThreeMarkLook look, Vector3 origin, Vector2 way, float reach, IReadOnlySet<int>? caught, int? user, StockSpellFx? effect = null)
    {
        MarkBodies(look, origin, way, reach, caught, user);
        MarkLight(look, origin, way, reach);
        MarkGround(look, origin, way, reach, effect == null ? new() : Landings(effect));
    }

    /// <summary>The creatures the effect did something to, or, when it does not say, everyone in its area but its user.</summary>
    private void MarkBodies(ThreeMarkLook look, Vector3 origin, Vector2 way, float reach, IReadOnlySet<int>? caught, int? user)
    {
        if (look.Body == BodyMarkKind.None) return;
        if (look.Shape == MarkShape.One)
        {
            if (Struck(origin) is { } struck && caught?.Contains(struck.Character.UniqueId) != false) struck.TakeMark(MarkFlesh.On(look, struck.Character), -way, 0);
            return;
        }
        foreach (var unit in _units())
        {
            float half = unit.Character.TileWidth * 0.5f;
            var away = new Vector2(unit.Position.X - origin.X, unit.Position.Z - origin.Z);
            if (caught?.Contains(unit.Character.UniqueId) == false || caught == null && unit.Character.UniqueId == user) continue;
            // The one it came from stands at its start.
            if (caught == null && look.Shape != MarkShape.Disc && away.Dot(way) < 0.4f || look.SourceIsCreature && away.Length() < half + 0.1f) continue;
            if (caught == null && !Covers(look.Shape, away, way, reach, half * 0.6f)) continue;
            unit.TakeMark(MarkFlesh.On(look, unit.Character), away.LengthSquared() > 0.01f ? -away.Normalized() : Vector2.Zero, look.SweepSeconds * Mathf.Min(1, away.Length() / reach));
        }
    }

    private UnitVisual3D? Struck(Vector3 at)
    {
        var near = _units().Where(IsInstanceValid).MinBy(unit => unit.Position.DistanceSquaredTo(at));
        return near != null && near.Position.DistanceTo(at) < MostGapMetres ? near : null;
    }

    private const float MostGapMetres = 0.7f;
    private const float AloftMetres = 0.3f;

    private void MarkLight(ThreeMarkLook look, Vector3 origin, Vector2 way, float reach)
    {
        var up = Vector3.Up * look.LightHeight;
        var ahead = new Vector3(way.X, 0, way.Y) * reach;
        origin.Y = _height.CenterY(Tile(origin));
        if (look.Gutters && look.LightEnergy is { } kept)
        {
            var gutter = new LampGutter();
            // The search walks the whole tree, so a fight does it once.
            _lamps ??= GetTree().Root.FindChildren("*", nameof(Light3D), true, false).OfType<Light3D>().Where(lamp => lamp is OmniLight3D or SpotLight3D).ToList();
            var near = _lamps.Where(lamp => IsInstanceValid(lamp) && lamp.IsInsideTree() && lamp.IsVisibleInTree() && lamp.GlobalPosition.DistanceTo(ToGlobal(origin)) < look.LightRange);
            gutter.Shake(near.ToList(), kept, look.LightSeconds);
            AddChild(gutter);
            return;
        }
        _lights.RemoveAll(old => !IsInstanceValid(old) || old.IsQueuedForDeletion());
        int room = MostLights - _lights.Count;
        // A big moment puts out an older light. A smaller one goes without.
        for (; look.Weight == 2 && room < look.LightCount && _lights.Count > 0; room++) { _lights[0].QueueFree(); _lights.RemoveAt(0); }
        for (int index = 0; index < Mathf.Min(room, look.LightCount); index++)
        {
            var light = LightScene.Instantiate<MarkLight>();
            _lights.Add(light);
            AddChild(light);
            var start = look.LightCount > 1 ? origin + ahead * ((index + 0.5f) / look.LightCount) : origin;
            // Every lamp of a line shines, but one set of shadows is enough.
            light.Shine(look, start + up, start + up + ahead * look.LightTravel, look.Weight == 2 && index == look.LightCount / 2);
        }
    }

    /// <summary>Parts of an effect scene that stand where something came through the floor or landed on it.</summary>
    private static readonly string[] LandingParts = { "Spike*", "Scar*", "EvenDust*" };

    private List<Vector2> Landings(StockSpellFx effect)
        => LandingParts.SelectMany(part => effect.Effect.FindChildren(part, nameof(Node3D), true, false)).OfType<Node3D>()
            .Select(part => ToLocal(part.GlobalPosition)).Select(at => new Vector2(at.X, at.Z)).ToList();

    private void MarkGround(ThreeMarkLook look, Vector3 origin, Vector2 way, float reach, List<Vector2> landings)
    {
        if (look.Shape == MarkShape.One && Struck(origin) is { } hurt)
        {
            look = MarkFlesh.On(look, hurt.Character);
            // A wide body would hide a mark made for one square.
            reach *= 1 + (hurt.Character.TileWidth - 1) * 0.5f;
        }
        if (look.Ground == GroundMarkKind.None || look.Shape == MarkShape.One && Struck(origin) is not { LiftMetres: < AloftMetres }) return;
        var tiles = new List<PF2eVec>();
        for (int y = 0; y < _size.Y; y++)
            for (int x = 0; x < _size.X; x++)
                if (Holds(look, x, y) && Covers(look.Shape, new Vector2(x + 0.5f - origin.X, y + 0.5f - origin.Z), way, reach, 0.75f)) tiles.Add(new PF2eVec(x, y));
        var mark = GroundScene.Instantiate<GroundMark>();
        AddChild(mark);
        _ground.RemoveAll(old => !IsInstanceValid(old) || old.IsQueuedForDeletion());
        // A second burst on the same spot takes the place of the first, so the floor does not turn black.
        foreach (var old in _ground.Where(old => old.Kind == look.Ground && old.Middle.DistanceTo(mark.MiddleOf(look, origin, way, reach)) < reach * 0.6f).ToList())
        {
            old.Leave(RenewSeconds);
            _ground.Remove(old);
        }
        _ground.Add(mark);
        if (_ground.Count > MostGroundMarks && _ground.MinBy(old => old.Weight) is { } spare) { spare.Leave(RenewSeconds); _ground.Remove(spare); }
        mark.Lay(look, origin, way, reach, tiles, tile => _layout?.GetTile(tile.x, tile.y) == TileRole.Water, _height, _seed++, landings,
            _floors ??= _layout == null ? null : MarkFloors.Of(_layout));
    }

    /// <summary>Nothing burns or cracks on water, but it can freeze.</summary>
    private bool Holds(ThreeMarkLook look, int x, int y)
        => _layout == null || _layout.GetTile(x, y) switch
        {
            TileRole.Wall or TileRole.Empty => false,
            TileRole.Water => look.OnWater,
            _ => true,
        };

    private static bool Covers(MarkShape shape, Vector2 at, Vector2 way, float reach, float slack)
    {
        float along = at.Dot(way), across = Mathf.Abs(at.Cross(way));
        return shape switch
        {
            MarkShape.Disc or MarkShape.One => at.Length() < reach + slack,
            MarkShape.Cone => along > -slack && at.Length() < reach + slack && across < Mathf.Max(0, along) + slack,
            _ => along > -slack && along < reach + slack && across < 0.5f + slack,
        };
    }

    private static PF2eVec Tile(Vector3 at) => new(Mathf.FloorToInt(at.X), Mathf.FloorToInt(at.Z));
}
