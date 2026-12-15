using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.World;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// The scene-lit rim side by side (sewer review round 4, item 1). With <c>--rim-options</c> after
/// <c>--</c>, rendered, the spike holds the party and stands three roamers: one on the floor in front
/// of a lit-room torch, so the torch is behind it as the camera sees it; one <see cref="RimFrontMetres"/>
/// beyond the party, so the party's lantern lights it from the front; and one in a dark room. It
/// frames each in turn at the dialogue close-up's distance and saves the three crops as
/// <see cref="RimSheetFile"/>, then the spike stops.
/// </summary>
public partial class FieldRoamSpike
{
    [Export] public string RimSheetFile { get; set; } = "r4_rim_light.png";
    [Export] public Vector2I RimSheetCell { get; set; } = new(620, 349);

    /// <summary>Metres from the torch's wall foot toward the camera the back-lit rat stands.</summary>
    [Export] public float RimTorchMetres { get; set; } = 1.2f;

    /// <summary>Metres beyond the party, away from the camera, the front-lit rat stands.</summary>
    [Export] public float RimFrontMetres { get; set; } = 2f;

    /// <summary>Least metres from the party to the back-lit rat, past the lantern's reach.</summary>
    [Export] public float RimClearOfLanternMetres { get; set; } = 5f;

    /// <summary>Metres from the party to the dark-room rat, give or take one.</summary>
    [Export] public float RimDarkMetres { get; set; } = 8f;

    [Export] public float RimSettleSeconds { get; set; } = 1.2f;

    private const string RimOptionsArg = "--rim-options";
    private static bool RimOptionsOnly => OS.GetCmdlineUserArgs().Contains(RimOptionsArg);

    private async Task CaptureRimOptions(FieldSegment field, PartyWalker walker, Follower follower)
    {
        string lit = field.ActiveScreen;
        var rats = field.Roamers.Where(r => r.Actor != null).Take(3).ToList();
        if (Headless || rats.Count < 3 || rats[0].Look == null)
        {
            Check($"rim light: a rendered run with three roamers on the floor ({rats.Count})", false);
            return;
        }
        var toward = field.Camera.Camera.GlobalBasis.Z with { Y = 0f };
        toward = toward.Normalized();
        if (Staging(field, rats[0], lit, toward) is not { } stage)
        {
            Check($"rim light: a torch in {lit} with floor in front of it, a party tile and a dark-room tile", false);
            return;
        }
        field.Held = true;
        Stand(walker, follower, Centre(stage.Party), TileWorld(field, stage.Front) );
        var spots = new[] { stage.Back, stage.Front, stage.Dark };
        for (int i = 0; i < 3; i++)
        {
            var rat = rats[i];
            rat.GlobalPosition = TileWorld(field, spots[i]);
            rat.Actor!.Face(new Vector2(-toward.X, -toward.Z).Rotated(Mathf.Pi / 2f));
            rat.SetShade(i < 2 ? 1f : field.RoamerDimShade);
        }
        field.Camera.SnapToFollowTarget();
        GD.Print($"[FieldRoam] rim light: party {stage.Party}, torch-behind rat {stage.Back}, front-lit rat {stage.Front} "
            + $"({Plane(rats[1].GlobalPosition - walker.GlobalPosition).Length():0.0} m), dark rat {stage.Dark} "
            + $"({Plane(rats[2].GlobalPosition - walker.GlobalPosition).Length():0.0} m), torch at {stage.Torch}");

        var frames = new List<(string Label, Image Frame)>();
        var labels = new[] { "torch behind", "lit from the front", "unlit room" };
        for (int i = 0; i < 3; i++)
        {
            var side = field.Camera.Camera.GlobalBasis.X * 0.5f;
            field.Camera.FrameDialogue(new List<Vector3> { rats[i].GlobalPosition - side, rats[i].GlobalPosition + side });
            await WaitSeconds(RimSettleSeconds);
            frames.Add((labels[i], CropAround(Grab(), field, rats[i])));
        }
        await SaveSheet(frames, ShotDirectory, RimSheetFile, 3, RimSheetCell);
    }

