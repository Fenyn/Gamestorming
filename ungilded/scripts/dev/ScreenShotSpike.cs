using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Autoload;
using Ungilded.Terrain;
using Ungilded.World;

namespace Ungilded.Dev;

/// <summary>
/// Instances each field screen in turn and checks it built a terrain view and has an exit. Rendered,
/// it saves each screen from the combat rig's opening framing (<c>screen_&lt;id&gt;_default.png</c>)
/// and from a low view off the south-west (<c>screen_&lt;id&gt;_low.png</c>). The camera orbits the
/// board centre the way <c>OrbitCameraRig.FrameBoard</c> places it, at the rig's framing distance
/// for the longer side without the planning cap, so the whole layout fits. Each screen is freed
/// before the next, so no look or cutaway shader global carries over.
/// </summary>
public partial class ScreenShotSpike : SpikeBase
{
    [Export] public PackedScene[] Screens { get; set; } = System.Array.Empty<PackedScene>();
    [Export] public string ShotDirectory { get; set; } = "";
    [Export] public Vector2I ShotSize { get; set; } = new(1600, 900);
    [Export] public float SettleSeconds { get; set; } = 2f;

    /// <summary>Opening yaw and pitch of the combat rig, degrees (combat.tscn).</summary>
    [Export] public Vector2 DefaultOrbit { get; set; } = new(45f, 35f);

    /// <summary>Low view: yaw and pitch, degrees. Yaw 315 puts the camera south-west of the board.</summary>
    [Export] public Vector2 LowOrbit { get; set; } = new(315f, 30f);

    /// <summary>Camera distance per tile of the longer side (combat.tscn FramingDistancePerTile).</summary>
    [Export] public float FramingDistancePerTile { get; set; } = 2.4f;

    /// <summary>Nearest framing distance, metres (combat.tscn ZoomMin).</summary>
    [Export] public float ZoomMin { get; set; } = 12f;

    /// <summary>Vertical field of view, degrees (combat.tscn camera).</summary>
    [Export] public float Fov { get; set; } = 22f;

    [Export] public float Far { get; set; } = 200f;

    /// <summary>Wall tops this many tiles from open floor count as deep rock, and their mean luma in
    /// the default view (sRGB, 0..1) must stay under the limit.</summary>
    [Export] public float MassCheckTiles { get; set; } = 3f;
    [Export] public float MassMaxLuma { get; set; } = 0.03f;

    /// <summary>Screens with a climb exit, each of which must show a ladder or stair prop.</summary>
    [Export] public string[] ClimbScreens { get; set; } = System.Array.Empty<string>();

    protected override async Task RunSpikeAsync(DataManager data)
    {
        Check($"screens are assigned ({Screens.Length})", Screens.Length > 0);
        if (!Headless) GetWindow().SetFlag(Window.Flags.NoFocus, true);

        Camera3D? camera = null;
        if (!Headless)
        {
            // Own attributes switch off the sewer look's depth of field, as the cutscene camera
            // does: it is tuned for the 16-24 m tactical camera and blurs a whole-screen framing.
            camera = new Camera3D { Fov = Fov, Far = Far, Attributes = new CameraAttributesPractical() };
            AddChild(camera);
            camera.MakeCurrent();
        }

        foreach (var scene in Screens)
            await Shoot(scene, camera);
    }

    private async Task Shoot(PackedScene scene, Camera3D? camera)
    {
        var screen = scene.Instantiate<ScreenScene>();
        AddChild(screen);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);

        string id = screen.ScreenId;
        var stage = screen.Stage;
        var def = screen.Definition;
        Check($"{id} built a terrain view", stage?.GetChildren().OfType<MapView3D>().Any() == true);
        Check($"{id} has an exit ({def?.Exits.Count ?? 0})", def?.Exits.Count > 0);
        if (def is { Torches.Count: > 0 })
        {
            int lights = stage?.Look?.Dressing?.TorchLights.Count ?? 0;
            Check($"{id} hangs its {def.Torches.Count} authored torches ({lights} torch lights)", lights == def.Torches.Count);
        }
        CheckInteractables(id, stage);

        if (camera != null && stage != null && def != null)
        {
            var pivot = GridSpace.BoardCenter(def.Width, def.Height, stage.HeightMap) + stage.Position;
            float distance = Mathf.Max(ZoomMin, Mathf.Max(def.Width, def.Height) * FramingDistancePerTile);
            await Capture(camera, pivot, distance, DefaultOrbit, $"screen_{id}_default.png");
            CheckMassDark(id, stage, camera);
            await Capture(camera, pivot, distance, LowOrbit, $"screen_{id}_low.png");
        }

