using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Terrain;

namespace Ungilded.World;

/// <summary>The maps a <see cref="FieldSegment"/> under the open sky shows past the ends of its roads.</summary>
public partial class FieldDressing
{
    /// <summary>Maps that keep the plain halo round them, by screen id.</summary>
    [Export] public Godot.Collections.Array<string> PlainEdges { get; set; } = new();

    /// <summary>The maps this floor's roads lead to, in the merged layout's tiles; null for a floor with a plain halo.</summary>
    internal List<NeighbourMap>? Neighbours(WorldPlan world)
    {
        if (MadeRooms != null || !OpenAir.Is(_floor.Biome()) || _floor.Plan.Screens.Keys.Any(PlainEdges.Contains)) return null;
        var maps = new List<NeighbourMap>();
        foreach (var link in _floor.Plan.Links.Where(l => l.Kind == SegmentLinkKind.Climb))
        {
            var def = _floor.Plan.Screens[link.FromScreen];
            var exit = def.Exits.First(e => e.Id == link.FromExit);
            if (SegmentLayout.EdgeStep(def, exit.Tile) is not { } step) continue;
            var there = world.PlanOf(link.ToScreen);
            var theirs = there.Merged(there.ExitTile(link.ToScreen, link.ToExit));
            var ours = _floor.Plan.Merged(_floor.Plan.Global(link.FromScreen, exit.Tile));
            maps.Add(NeighbourMap.Join(_floor.Plan.Layout, (ours.x, ours.y), (step.x, step.y), there.Layout, (theirs.x, theirs.y)));
        }
        return maps;
    }

    /// <summary>Stand the models of the neighbours' landmarks that the gaps show, without their colliders, scripts and lights.</summary>
    internal void ShowNeighbourLandmarks(WorldPlan world)
    {
        if (Stage.Neighbours is not { } maps) return;
        foreach (var map in maps)
            foreach (var there in world.Floors.Values.Where(f => f.Layout == map.Layout))
                foreach (string id in there.Screens.Keys)
                {
                    var corner = there.Merged(there.Offsets[id]);
                    var place = new Transform3D(Basis.Identity, new Vector3(_floor.Plan.Origin.x + map.X + corner.x, map.Lift * Stage.UnitMetres, _floor.Plan.Origin.y + map.Y + corner.y));
                    foreach (var scene in StandsOn(id))
                    {
                        var source = scene.Instantiate<Node3D>();
                        CopyModels(source, place, map);
                        source.Free();
                    }
                }
    }

    /// <summary>True when any tile under <paramref name="model"/> shows through the gap, on the made land.</summary>
    private bool StandsInGap(Aabb model, NeighbourMap map)
    {
        var (from, to) = (_floor.Plan.Merged(GridSpace.WorldToGrid(model.Position)), _floor.Plan.Merged(GridSpace.WorldToGrid(model.End)));
        for (int y = from.y; y <= to.y; y++)
            for (int x = from.x; x <= to.x; x++)
                if (map.Shows(x, y) && map.From(x, y).Ahead <= Stage.LandMetres) return true;
        return false;
    }

    private void CopyModels(Node3D from, Transform3D parent, NeighbourMap map)
    {
        var at = parent * from.Transform;
        if (!from.Visible) return;
        if (from is MeshInstance3D { Mesh: not null } model)
        {
            if (!StandsInGap(at * model.Mesh.GetAabb(), map)) return;
            var copy = new MeshInstance3D { Mesh = model.Mesh, MaterialOverride = model.MaterialOverride, CastShadow = model.CastShadow };
            _floor.Screens.Values.First().AddChild(copy);
            copy.GlobalTransform = at;
            foreach (var part in model.GetPropertyList().Select(p => p["name"].AsString()).Where(p => p.StartsWith("instance_shader_parameters/")))
                copy.Set(part, model.Get(part));
        }
        foreach (var child in from.GetChildren())
            if (child is Node3D part) CopyModels(part, at, map);
    }
}
