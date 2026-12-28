using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// Parking the field while a host runs something else on the same world (a fight on the parked
/// combat scene): <see cref="SuspendAsync"/> notes where the party stands, frees the built floor,
/// switches the look off (its environment, halo and tint go back) and hides the field;
/// <see cref="ResumeAsync"/> builds that floor again and puts the party back. The field state stays
/// in <see cref="State"/> throughout. A floor that is kept is not freed: it stands idle out of sight, and coming back takes a frame. The party stays frozen while parked, and after resume while
/// the host still holds it.
/// </summary>
public partial class FieldSegment
{
    /// <summary>Where the party stood when the field was parked: floor, global tile and facing.</summary>
    public readonly record struct ParkedParty(int Floor, PF2eVec Tile, Vector2 Facing);

    private ParkedParty? _parked;

    /// <summary>True between <see cref="SuspendAsync"/> and <see cref="ResumeAsync"/>.</summary>
    public bool Suspended => _parked != null;

    private bool _keptFloor;

    public async Task SuspendAsync(bool keep = false)
    {
        if (_parked != null) return;
        BeginMove();
        var at = Walker?.GlobalPosition ?? _leader?.GlobalPosition ?? Vector3.Zero;
        var tile = GridSpace.WorldToGrid(at);
        _parked = new ParkedParty(CurrentFloor, tile, ParkedFacing(tile));
        Walker?.SetCollisionEnabled(false);
        _keptFloor = keep;
        if (keep) ProcessMode = ProcessModeEnum.Disabled;
        else TearDownFloor();
        Stage.SetLookActive(false);
        Camera.Camera.Current = false;
        Visible = false;
        SetProcess(false);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    public async Task ResumeAsync()
    {
        Audio.SoundBoard.Instance?.LeaveContact();
        if (_parked is not { } parked) return;
        _parked = null;
        Visible = true;
        SetProcess(true);
        if (_keptFloor) TakeBackFloor();
        else
        {
            if (MadeRooms != null) PlanWorld();
            BuildFloor(parked.Floor);
        }
        Walker?.SetCollisionEnabled(true);

        var at = new Vector3(parked.Tile.x + 0.5f, 0f, parked.Tile.y + 0.5f);
        PlaceParty(at, parked.Facing);
        StartleRoamers();
        if (Plan.RoomAt(parked.Tile) is { } room) SetActiveRoom(room, false);
        Camera.Camera.Current = true;
        Camera.SnapToFollowTarget();
        EndMove();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    /// <summary>Bring the kept floor back as a new build would leave it: in its own look, without whoever has played their beat.</summary>
    private void TakeBackFloor()
    {
        _keptFloor = false;
        ProcessMode = ProcessModeEnum.Inherit;
        Stage.TakeBack();
        ApplyDim();
        ApplyLitRect(LitRect);
        if (FloorLook() is { Length: > 0 } look) Stage.BlendLook(look, 0f);
        foreach (var figure in _figures.Where(f => IsInstanceValid(f) && _screens.Keys.Any(id => BeatPlayed(id, f.Beat))).ToList())
        {
            _figures.Remove(figure);
            figure.QueueFree();
        }
    }

    /// <summary>The way the party faced when parked: the walker's last facing, else the inward
    /// step of the entry exit of the room it stands in, so the follower has a side to stand on.</summary>
    private Vector2 ParkedFacing(PF2eVec tile)
    {
        if (Walker is { Facing: var facing } && facing != Vector2.Zero) return facing;
        if (Plan.RoomAt(tile) is not { } room) return Vector2.Zero;
        var screen = Plan.Screens[room];
        if (!screen.Exits.Any(e => e.Id == screen.StartExit)) return Vector2.Zero;
        var (_, inward) = Plan.ArrivalTile(room, screen.StartExit);
        return new Vector2(inward.x, inward.y);
    }
}