        RemoveChild(screen);
        screen.QueueFree();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    /// <summary>The rock between rooms recedes: the mean luma of the wall tops at least
    /// <see cref="MassCheckTiles"/> tiles from any open floor, sampled at their centres in the
    /// default view, stays under <see cref="MassMaxLuma"/>.</summary>
    private void CheckMassDark(string id, TerrainStage stage, Camera3D camera)
    {
        if (stage.Skirt is not { } skirt || stage.HeightMap is not { } heights) return;
        var layout = skirt.Layout;
        var depth = WallMass.Corners(layout);
        using var image = GetViewport().GetTexture().GetImage();
        var size = image.GetSize();
        float sum = 0f;
        int count = 0;
        for (int y = 0; y < layout.Height; y++)
            for (int x = 0; x < layout.Width; x++)
            {
                if (layout.GetTile(x, y) != PF2e.MapGen.TileRole.Wall) continue;
                float least = Mathf.Min(Mathf.Min(depth[y * (layout.Width + 1) + x], depth[y * (layout.Width + 1) + x + 1]),
                    Mathf.Min(depth[(y + 1) * (layout.Width + 1) + x], depth[(y + 1) * (layout.Width + 1) + x + 1]));
                if (least < MassCheckTiles || least == float.MaxValue) continue;
                float top = layout.GetCornerHeights(x, y).MaxHeight * heights.HeightScale;
                var world = stage.GlobalPosition + new Vector3(x - skirt.Margin + 0.5f, top, y - skirt.Margin + 0.5f);
                if (camera.IsPositionBehind(world)) continue;
                var at = camera.UnprojectPosition(world);
                var pixel = new Vector2I((int)at.X, (int)at.Y);
                if (pixel.X < 0 || pixel.Y < 0 || pixel.X >= size.X || pixel.Y >= size.Y) continue;
                var c = image.GetPixelv(pixel);
                sum += 0.299f * c.R + 0.587f * c.G + 0.114f * c.B;
                count++;
            }
        float mean = count > 0 ? sum / count : 0f;
        Check($"{id} rock {MassCheckTiles}+ tiles from floor is dark (mean luma {mean:0.000} over {count} tiles, under {MassMaxLuma})",
            mean < MassMaxLuma);
    }

    /// <summary>Every climb and authored prop the dressing was given produced a prop node, and a
    /// climb screen has at least one ladder or stair prop.</summary>
    private void CheckInteractables(string id, TerrainStage? stage)
    {
        if (stage?.Look?.Dressing is not Ungilded.Props.SewerDressing dressing) return;
        var placed = dressing.Interactables;
        foreach (var site in placed)
            GD.Print($"  [prop] {id} {site.What} at ({site.Tile.X}, {site.Tile.Y}): {site.Node.GetChildCount()} nodes, "
                + $"{site.Node.FindChildren("*", nameof(MeshInstance3D), true, false).Count} meshes");
        var empty = placed.Where(p => p.Node.GetChildCount() == 0).Select(p => $"{p.What} ({p.Tile.X}, {p.Tile.Y})").ToList();
        Check($"{id} gives every climb and prop line a prop node ({placed.Count - empty.Count} of {dressing.InteractablesGiven})"
            + (empty.Count > 0 ? $": none for {string.Join(", ", empty)}" : ""),
            empty.Count == 0 && placed.Count == dressing.InteractablesGiven);
        var flat = placed.Where(p => p.What is "ladder" or "hatch" or "stairs" or "chest" or "sluice"
                && p.Node.FindChildren("*", nameof(MeshInstance3D), true, false).Count == 0)
            .Select(p => $"{p.What} ({p.Tile.X}, {p.Tile.Y})").ToList();
        Check($"{id} draws its ladders, hatches, stairs, chests and sluices as models"
            + (flat.Count > 0 ? $": no mesh for {string.Join(", ", flat)}" : ""), flat.Count == 0);
        if (ClimbScreens.Contains(id))
            Check($"{id} shows a ladder, hatch or stairs at its climb exit",
                placed.Any(p => p.What is "ladder" or "hatch" or "stairs" && p.Node.GetChildCount() > 0));
    }

    private async Task Capture(Camera3D camera, Vector3 pivot, float distance, Vector2 orbit, string file)
    {
        Pose(camera, pivot, distance, orbit);
        await WaitSeconds(SettleSeconds);
        Check($"{file} saved", SaveViewportCapture(ShotDirectory.PathJoin(file), ShotSize) == Error.Ok);
    }

    /// <summary>The rig's orbit pose: yaw about +Y from +Z, pitch above the floor, looking at the pivot.</summary>
    private static void Pose(Camera3D camera, Vector3 pivot, float distance, Vector2 orbit)
    {
        float yaw = Mathf.DegToRad(orbit.X), pitch = Mathf.DegToRad(orbit.Y);
        float horizontal = distance * Mathf.Cos(pitch);
        camera.Position = pivot + new Vector3(horizontal * Mathf.Sin(yaw), distance * Mathf.Sin(pitch), horizontal * Mathf.Cos(yaw));
        camera.LookAt(pivot, Vector3.Up);
    }
}
