using System;
using System.Collections.Generic;
using Godot;
using PF2e.Data;
using Ungilded.Content;
using Ungilded.Data;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// The roamers of a <see cref="FieldSegment"/>: one <see cref="FieldRoamer"/> per authored
/// <c>roam:</c> mark of the built floor's screens, less the ones the party has beaten this run
/// (<see cref="WorldState.BeatenRoamers"/>). Each roamer rolls its <see cref="FieldEncounter"/> as it
/// spawns, from its stable seed (<see cref="WorldState.SeedFor"/>), and shows the pack's strongest
/// creature. A roamer touching the leader raises <see cref="RoamerTouched"/> with that same fight;
/// the host fights it and calls <see cref="ClearRoamer"/> on a win. Roamers freeze with the party, dim outside the lit room, and
/// are startled after a resume so the party can step away from the next one. A roamer never steps
/// on or sees across its screen's exits, landing tiles and spots (<see cref="RoamerGround"/>). The
/// floor's story packs (FieldSegment.Packs.cs) are built, shaded and freed with the roamers.
/// </summary>
public partial class FieldSegment
{
    [Export] public PackedScene? RoamerScene { get; set; }

    /// <summary>Metres from the party within which a roamer is startled after a resume.</summary>
    [Export] public float RoamerStartleMetres { get; set; } = 4f;

    /// <summary>Brightness of a roamer's sprite outside the lit room, 0..1.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float RoamerDimShade { get; set; } = 0.4f;

    /// <summary>Parent of the built floor's roamers.</summary>
    private Node3D RoamerLayer => GetNode<Node3D>("%Roamers");

    /// <summary>The built floor's roamers that still stand.</summary>
    public IReadOnlyList<FieldRoamer> Roamers => _roamers;

    /// <summary>The roamer fight the host has not yet settled, or null.</summary>
    public FieldEncounter? PendingFight { get; private set; }

    /// <summary>A roamer touched the leader; the fight it rolled.</summary>
    public event Action<FieldEncounter>? RoamerTouched;

    private readonly List<FieldRoamer> _roamers = new();
    private readonly Dictionary<string, FieldRoamer> _roamerOfFight = new();

    private IEnumerable<Func<bool>?> WireRoamers()
    {
        if (RoamerScene == null) yield break;
        foreach (var (id, def) in Plan.Screens)
        {
            if (def.Roamers.Count == 0) continue;
            var barred = RoamerGround.Barred(Plan, id);
            foreach (var mark in def.Roamers)
            {
                if (State.BeatenRoamers.Contains((id, mark.Id))) continue;
                yield return SpriteReady(FaceOf(id, mark));
                string screen = id;
                var roamer = RoamerScene.Instantiate<FieldRoamer>();
                roamer.Name = $"{id}_{mark.Id}";
                roamer.ScreenId = id;
                roamer.Id = mark.Id;
                roamer.Table = mark.Table;
                roamer.Range = mark.Range;
                roamer.Home = Plan.Global(id, mark.Tile);
                roamer.Ground = Ground;
                roamer.Leader = _leader;
                roamer.CollisionMask = PartyLayers;
                roamer.IsOpen = tile => !barred.Contains(tile) && OpenFor(screen, tile);
                roamer.Touched += OnRoamerTouched;
                int seed = State.SeedFor(id, mark.Id);
                roamer.Fight = FightOf(id, mark);
                roamer.FaceCreature = RoamerTables.Strongest(roamer.Fight.Creatures);
                RoamerLayer.AddChild(roamer);
                roamer.Spawn(TileCentre(id, mark.Tile), FacingOf(def), FaceSprite(roamer.FaceCreature), seed);
                _roamers.Add(roamer);
            }
        }
        ShadeRoamers();
    }

    /// <summary>The fight the roamer of <paramref name="mark"/> stands for: the same each time for its seed.</summary>
    private FieldEncounter FightOf(string id, ScreenRoamerData mark) =>
        FieldEncounter.Roll(id, mark.Id, mark.Table, State.SeedFor(id, mark.Id));

    private string FaceOf(string id, ScreenRoamerData mark) => RoamerTables.Strongest(FightOf(id, mark).Creatures);

    /// <summary>True for a global tile of floor that <paramref name="screen"/> painted.</summary>
    private bool OpenFor(string screen, PF2eVec global)
    {
        var merged = Plan.Merged(global);
        return Plan.Layout.IsInBounds(merged.x, merged.y) && Plan.IsFloor(global) && Plan.RoomAt(global) == screen;
    }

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

    private void OnRoamerTouched(FieldRoamer roamer)
    {
        if (Blocked || PendingFight != null) return;
        if (RoamerTouched == null)
        {
            GD.PushWarning($"[FieldSegment] roamer {roamer.ScreenId}:{roamer.Id} touched the party; no host fights it (the field runs on its own, not under the Prologue).");
            return;
        }
        var fight = roamer.Fight ?? FieldEncounter.Roll(roamer.ScreenId, roamer.Id, roamer.Table, State.SeedFor(roamer.ScreenId, roamer.Id));
        PendingFight = fight;
        _roamerOfFight[fight.Id] = roamer;
        GD.Print($"[FieldSegment] roamer {fight.Id} -> {string.Join(", ", fight.Creatures)} (seed {fight.Seed})");
        RoamerTouched.Invoke(fight);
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

    private void FreeRoamers()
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

    private void FreezeRoamers(bool frozen)
    {
        foreach (var roamer in _roamers) roamer.Frozen = frozen;
    }

    /// <summary>After a resume: every roamer near the party forgets it for a moment.</summary>
    private void StartleRoamers()
    {
        if (_leader == null) return;
        var at = _leader.GlobalPosition;
        foreach (var roamer in _roamers)
            if (new Vector2(roamer.GlobalPosition.X - at.X, roamer.GlobalPosition.Z - at.Z).Length() <= RoamerStartleMetres)
                roamer.Startle();
    }

    /// <summary>Full brightness in the lit room, <see cref="RoamerDimShade"/> elsewhere.</summary>
    private void ShadeRoamers()
    {
        foreach (var roamer in _roamers) roamer.SetShade(roamer.ScreenId == ActiveScreen ? 1f : RoamerDimShade);
        ShadePacks();
    }
}
