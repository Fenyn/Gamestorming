using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Combat;
using Ungilded.Look;
using Ungilded.Props;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// The light and the camera view of the lit room of a <see cref="FieldSegment"/>. The room that holds the leader's tile is lit:
/// <see cref="LookScene.BoardRectGlobal"/> tweens to its rect, the look's halo darkens and
/// desaturates everything outside it, and the torches of the other rooms dim.
/// </summary>
public partial class FieldRooms : Node
{
    private FieldInputs _inputs = null!;
    private BuiltFloor _floor = null!;
    private FieldParty _party = null!;

    internal void Wire(FieldInputs inputs, BuiltFloor floor, FieldParty party)
    {
        _inputs = inputs;
        _floor = floor;
        _party = party;
    }

    private TerrainStage Stage => _inputs.Stage;
    private OrbitCameraRig Camera => _inputs.Camera;
    private WorldState State => _inputs.State;
    private IMadeRooms? MadeRooms => _inputs.MadeRooms;

    [Export] public float RoomFadeSeconds { get; set; } = 0.6f;

    /// <summary>How far terrain outside the lit room darkens, 0..1.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float RoomDarken { get; set; } = 0.55f;

    /// <summary>How far terrain outside the lit room loses its colour, 0..1.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float RoomDesaturate { get; set; } = 0.65f;

    /// <summary>Metres past the lit room's edge over which the dim reaches full strength.</summary>
    [Export] public float RoomFalloffMetres { get; set; } = 3f;

    /// <summary>The value last written to <see cref="LookScene.BoardRectGlobal"/>: x0, z0, x1, z1.</summary>
    public Vector4 LitRect { get; private set; }

    /// <summary>Each torch light the dressing placed, with the room it hangs in.</summary>
    public IReadOnlyList<(FlickerLight Light, string Room)> TorchRooms => _torchRooms;
    private readonly List<(FlickerLight Light, string Room)> _torchRooms = new();
    private Tween? _roomTween;

    /// <summary>Light a room: tween the lit rect to it, or snap to it.</summary>
    internal void Light(string screenId, bool tween)
    {
        var target = Corners(_floor.RoomRects[screenId]);
        StopFade();
        if (!tween || RoomFadeSeconds <= 0f) ApplyLitRect(target);
        else
        {
            _roomTween = CreateTween();
            _roomTween.TweenMethod(Callable.From<Vector4>(ApplyLitRect), LitRect, target, RoomFadeSeconds);
        }
        LightTorches();
    }

    /// <summary>Light all rooms of the floor at once.</summary>
    internal void LightEvery()
    {
        StopFade();
        ApplyLitRect(Corners(_floor.RoomRects.Values.Aggregate((all, rect) => all.Merge(rect))));
    }

    private static Vector4 Corners(Rect2 rect) => new(rect.Position.X, rect.Position.Y, rect.End.X, rect.End.Y);

    internal void StopFade()
    {
        _roomTween?.Kill();
        _roomTween = null;
    }

    internal void ForgetTorches() => _torchRooms.Clear();

    internal void ApplyLitRect(Vector4 rect)
    {
        LitRect = rect;
        RenderingServer.GlobalShaderParameterSet(LookScene.BoardRectGlobal, rect);
    }

    /// <summary>The segment's own dim values replace the look's halo values while it is up. A made room keeps the look's,
    /// so a fight in it looks the same.</summary>
    internal void ApplyDim()
    {
        if (MadeRooms == null)
            RenderingServer.GlobalShaderParameterSet(LookScene.HaloGlobal, new Vector4(RoomDesaturate, RoomDarken, RoomFalloffMetres, 1f));
    }

    /// <summary>Give each torch the dressing placed the room of the floor tile in front of its wall.</summary>
    internal void WireTorches()
    {
        _torchRooms.Clear();
        if (Stage.Look?.Dressing is not { } dressing) return;
        foreach (var torch in dressing.TorchLights)
        {
            var global = new PF2eVec(_floor.Plan.Origin.x + torch.Tile.X, _floor.Plan.Origin.y + torch.Tile.Y);
            if (_floor.Plan.RoomAt(global) is { } room) _torchRooms.Add((torch.Light, room));
        }
    }

    /// <summary>Full torches in the lit room, dimmed ones elsewhere.</summary>
    private void LightTorches()
    {
        foreach (var (light, room) in _torchRooms)
            if (IsInstanceValid(light)) light.SetRoomLit(room == _floor.ActiveScreen);
    }
}
