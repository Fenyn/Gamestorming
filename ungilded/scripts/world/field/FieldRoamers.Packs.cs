using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Content;
using Ungilded.Data;

namespace Ungilded.World;

/// <summary>
/// The story packs of a <see cref="FieldSegment"/>: one <see cref="FieldPack"/> per <c>pack:</c> mark
/// of the built floor's screens, less the packs the party has beaten this run
/// (<see cref="WorldState.BeatenPacks"/>). A pack belongs to a story spot of its screen and shows the
/// creatures of that spot's fight. It waits still on its tiles; when the host plays the spot's beat
/// it steps toward the party (<see cref="StepOutPacks"/>), and once the fight is won the host clears
/// it (<see cref="ClearPacks"/>), so it never stands again. A pack with grates stays out of sight and
/// climbs out of them when its spot plays, with the camera on the grates and the party. Only the lit
/// room's packs show; a pack in another room would show through a cut stub ahead of its spot. During
/// the intro's flight every pack shows, dimmed outside the lit room like the roamers. Packs are freed
/// with the floor.
/// </summary>
public partial class FieldRoamers
{
    private readonly Dictionary<StringName, FieldPack> _castCreatures = new();

    /// <summary>The creature of the pack that stepped out last which plays <paramref name="id"/>: each new id takes the next one
    /// and keeps it until another pack steps out.</summary>
    internal FieldPack? CreatureFor(StringName id)
    {
        if (_castCreatures.TryGetValue(id, out var bound) && IsInstanceValid(bound)) return bound;
        var next = SteppedOutPacks.FirstOrDefault(p => !_castCreatures.Values.Contains(p));
        if (next == null) return null;
        _castCreatures[id] = next;
        return next;
    }

    [Export] public PackedScene? PackScene { get; set; }

    private Node3D PackLayer => GetNode<Node3D>("%Packs");

    /// <summary>The built floor's pack creatures that still stand.</summary>
    public IReadOnlyList<FieldPack> Packs => _packs;

    /// <summary>The pack creatures the last <see cref="StepOutPacks"/> moved, while they stand.</summary>
    public IReadOnlyList<FieldPack> SteppedOutPacks => _steppedOut.Where(IsInstanceValid).ToList();

    private readonly List<FieldPack> _packs = new();
    private readonly List<FieldPack> _steppedOut = new();

    internal IEnumerable<Func<bool>?> WirePacks()
    {
        if (PackScene == null) yield break;
        foreach (var (id, def) in _floor.Plan.Screens)
        {
            string screen = id;
            foreach (var mark in PacksOf(def))
            {
                if (State.BeatenPacks.Contains((id, mark.Spot))) continue;
                yield return SpriteReady(mark.Creature);
                var pack = PackScene.Instantiate<FieldPack>();
                pack.Name = $"{id}_{mark.Id}";
                pack.ScreenId = id;
                pack.Spot = mark.Spot;
                pack.Creature = mark.Creature;
                pack.Home = _floor.Plan.Global(id, mark.Tile);
                pack.Ground = _floor.Ground;
                pack.IsOpen = tile => _floor.OpenFor(screen, tile);
                pack.Grates = mark.Grates.Select(g => _floor.TileCentre(id, g)).ToList();
                PackLayer.AddChild(pack);
                yield return null;
                var (sprite, width) = PackSprite(mark.Creature);
                pack.Spawn(_floor.TileCentre(id, mark.Tile), PackFacing(def, mark), sprite, width);
                _packs.Add(pack);
            }
        }
        ShadePacks();
    }

    /// <summary>The pack creatures of <paramref name="def"/> that stand in the run's mode.</summary>
    private IEnumerable<ScreenPackData> PacksOf(ScreenDefinition def) => def.Packs.Where(p => p.StandsIn(State.Tutorial));

    /// <summary>The authored facing, or the way to the centre of the pack's spot.</summary>
    private static Vector2 PackFacing(ScreenDefinition def, ScreenPackData mark)
    {
        if (mark.Facing.x != 0 || mark.Facing.y != 0) return new Vector2(mark.Facing.x, mark.Facing.y);
        var spot = def.Spots.First(s => s.Id == mark.Spot);
        var centre = new Vector2(spot.Tile.x + spot.Size.x * 0.5f, spot.Tile.y + spot.Size.y * 0.5f);
        return centre - new Vector2(mark.Tile.x + 0.5f, mark.Tile.y + 0.5f);
    }

    /// <summary>Load the sprites of the floor's packs and roamers on worker threads while its terrain is built.</summary>
    internal void RequestSprites()
    {
        if (MadeRooms != null) return;
        foreach (var (id, def) in _floor.Plan.Screens)
        {
            foreach (var mark in PacksOf(def))
                if (!State.BeatenPacks.Contains((id, mark.Spot)) && SpriteFolder(mark.Creature) is { } folder) EnemySpriteMap.Request(folder);
            foreach (var mark in def.Roamers)
                if (!State.BeatenRoamers.Contains((id, mark.Id)) && SpriteFolder(FaceOf(id, mark)) is { } folder) EnemySpriteMap.Request(folder);
        }
    }

