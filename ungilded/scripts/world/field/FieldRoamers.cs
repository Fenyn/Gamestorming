using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;
using Ungilded.Props;

namespace Ungilded.World;

/// <summary>
/// The roamers of a <see cref="FieldSegment"/>: one <see cref="FieldRoamer"/> per authored
/// <c>roam:</c> mark of the built floor's screens, less the ones the party has beaten this run
/// (<see cref="WorldState.BeatenRoamers"/>). Each roamer rolls its <see cref="FieldEncounter"/> as it
/// spawns, from its stable seed (<see cref="WorldState.SeedFor"/>), and shows the pack's strongest
/// creature. A roamer touching the leader raises <see cref="FieldSegment.RoamerTouched"/> with that same fight;
/// the host fights it and calls <see cref="ClearRoamer"/> on a win. Roamers freeze with the party, dim outside the lit room, and
/// are startled after a resume so the party can step away from the next one. A roamer never steps
/// on or sees across its screen's exits, landing tiles and spots (<see cref="RoamerGround"/>). The
/// floor's story packs (FieldRoamers.Packs.cs) are built, shaded and freed with the roamers. The roamers are children of this node.
/// </summary>
public partial class FieldRoamers : Node3D
{
    private FieldInputs _inputs = null!;
    private BuiltFloor _floor = null!;
    private FieldParty _party = null!;
    private FieldDressing _dressing = null!;
    private IReadOnlyList<ScreenDefinition> _definitions = null!;

    /// <param name="definitions">The screens of every floor, whose story packs can be beaten from anywhere.</param>
    internal void Wire(FieldInputs inputs, BuiltFloor floor, FieldParty party, FieldDressing dressing, IReadOnlyList<ScreenDefinition> definitions)
    {
        _inputs = inputs;
        _floor = floor;
        _party = party;
        _dressing = dressing;
        _definitions = definitions;
    }

    private OrbitCameraRig Camera => _inputs.Camera;
    private WorldState State => _inputs.State;
    private IMadeRooms? MadeRooms => _inputs.MadeRooms;

    [Export] public PackedScene? RoamerScene { get; set; }

    /// <summary>The branch a sleeper hangs from, by "screen:roamer": the middle of the branch in the map's own metres. The tree is in the
    /// map's landmarks or details, so a tree that moves takes a new point here.</summary>
    [Export] public Godot.Collections.Dictionary<string, Vector3> Perches { get; set; } = new();

    /// <summary>Metres from the party within which a roamer is startled after a resume.</summary>
    [Export] public float RoamerStartleMetres { get; set; } = 4f;

    /// <summary>Brightness of a roamer's sprite outside the lit room, 0..1.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float RoamerDimShade { get; set; } = 0.4f;

    /// <summary>A roamer has touched the leader. It counts only once <see cref="Commit"/> takes it.</summary>
    internal event Action<FieldRoamer>? Touched;

    /// <summary>The built floor's roamers that still stand.</summary>
    public IReadOnlyList<FieldRoamer> Standing => _roamers;

    /// <summary>The roamer fight the host has not yet settled, or null.</summary>
    public FieldEncounter? PendingFight { get; private set; }

    private readonly List<FieldRoamer> _roamers = new();
    private readonly Dictionary<string, FieldRoamer> _roamerOfFight = new();

    internal IEnumerable<Func<bool>?> WireRoamers()
    {
        if (RoamerScene == null) yield break;
        foreach (var (id, def) in _floor.Plan.Screens)
        {
            if (def.Roamers.Count == 0) continue;
            var barred = RoamerGround.Barred(_floor.Plan, id);
            var chests = def.Spots.Where(s => s.Kind == StorySpotKind.Chest).SelectMany(RoamerGround.SpotTiles).Select(t => _floor.Plan.Global(id, t)).ToHashSet();
            foreach (var mark in def.Roamers)
            {
                if (State.BeatenRoamers.Contains((id, mark.Id))) continue;
                if (MadeRooms == null) yield return SpriteReady(FaceOf(id, mark));
                string screen = id;
                var roamer = RoamerScene.Instantiate<FieldRoamer>();
                roamer.Name = $"{id}_{mark.Id}";
                roamer.ScreenId = id;
                roamer.Id = mark.Id;
                roamer.Table = mark.Table;
                roamer.Range = mark.Range;
                roamer.Temper = RoamerTables.TemperOf(mark.Table);
                // A sleeper may lie by a chest, so the chest does not hide the party from it.
                bool guards = roamer.Temper.Nature == RoamerNature.Sleeps;
                roamer.Home = _floor.Plan.Global(id, mark.Tile);
                roamer.Ground = _floor.Ground;
                roamer.Leader = _party.Leader;
                roamer.CollisionMask = _party.PartyLayers;
                roamer.IsOpen = tile => (!barred.Contains(tile) || guards && chests.Contains(tile)) && !_dressing.IsSolid(tile) && _floor.OpenFor(screen, tile);
                roamer.Touched += touched => Touched?.Invoke(touched);
                int seed = State.SeedFor(id, mark.Id);
                roamer.Fight = FightOf(id, mark);
                roamer.FaceCreature = MadeRooms == null ? RoamerTables.Strongest(roamer.Fight.Creatures) : roamer.Fight.Creatures[0];
                if (Perches.TryGetValue($"{id}:{mark.Id}", out var perch) && _floor.Screens.TryGetValue(id, out var stand))
                {
                    roamer.Perch = perch += stand.GlobalPosition;
                    roamer.PerchTree = FieldDressing.Below<TreeProp>(stand).MinBy(tree => tree.GlobalPosition.DistanceSquaredTo(perch));
                }
                AddChild(roamer);
                roamer.Spawn(_floor.TileCentre(id, mark.Tile), FacingOf(def), MadeRooms == null ? FaceSprite(roamer.FaceCreature) : MadeRooms.SpriteOf(roamer.Fight), seed);
                _roamers.Add(roamer);
            }
        }
        ShadeRoamers();
    }

