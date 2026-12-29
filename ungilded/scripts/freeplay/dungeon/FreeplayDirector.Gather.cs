using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Gathering;
using Ungilded.Terrain;
using Ungilded.World;

namespace Ungilded.Freeplay;

/// <summary>The materials of a room, struck loose as at home. What a spot holds and whether it is taken stays in its
/// <see cref="DungeonFindState"/>.</summary>
public partial class FreeplayDirector
{
    private readonly Dictionary<string, GatherSpot> _gathering = new();
    private ScreenScene? _gatheringIn;

    /// <summary>Stand the spots of a room that was built since, and shut them while monsters are there.</summary>
    private void TendGathering(FieldSegment field)
    {
        var scene = field.ScreenNodes[field.ActiveScreen];
        if (_gatheringIn != scene)
        {
            _gatheringIn = scene;
            _gathering.Clear();
            foreach (var place in scene.Spots.GetChildren().OfType<DungeonSpot>())
                if (_rooms!.FindHere(field.ActiveScreen, place.Id) is { Kind: RoomFindKind.Gather } find && _rooms.FindState(find.Id) is { Done: false } state)
                    StandGathering(field, place, find, state);
        }
        bool guarded = Session.Run.Dungeon!.Here.Foes.Count > 0;
        foreach (var spot in _gathering.Values) spot.Locked = guarded;
    }

    private void StandGathering(FieldSegment field, DungeonSpot place, RoomFind find, DungeonFindState state)
    {
        var pieces = field.Stage.LiftFind(find.Id);
        if (pieces.Count == 0) return;
        var spot = Dungeon!.GatherScene.Instantiate<GatherSpot>();
        spot.Kind = Dungeon.GatherKinds[find.Material];
        spot.Id = find.Id;
        (spot.GivesItem, spot.GivesCount) = (state.Item ?? find.Material, state.Count);
        var foot = pieces[0].At.Origin;
        spot.Looks = new[] { new GatherLook { Kind = spot.Kind, Small = new[] { Model(pieces, foot) } } };
        spot.Position = place.ToLocal(foot);
        place.AddChild(spot);
        // The spot turns its model by chance, and these have to stand as the room has them.
        spot.Rotation = new Vector3(0f, -spot.GetChild<Node3D>(0).Rotation.Y, 0f);
        spot.Taken += (_, _, _) => Guard(() => Take(find, state, critical: false));
        place.Verb = spot.Data.Verb;
        place.LitThings = spot.Things.ToArray();
        _gathering[find.Id] = spot;
    }

    private static PackedScene Model(IReadOnlyList<(RoomPieces Pieces, Transform3D At)> pieces, Vector3 foot)
    {
        var root = new Node3D();
        foreach (var (piece, at) in pieces)
        {
            var part = new MeshInstance3D
            {
                Mesh = piece.Mesh,
                MaterialOverride = piece.Paint,
                Transform = at with { Origin = at.Origin - foot },
                CastShadow = piece.Shadow ? GeometryInstance3D.ShadowCastingSetting.On : GeometryInstance3D.ShadowCastingSetting.Off,
            };
            root.AddChild(part);
            part.Owner = root;
        }
        var scene = new PackedScene();
        scene.Pack(root);
        root.Free();
        return scene;
    }
}