    /// <summary>A lit-room torch with open floor <see cref="RimTorchMetres"/> in front of it toward the
    /// camera; a party tile past the lantern's reach from there with open floor
    /// <see cref="RimFrontMetres"/> beyond it; and a dark room's floor tile about
    /// <see cref="RimDarkMetres"/> from the party.</summary>
    private (PF2eVec Party, PF2eVec Back, PF2eVec Front, PF2eVec Dark, Vector3 Torch)? Staging(
        FieldSegment field, FieldRoamer roamer, string lit, Vector3 toward)
    {
        var mine = Tiles(field, roamer, lit).ToHashSet();
        foreach (var (light, room) in field.TorchRooms)
        {
            if (room != lit || !IsInstanceValid(light)) continue;
            var torch = light.GlobalPosition;
            var back = Tile(torch + toward * RimTorchMetres);
            if (!mine.Contains(back)) continue;
            foreach (var party in mine.OrderBy(t => t.y).ThenBy(t => t.x))
            {
                if (Distance(party, back) < RimClearOfLanternMetres) continue;
                var front = Tile(new Vector3(party.x + 0.5f, 0f, party.y + 0.5f) - toward * RimFrontMetres);
                if (!mine.Contains(front) || Distance(front, back) < RimClearOfLanternMetres) continue;
                var dark = DarkTile(field, party, lit);
                if (dark is { } d) return (party, back, front, d, torch);
            }
        }
        return null;
    }

    private PF2eVec? DarkTile(FieldSegment field, PF2eVec party, string lit)
    {
        int reach = Mathf.CeilToInt(RimDarkMetres) + 1;
        for (int dy = -reach; dy <= reach; dy++)
            for (int dx = -reach; dx <= reach; dx++)
            {
                var tile = new PF2eVec(party.x + dx, party.y + dy);
                if (Mathf.Abs(Distance(tile, party) - RimDarkMetres) > 1f) continue;
                if (field.Plan.IsFloor(tile) && field.Plan.RoomAt(tile) is { } room && room != lit) return tile;
            }
        return null;
    }

    /// <summary>Floor of <paramref name="room"/> the roamer may stand on.</summary>
    private static IEnumerable<PF2eVec> Tiles(FieldSegment field, FieldRoamer roamer, string room)
    {
        var rect = field.Rooms[room];
        for (int y = (int)rect.Position.Y; y < (int)rect.End.Y; y++)
            for (int x = (int)rect.Position.X; x < (int)rect.End.X; x++)
            {
                var tile = new PF2eVec(x, y);
                if (field.Plan.IsFloor(tile) && field.Plan.RoomAt(tile) == room && (roamer.ScreenId != room || roamer.IsOpen?.Invoke(tile) != false))
                    yield return tile;
            }
    }

    private static PF2eVec Tile(Vector3 at) => new(Mathf.FloorToInt(at.X), Mathf.FloorToInt(at.Z));

    private static Vector2 Centre(PF2eVec tile) => new(tile.x + 0.5f, tile.y + 0.5f);

    private static float Distance(PF2eVec a, PF2eVec b) => new Vector2(a.x - b.x, a.y - b.y).Length();

    private static Vector3 TileWorld(FieldSegment field, PF2eVec tile)
    {
        var at = new Vector3(tile.x + 0.5f, 0f, tile.y + 0.5f);
        at.Y = field.Ground.HeightAt(at);
        return at;
    }

    /// <summary>A sheet cell's worth of the frame, 1:1, centred on the rat's body.</summary>
    private Image CropAround(Image frame, FieldSegment field, FieldRoamer rat)
    {
        var view = GetViewport().GetVisibleRect().Size;
        var scale = new Vector2(frame.GetWidth() / view.X, frame.GetHeight() / view.Y);
        var centre = field.Camera.Camera.UnprojectPosition(rat.GlobalPosition + Vector3.Up * 0.3f) * scale;
        var size = new Vector2(RimSheetCell.X, RimSheetCell.Y);
        var corner = (centre - size / 2f).Clamp(Vector2.Zero, new Vector2(frame.GetWidth(), frame.GetHeight()) - size);
        return frame.GetRegion(new Rect2I((Vector2I)corner, RimSheetCell));
    }
}