    /// <summary>The fight the roamer of <paramref name="mark"/> stands for: the same each time for its seed.</summary>
    private FieldEncounter FightOf(string id, ScreenRoamerData mark) =>
        MadeRooms != null ? MadeRooms.FightOf(id, mark) : FieldEncounter.Roll(id, mark.Id, mark.Table, State.SeedFor(id, mark.Id));

    private string FaceOf(string id, ScreenRoamerData mark) => RoamerTables.Strongest(FightOf(id, mark).Creatures);

    /// <summary>The way a fresh roamer faces: into the screen from its start exit.</summary>
    private static Vector2 FacingOf(ScreenDefinition def) => def.StartYaw switch
    {
        0f => Vector2.Up,
        90f => Vector2.Left,
        180f => Vector2.Down,
        _ => Vector2.Right,
    };

    private static EnemySpriteDefinition? FaceSprite(string creatureId)
    {
        var face = PrologueBestiary.Find(creatureId);
        if (face == null) return null;
        return EnemySpriteMap.Definition(EnemySpriteMap.FolderForCreature(face.CreatureName, face.StatBlock.CreatureSize));
    }

    /// <summary>The fight of the roamer that touched the leader, at this time of day, is the one the host now has to settle.</summary>
    internal FieldEncounter Commit(FieldRoamer roamer, float dayShare)
    {
        var fight = roamer.Fight ?? FieldEncounter.Roll(roamer.ScreenId, roamer.Id, roamer.Table, State.SeedFor(roamer.ScreenId, roamer.Id));
        fight = fight with { DayShare = dayShare };
        PendingFight = fight;
        _roamerOfFight[fight.Id] = roamer;
        GD.Print($"[FieldSegment] roamer {fight.Id} -> {string.Join(", ", fight.Creatures)} (seed {fight.Seed})");
        return fight;
    }

    /// <summary>Where the roamer of <paramref name="fight"/> stands, or null once it is gone.</summary>
    internal Vector3? PlaceOf(FieldEncounter fight) =>
        _roamerOfFight.TryGetValue(fight.Id, out var roamer) && IsInstanceValid(roamer) ? roamer.GlobalPosition : null;

    /// <summary>Hold every creature's picture on its frame, as a fight starts.</summary>
    internal void FreezeSprites()
    {
        foreach (var roamer in _roamers) roamer.Actor?.Freeze(true);
        foreach (var pack in _packs) pack.Freeze();
    }

    /// <summary>The party won <paramref name="fight"/>: its roamer is gone for the run.</summary>
    public void ClearRoamer(FieldEncounter fight)
    {
        if (PendingFight?.Id == fight.Id) PendingFight = null;
        var (screen, roamer) = SplitId(fight.Id);
        State.BeatenRoamers.Add((screen, roamer));
        if (!_roamerOfFight.Remove(fight.Id, out var node) || !IsInstanceValid(node)) return;
        _roamers.Remove(node);
        node.GetParent()?.RemoveChild(node);
        node.QueueFree();
    }

    private static (string Screen, string Roamer) SplitId(string fightId)
    {
        int colon = fightId.LastIndexOf(':');
        return colon < 0 ? (fightId, "") : (fightId[..colon], fightId[(colon + 1)..]);
    }

    internal void FreeRoamers()
    {
        FreePacks();
        foreach (var roamer in _roamers)
        {
            roamer.GetParent()?.RemoveChild(roamer);
            roamer.QueueFree();
        }
        _roamers.Clear();
        _roamerOfFight.Clear();
    }

    internal void FreezeRoamers(bool frozen)
    {
        foreach (var roamer in _roamers) roamer.Frozen = frozen;
    }

    /// <summary>After a resume: every roamer near the party forgets it for a moment.</summary>
    internal void StartleRoamers()
    {
        if (_party.Leader == null) return;
        var at = _party.Leader.GlobalPosition;
        foreach (var roamer in _roamers)
            if (new Vector2(roamer.GlobalPosition.X - at.X, roamer.GlobalPosition.Z - at.Z).Length() <= RoamerStartleMetres)
                roamer.Startle();
    }

    /// <summary>Full brightness in the lit room, <see cref="RoamerDimShade"/> elsewhere.</summary>
    internal void ShadeRoamers()
    {
        foreach (var roamer in _roamers) roamer.SetShade(roamer.ScreenId == _floor.ActiveScreen ? 1f : RoamerDimShade);
        ShadePacks();
    }
}
