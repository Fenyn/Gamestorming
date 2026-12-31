using System;
using Godot;
using PF2e.MapGen;
using Ungilded.World;

namespace Ungilded.Fishing;

/// <param name="Square">The middle of the water square a full cast lands on, at the height of the floor.</param>
/// <param name="Bank">Where the water begins on the way there.</param>
public readonly record struct CastSpot(Vector3 Square, Vector3 Bank, FishWater Water);

/// <summary>Finds the water a cast reaches.</summary>
public static class Casting
{
    private const float Step = 0.25f;

    /// <summary>The farthest open water in front of the leader before the next land, or null without water in reach.</summary>
    /// <param name="reach">Metres it goes, at the most.</param>
    /// <param name="seen">False for a place the cast must not land on, or null.</param>
    public static CastSpot? Find(FieldSegment field, PartyWalker leader, FishingData data, float reach, Func<Vector3, bool>? seen = null)
    {
        if (leader.Ground is not { } ground || !field.Floor.Screens.TryGetValue(field.Floor.ActiveScreen, out var screen)) return null;
        var (from, ahead) = (leader.GlobalPosition, new Vector3(leader.Facing.X, 0f, leader.Facing.Y));
        Vector3? bank = null, square = null;
        for (float far = Step; far <= reach; far += Step)
        {
            var at = from + ahead * far;
            if (!IsOpen(field, ground, screen, data, at))
            {
                if (bank != null) break;
                continue;
            }
            if (bank == null && far > data.Cast.BankReach) return null;
            bank ??= at;
            if (far >= data.Cast.Nearest && seen?.Invoke(at) != false) square = new Vector3(Mathf.Floor(at.X) + 0.5f, from.Y, Mathf.Floor(at.Z) + 0.5f);
        }
        if (square is not { } spot) return null;
        return new(spot, bank!.Value, WaterAt(field, ground, screen, data, spot));
    }

    /// <summary>What kind of water a water square is.</summary>
    public static FishWater WaterAt(FieldSegment field, FieldGround ground, Node3D screen, FishingData data, Vector3 at)
    {
        var local = at - screen.GlobalPosition;
        return data.IsRiver(field.Floor.ActiveScreen, local.X, local.Z) ? FishWater.River : IsDeep(ground, at, data.DeepFrom) ? FishWater.Deep : FishWater.Shallow;
    }

    /// <summary>True on water with nothing in the way.</summary>
    public static bool IsOpen(FieldSegment field, FishingData data, Vector3 at)
        => field.Party.Walker?.Ground is { } ground && field.Floor.Screens.TryGetValue(field.Floor.ActiveScreen, out var screen) && IsOpen(field, ground, screen, data, at);

    private static bool IsOpen(FieldSegment field, FieldGround ground, Node3D screen, FishingData data, Vector3 at)
        => ground.RoleAt(at) == TileRole.Water && at - screen.GlobalPosition is var here && !data.IsClosed(field.Floor.ActiveScreen, here.X, here.Z);

    /// <summary>No land stands within <paramref name="reach"/> metres. A dock is no land.</summary>
    private static bool IsDeep(FieldGround ground, Vector3 at, int reach)
    {
        for (int x = -reach; x <= reach; x++)
            for (int z = -reach; z <= reach; z++)
                if (x * x + z * z <= reach * reach && ground.RoleAt(at + new Vector3(x, 0f, z)) is not (TileRole.Water or TileRole.Bridge)) return false;
        return true;
    }
}
