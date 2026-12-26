using System;
using System.Collections.Generic;
using Godot;
using Ungilded.Look;
using Ungilded.Props;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// The lit room of a <see cref="FieldSegment"/>. The room that holds the leader's tile is lit:
/// <see cref="LookScene.BoardRectGlobal"/> tweens to its rect, the look's halo darkens and
/// desaturates everything outside it, the torches of the other rooms dim, and the cutaway takes down
/// only the walls in front of the lit room (FieldSegment.Cutaway.cs).
/// </summary>
public partial class FieldSegment
{
    [Export] public float RoomFadeSeconds { get; set; } = 0.6f;

    /// <summary>How far terrain outside the lit room darkens, 0..1.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float RoomDarken { get; set; } = 0.55f;

    /// <summary>How far terrain outside the lit room loses its colour, 0..1.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float RoomDesaturate { get; set; } = 0.65f;

    /// <summary>Metres past the lit room's edge over which the dim reaches full strength.</summary>
    [Export] public float RoomFalloffMetres { get; set; } = 3f;

    /// <summary>The lit room.</summary>
    public string ActiveScreen { get; private set; } = "";

    /// <summary>Each room's rect in world metres on the ground plane (x, z).</summary>
    public IReadOnlyDictionary<string, Rect2> Rooms => _rooms;

    /// <summary>The value last written to <see cref="LookScene.BoardRectGlobal"/>: x0, z0, x1, z1.</summary>
    public Vector4 LitRect { get; private set; }

    /// <summary>Each torch light the dressing placed, with the room it hangs in.</summary>
    public IReadOnlyList<(FlickerLight Light, string Room)> TorchRooms => _torchRooms;

    /// <summary>Old room id, new room id.</summary>
    public event Action<string, string>? ActiveRoomChanged;

    private readonly Dictionary<string, Rect2> _rooms = new();
    private readonly List<(FlickerLight Light, string Room)> _torchRooms = new();
    private Tween? _roomTween;

    /// <summary>Light <paramref name="screenId"/>: tween the lit rect to its room, or snap to it.</summary>
    public void SetActiveRoom(string screenId, bool tween)
    {
        string from = ActiveScreen;
        ActiveScreen = screenId;
        var r = _rooms[screenId];
        var target = new Vector4(r.Position.X, r.Position.Y, r.End.X, r.End.Y);
        _roomTween?.Kill();
        _roomTween = null;
        if (!tween || RoomFadeSeconds <= 0f) ApplyLitRect(target);
        else
        {
            _roomTween = CreateTween();
            _roomTween.TweenMethod(Callable.From<Vector4>(ApplyLitRect), LitRect, target, RoomFadeSeconds);
        }
        LightTorches();
        ShadeRoamers();
        if (from != "" && from != screenId) TurnForRoom(screenId);
        CutForRoom(screenId, atOnce: !tween);
        SetRoomView();
        if (from == "" || from == screenId) return;
        ActiveRoomChanged?.Invoke(from, screenId);
    }

    /// <summary>Light every room at once (a dev overview). The next room change dims them again.</summary>
    public void LightAll()
    {
        _roomTween?.Kill();
        _roomTween = null;
        var all = new Rect2();
        bool first = true;
        foreach (var rect in _rooms.Values)
        {
            all = first ? rect : all.Merge(rect);
            first = false;
        }
        CutForEveryRoom();
        ApplyLitRect(new Vector4(all.Position.X, all.Position.Y, all.End.X, all.End.Y));
    }

    private void ApplyLitRect(Vector4 rect)
    {
        LitRect = rect;
        RenderingServer.GlobalShaderParameterSet(LookScene.BoardRectGlobal, rect);
    }

    /// <summary>The segment's own dim values replace the look's halo values while it is up. A made room keeps the look's,
    /// so a fight in it looks the same.</summary>
    private void ApplyDim()
    {
        if (MadeRooms == null)
            RenderingServer.GlobalShaderParameterSet(LookScene.HaloGlobal, new Vector4(RoomDesaturate, RoomDarken, RoomFalloffMetres, 1f));
    }

    /// <summary>Give each torch the dressing placed the room of the floor tile in front of its wall.</summary>
    private void WireTorches()
    {
        _torchRooms.Clear();
        if (Stage.Look?.Dressing is not { } dressing) return;
        foreach (var torch in dressing.TorchLights)
        {
            var global = new PF2eVec(Plan.Origin.x + torch.Tile.X, Plan.Origin.y + torch.Tile.Y);
            if (Plan.RoomAt(global) is { } room) _torchRooms.Add((torch.Light, room));
        }
    }

    /// <summary>Full torches in the lit room, dimmed ones elsewhere.</summary>
    private void LightTorches()
    {
        foreach (var (light, room) in _torchRooms)
            if (IsInstanceValid(light)) light.SetRoomLit(room == ActiveScreen);
    }
}
