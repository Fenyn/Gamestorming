using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.MapGen;
using Ungilded.Data;

namespace Ungilded.Terrain;

/// <summary>The ground of a board with one more way open, built beside the one that shows (<see cref="TerrainStage.AheadSteps"/>).</summary>
public sealed record AheadView(MapLayout Layout, SkirtResult Skirt, MapView3D View, CutawayMap? Cutaway);

public partial class TerrainStage
{
    private TerrainMeshOptions _options = new();

    /// <summary>Whether a secret door here is a piece of the wall. In the open it is a growth in a gap, and the ground is the same once it is open.</summary>
    public static bool WallsSecrets(string biomeId) => !BackdropThemes.Get(biomeId).WallsAreTrees;

    /// <summary>The secret door on a square of the board, or null.</summary>
    public SecretDoorway? SecretAt(Vector2I square) => _backdrop?.Secrets.Find(door => door.Squares.Contains(square));

    /// <summary>What of the secret doors gets a line once they are found.</summary>
    public IReadOnlyList<GeometryInstance3D> SecretThings() => _backdrop?.Secrets.SelectMany(door => door.Outlined).ToList() ?? new List<GeometryInstance3D>();

    /// <summary>Build the ground of <paramref name="layout"/>, the board that stands with a way in its walls open, without showing it.</summary>
    public IEnumerable<Func<bool>?> AheadSteps(MapLayout layout, string biomeId, Action<AheadView> done)
    {
        MapThemes.TryGet(biomeId, out var theme);
        var backdrop = BackdropThemes.Get(biomeId);
        int wallHeight = WallHeightFor(biomeId);
        var options = _options;
        var skirting = Task.Run(() => SkirtLayout.Build(layout, RoomBackdrops.SkirtFor(backdrop.Skirt, layout.RoomId), wallHeight));
        yield return StagedWork.Until(skirting);
        var skirt = skirting.GetAwaiter().GetResult();
        var ground = GroundSheet.Paints(theme) ? new GroundSheet(skirt.Layout, theme, EffectiveSurfaceGrid.Build(skirt.Layout)) : null;
        yield return null;
        foreach (string _ in ground?.LoadSheets() ?? Array.Empty<string>()) yield return null;
        var board = new TileRect(skirt.Margin, skirt.Margin, layout.Width, layout.Height);
        var cutting = Task.Run(CutWalls(skirt, wallHeight, board, backdrop));
        var shaping = Task.Run(() => TerrainMeshBuilder.Shape(skirt.Layout, theme, options));
        var picking = cutting.ContinueWith(cut => cut.Result == null ? null
            : TerrainMeshBuilder.Shape(cut.Result.PickLayout(skirt.Layout), theme, options).Collision.ToTriangles(), TaskScheduler.Default);
        var painting = Task.Run(() => ground?.Paint());
        yield return StagedWork.Until(Task.WhenAll(shaping, picking, painting));
        painting.GetAwaiter().GetResult();
        var shape = shaping.GetAwaiter().GetResult();
        var view = new MapView3D { Name = MapViewName, GroundCasts = GroundCasts };
        bool built = false;
        try
        {
            foreach (var step in view.BuildSteps(shape, ground, options, picking.GetAwaiter().GetResult() ?? shape.Collision.ToTriangles())) yield return step;
            built = true;
        }
        finally
        {
            // The room is left before its doors are ready.
            if (!built) view.Free();
        }
        done(new AheadView(layout, skirt, view, cutting.GetAwaiter().GetResult()));
    }

    /// <summary>Show ground built ahead in place of the one that shows. What stands on it stays.</summary>
    public void Show(AheadView ahead)
    {
        if (_mapView is { } old)
        {
            RemoveChild(old);
            old.QueueFree();
        }
        _mapView = ahead.View;
        AddChild(_mapView);
        (Layout, Skirt) = (ahead.Layout, ahead.Skirt);
        _skirtHeights = new TerrainHeightMap(ahead.Skirt.Layout, UnitMetres);
    }
}