    private static string? SpriteFolder(string creatureId) => PrologueBestiary.Find(creatureId) is { } creature
        ? EnemySpriteMap.FolderForCreature(creature.CreatureName, creature.StatBlock.CreatureSize) : null;

    private static Func<bool>? SpriteReady(string creatureId) =>
        SpriteFolder(creatureId) is { } folder ? () => EnemySpriteMap.IsReady(folder) : null;

    private static (EnemySpriteDefinition? Sprite, int Width) PackSprite(string creatureId)
    {
        var creature = PrologueBestiary.Find(creatureId);
        if (creature == null) return (null, 1);
        var size = creature.StatBlock.CreatureSize;
        return (EnemySpriteMap.Definition(EnemySpriteMap.FolderForCreature(creature.CreatureName, size)),
            PF2e.Utilities.CreatureSizeHelper.GetTileWidth(size));
    }

    /// <summary>The standing pack creatures of every spot of this floor whose beat is <paramref name="beat"/>.</summary>
    public List<FieldPack> PacksFor(string beat) =>
        _packs.Where(p => IsInstanceValid(p) && SpotBeat(p.ScreenId, p.Spot) == beat).ToList();

    private string? SpotBeat(string screen, string spot) =>
        _floor.Plan.Screens.TryGetValue(screen, out var def) ? def.Spots.FirstOrDefault(s => s.Id == spot).BeatId : null;

    /// <summary>Every pack of <paramref name="beat"/>'s spots turns to the leader, shows its emote and
    /// steps toward it. The task ends when all of them stand again.</summary>
    public Task StepOutPacks(string beat)
    {
        var packs = PacksFor(beat);
        if (packs.Count == 0 || _party.Leader == null) return Task.CompletedTask;
        _steppedOut.Clear();
        _steppedOut.AddRange(packs);
        _castCreatures.Clear();
        var leader = _party.Leader.GlobalPosition;
        GD.Print($"[FieldSegment] pack of {beat} steps out ({packs.Count})");
        var climbers = packs.Where(p => p.Hiding).ToList();
        if (climbers.Count > 0)
            Camera.FrameDialogue(_party.Figures().Concat(climbers.SelectMany(p => p.Grates)).Concat(climbers.Select(p => p.GlobalPosition)).ToList());
        var stops = packs.ToDictionary(p => p, p => p.GlobalPosition);
        var under = climbers.GroupBy(p => p.Grate!.Value).SelectMany(g => g.Select((p, i) => (p, i))).ToDictionary(c => c.p, c => c.i);
        return Task.WhenAll(packs.Select(p => ComeOut(p, under.GetValueOrDefault(p, -1), leader, stops)));
    }

    private static async Task ComeOut(FieldPack pack, int order, Vector3 leader, Dictionary<FieldPack, Vector3> stops)
    {
        if (order >= 0) await pack.ClimbOut(order);
        if (IsInstanceValid(pack) && pack.IsInsideTree()) await pack.StepOut(leader, stops);
    }

    /// <summary>The packs of every spot whose beat is <paramref name="beat"/>, on any floor, are
    /// beaten for the run; those standing go now.</summary>
    public void ClearPacks(string beat)
    {
        foreach (var def in _definitions)
            foreach (var spot in def.Spots)
                if (spot.BeatId == beat && def.Packs.Any(p => p.Spot == spot.Id))
                    State.BeatenPacks.Add((def.Layout.Name, spot.Id));
        for (int i = _packs.Count - 1; i >= 0; i--)
        {
            var pack = _packs[i];
            if (!State.BeatenPacks.Contains((pack.ScreenId, pack.Spot))) continue;
            _packs.RemoveAt(i);
            _steppedOut.Remove(pack);
            pack.GetParent()?.RemoveChild(pack);
            pack.QueueFree();
        }
    }

    private void FreePacks()
    {
        foreach (var pack in _packs)
        {
            pack.GetParent()?.RemoveChild(pack);
            pack.QueueFree();
        }
        _packs.Clear();
        _steppedOut.Clear();
        _castCreatures.Clear();
    }

    /// <summary>Where the lit room's pack creatures stand. The cutaway keeps them in view as it keeps
    /// the party, so a pack waiting behind a wall block still shows.</summary>
    internal IEnumerable<Vector3> PackFigures() =>
        _packs.Where(p => IsInstanceValid(p) && !p.Hiding && p.ScreenId == _floor.ActiveScreen).Select(p => p.Standing);

    /// <summary>Full brightness in the lit room, <see cref="RoamerDimShade"/> elsewhere; outside the
    /// lit room hidden unless the intro's flight is on.</summary>
    private void ShadePacks()
    {
        foreach (var pack in _packs)
        {
            bool lit = pack.ScreenId == _floor.ActiveScreen;
            pack.Visible = lit;
            pack.SetShade(lit ? 1f : RoamerDimShade);
        }
    }
}
