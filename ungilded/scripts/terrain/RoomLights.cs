using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using Ungilded.Props;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Terrain;

/// <summary>Light in a room no one keeps: day falling through street grates, and fungus glowing at the foot of the walls.
/// Looks only. The rules read light from the lanterns and spells of a fight, never from here.</summary>
public static class RoomLights
{
    private const string BasePath = "res://assets/sprites/decor/";
    private const string BeamShader = "res://assets/shaders/light_shaft.gdshader";
    private const int SaltFungus = 1511, SaltTuft = 1522;

    private const float ShaftHeight = 7f, ShaftAngle = 15f, ShaftEnergy = 2.4f;
    private const float BeamTop = 0.45f, BeamBottom = 1.15f;
    private const float FungusEnergy = 2.2f, FungusRange = 6f;
    private const int FungusGap = 5, FungusTufts = 4;

    private static readonly Color Day = new(0.74f, 0.86f, 0.92f), Glow = new(0.4f, 0.95f, 0.8f);
    private static readonly PF2eVec[] Sides = { new(1, 0), new(-1, 0), new(0, 1), new(0, -1) };

    /// <summary>The lights of <paramref name="layout"/>, a skirt whose board lies <paramref name="margin"/> tiles in.</summary>
    public static Node3D Build(MapLayout layout, TerrainHeightMap heights, int margin, int shafts, int fungus)
    {
        var root = new Node3D { Name = "RoomLights", Position = new Vector3(-margin, 0f, -margin) };
        var open = new List<PF2eVec>();
        for (int y = margin; y < layout.Height - margin; y++)
            for (int x = margin; x < layout.Width - margin; x++)
                if (IsOpen(layout, x, y)) open.Add(new PF2eVec(x, y));
        if (open.Count == 0) return root;

        var lit = new List<PF2eVec>();
        float width = layout.Width - 2 * margin;
        for (int i = 0; i < shafts; i++)
        {
            float at = margin + (i + 0.5f) / shafts * width;
            var tile = open.OrderByDescending(t => Room(layout, t) - 0.8f * Mathf.Abs(t.x - at)).ThenBy(t => t.y).First();
            lit.Add(tile);
            AddShaft(root, GridSpace.GridToWorld(tile, heights));
        }

        var feet = open.Where(t => layout.GetTile(t.x, t.y) == TileRole.Ground && !layout.Holds(t.x, t.y, SquareFeature.Object) && Wall(layout, t) != null)
            .OrderBy(t => MapHash.Hash01(t.x, t.y, layout.Seed + SaltFungus));
        int grown = 0;
        var models = new SceneryBatch();
        foreach (var tile in feet)
        {
            if (grown == fungus) break;
            if (lit.Any(l => Mathf.Max(Mathf.Abs(l.x - tile.x), Mathf.Abs(l.y - tile.y)) < FungusGap)) continue;
            lit.Add(tile);
            grown++;
            AddFungus(root, models, layout, tile, GridSpace.GridToWorld(tile, heights), Wall(layout, tile)!.Value);
        }
        SceneryGlow.Light(models.Build(root));
        return root;
    }

    private static bool IsOpen(MapLayout layout, int x, int y) => layout.IsInBounds(x, y) && layout.GetTile(x, y) is not (TileRole.Wall or TileRole.Empty);

    /// <summary>Open squares within two of a square.</summary>
    private static int Room(MapLayout layout, PF2eVec t)
    {
        int open = 0;
        for (int dy = -2; dy <= 2; dy++)
            for (int dx = -2; dx <= 2; dx++)
                if (IsOpen(layout, t.x + dx, t.y + dy)) open++;
        return open;
    }

    private static PF2eVec? Wall(MapLayout layout, PF2eVec t)
    {
        foreach (var side in Sides)
            if (layout.IsInBounds(t.x + side.x, t.y + side.y) && layout.GetTile(t.x + side.x, t.y + side.y) == TileRole.Wall) return side;
        return null;
    }

    private static void AddShaft(Node3D root, Vector3 floor)
    {
        root.AddChild(new SpotLight3D
        {
            Position = floor + Vector3.Up * ShaftHeight,
            RotationDegrees = new Vector3(-90f, 0f, 0f),
            LightColor = Day,
            LightEnergy = ShaftEnergy,
            LightProjector = GD.Load<Texture2D>(BasePath + "rooms/grate_light.png"),
            SpotRange = ShaftHeight * 2f,
            SpotAttenuation = 0f,
            SpotAngle = ShaftAngle,
            ShadowEnabled = true,
        });
        // What the wet floor throws back.
        root.AddChild(new OmniLight3D { Position = floor + Vector3.Up * 1.4f, LightColor = Day, LightEnergy = 0.7f, OmniRange = 5.5f });
        var beam = new ShaderMaterial { Shader = GD.Load<Shader>(BeamShader) };
        beam.SetShaderParameter("beam_color", Day);
        root.AddChild(new MeshInstance3D
        {
            Position = floor + Vector3.Up * ShaftHeight * 0.5f,
            Mesh = new CylinderMesh { TopRadius = BeamTop, BottomRadius = BeamBottom, Height = ShaftHeight, RadialSegments = 24, Rings = 1, CapTop = false, CapBottom = false, Material = beam },
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
        });
    }

    private static void AddFungus(Node3D root, SceneryBatch models, MapLayout layout, PF2eVec tile, Vector3 floor, PF2eVec wall)
    {
        var toWall = new Vector3(wall.x, 0f, wall.y);
        var along = new Vector3(wall.y, 0f, wall.x);
        var foot = floor + toWall * 0.34f;
        root.AddChild(new OmniLight3D { Position = foot - toWall * 0.25f + Vector3.Up * 0.6f, LightColor = Glow, LightEnergy = FungusEnergy, OmniRange = FungusRange });
        const string Tuft = "swamp/glow_shroom.png";
        var model = SceneryCatalog.For(Tuft, authoredRoom: true);
        var tuft = GD.Load<Texture2D>(BasePath + Tuft);
        for (int i = 0; i < FungusTufts; i++)
        {
            float roll = MapHash.Hash01(tile.x + i * 17, tile.y, layout.Seed + SaltTuft);
            float height = 0.26f + 0.2f * roll;
            var at = foot + along * ((i + 0.5f) / FungusTufts - 0.5f) * 0.9f - toWall * 0.22f * roll;
            if (model != null)
            {
                models.Add(model with { Material = SceneryGlow.CaveMaterial }, at, height, roll, roll * 7f % 1f);
                continue;
            }
            var sprite = new Sprite3D { Texture = tuft, PixelSize = height / tuft.GetHeight(), CastShadow = GeometryInstance3D.ShadowCastingSetting.Off, Modulate = new Color(0.7f, 1f, 1f) };
            PixelSprite.Configure(sprite);
            sprite.Billboard = BaseMaterial3D.BillboardModeEnum.FixedY;
            sprite.FlipH = roll < 0.5f;
            sprite.Position = at + Vector3.Up * (height * 0.5f - 0.02f);
            root.AddChild(sprite);
        }
        var spores = GD.Load<Texture2D>(BasePath + "rooms/glow_spores.png");
        var patch = new Sprite3D { Texture = spores, PixelSize = 0.95f / spores.GetHeight(), CastShadow = GeometryInstance3D.ShadowCastingSetting.Off };
        PixelSprite.Configure(patch);
        patch.Axis = Vector3.Axis.Y;
        patch.Position = floor + Vector3.Up * 0.025f;
        root.AddChild(patch);
    }
}
