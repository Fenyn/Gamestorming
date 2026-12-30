using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.MapGen;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>The secret doors of a made room. The ground with each one open is built over the frames after the room, so that opening it only
/// changes what shows.</summary>
public partial class FieldSegment
{
    private sealed class Secret
    {
        public StagedWork? Work;
        public AheadView? Ahead;
        public FloorCuts? Cuts;
    }

    private readonly Dictionary<string, Secret> _secrets = new();

    /// <summary>The skirt the floor in view is read from while it is not the one that shows.</summary>
    private MapLayout? _aheadSkirt;

    private bool IsShutSecret(int x, int y) => MadeRooms != null && (_aheadSkirt ?? Stage.Skirt?.Layout) is { } layout
        && layout.GetTile(x, y) == TileRole.Wall && layout.Holds(x, y, SquareFeature.SecretDoor);

    private void BuildSecretsAhead()
    {
        DropSecrets();
        if (MadeRooms is not { } made) return;
        _cue?.Prepare(Stage.SecretThings());
        if (!TerrainStage.WallsSecrets(Biome())) return;
        string room = Plan.Screens.Keys.First();
        foreach (string exit in made.SecretExits(room))
        {
            var secret = _secrets[exit] = new Secret();
            secret.Work = new StagedWork(SecretSteps(secret, room, exit));
        }
        _ = RunSecrets(_secrets.Values.ToList());
    }

    /// <summary>One door after another, each a little in every frame.</summary>
    private async Task RunSecrets(List<Secret> secrets)
    {
        foreach (var secret in secrets) await secret.Work!.OverFrames(this);
    }

    private IEnumerable<System.Func<bool>?> SecretSteps(Secret secret, string room, string exit)
    {
        yield return null;
        var painting = Task.Run(() => MadeRooms!.ShownWith(room, exit));
        yield return StagedWork.Until(painting);
        foreach (var step in Stage.AheadSteps(painting.GetAwaiter().GetResult(), Biome(), ahead => secret.Ahead = ahead)) yield return step;
        yield return null;
        if (secret.Ahead!.Cutaway is not { } map) yield break;
        _aheadSkirt = secret.Ahead.Skirt.Layout;
        var (floors, blocks) = (RoomFloors(), SightBlocks());
        _aheadSkirt = null;
        var finding = Task.Run(() => FindCuts(map, null, floors, blocks));
        yield return StagedWork.Until(finding);
        secret.Cuts = finding.GetAwaiter().GetResult();
    }

    private void DropSecrets()
    {
        foreach (var secret in _secrets.Values)
        {
            if (secret.Work is { Done: false } work) work.Drop();
            secret.Ahead?.View.Free();
        }
        _secrets.Clear();
    }

    /// <summary>The secret door a spot opens, or null.</summary>
    private SecretDoorway? SecretBy(StorySpot spot) => MadeRooms?.SecretBehind(spot.ScreenId, spot.Id) is { } exit ? DoorwayOf(spot.ScreenId, exit) : null;

    private SecretDoorway? DoorwayOf(string room, string exit)
    {
        var tile = Plan.Screens[room].Exits.First(e => e.Id == exit).Tile;
        return Stage.SecretAt(new Vector2I(tile.x, tile.y));
    }

    /// <summary>Open a secret door of the room the party is in. <paramref name="opened"/> runs once the door has moved, and the party can then walk through.</summary>
    public async Task OpenSecret(string exit, System.Action opened)
    {
        string room = ActiveScreen;
        HideCue();
        var door = DoorwayOf(room, exit);
        if (_secrets.Remove(exit, out var secret))
        {
            secret.Work!.Finish();
            door?.Part(Stage, secret.Ahead!);
            // The ground takes the next frame's share.
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            if (!IsInstanceValid(this) || ActiveScreen != room)
            {
                secret.Ahead!.View.Free();
                return;
            }
            Stage.Show(secret.Ahead!);
            if (secret.Cuts is { } cuts)
            {
                TakeCuts(cuts, redraw: true);
                CutForRoom(room, atOnce: true);
            }
        }
        if (door != null) await door.Open();
        if (!IsInstanceValid(this) || ActiveScreen != room || !_exitNodes.TryGetValue((room, exit), out var way)) return;
        opened();
        way.Monitoring = true;
        // What was built for the room's other doors has this one shut.
        BuildSecretsAhead();
    }
}
