using System;
using System.Collections.Generic;
using Godot;
using PF2e.Grid;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Fx;

/// <summary>One lasting aura on the board: a skin over the squares it covers, and motes that rise from them.
/// Fades in when it starts and frees itself once it has faded out.</summary>
public partial class AuraField : Node3D
{
    /// <summary>The two ways to cut a square into triangles, by the diagonal they share.</summary>
    private static readonly (float U, float V)[] Rising = { (0, 0), (1, 0), (1, 1), (0, 0), (1, 1), (0, 1) };
    private static readonly (float U, float V)[] Falling = { (0, 0), (1, 0), (0, 1), (1, 0), (1, 1), (0, 1) };

    [Export] public MeshInstance3D Ground { get; set; } = null!;
    [Export] public GpuParticles3D Motes { get; set; } = null!;
    [Export] public AuraGrowth Growth { get; set; } = null!;
    [Export] public float FadeSeconds { get; set; } = 0.5f;
    /// <summary>Height over the floor, below the move and target markers.</summary>
    [Export] public float Lift { get; set; } = 0.012f;
    /// <summary>Places a mote can start from in each square.</summary>
    [Export] public int SpotsPerSquare { get; set; } = 4;

    private ShaderMaterial _ground = null!;
    private AuraLook _look = null!;
    private float _strength;
    private bool _ending;

    /// <summary>Squares it covers. Dev spikes read it.</summary>
    public IReadOnlyCollection<PF2eVec> Tiles { get; private set; } = Array.Empty<PF2eVec>();

    public void Begin(AuraLook look)
    {
        _look = look;
        _ground = (ShaderMaterial)Ground.MaterialOverride.Duplicate();
        Ground.MaterialOverride = _ground;
        _ground.SetShaderParameter("tint", look.Tint);
        _ground.SetShaderParameter("rim", look.Rim);
        _ground.SetShaderParameter("motion", (int)look.Motion);
        _ground.SetShaderParameter("fill", look.Fill);
        _ground.SetShaderParameter("rim_strength", look.RimStrength);
        _ground.SetShaderParameter("speed", look.Speed);
        var mote = (ShaderMaterial)Motes.MaterialOverride.Duplicate();
        mote.SetShaderParameter("tint", look.Rim);
        Motes.MaterialOverride = mote;
        // Disposed here for the reason given in ChannelMist.
        using var process = (ParticleProcessMaterial)Motes.ProcessMaterial.Duplicate();
        process.InitialVelocityMin = look.MoteRise * 0.6f;
        process.InitialVelocityMax = look.MoteRise * 1.3f;
        process.ScaleMin = look.MoteSize * 0.6f;
        process.ScaleMax = look.MoteSize * 1.4f;
        Motes.ProcessMaterial = process;
        Growth.Begin(look);
        Show(0);
    }

    /// <param name="reach">Squares from the nearest source to a point, for the rings.</param>
    /// <param name="inside">Whether the aura reaches a square, on the board or off it.</param>
    public void Cover(IReadOnlyCollection<PF2eVec> tiles, TerrainHeightMap height, Func<float, float, float> reach, Func<PF2eVec, bool> inside)
    {
        Tiles = tiles;
        Visible = tiles.Count > 0;
        Growth.Cover(tiles, height, reach);
        if (tiles.Count == 0) return;
        var skin = new SurfaceTool();
        skin.Begin(Mesh.PrimitiveType.Triangles);
        var spots = Image.CreateEmpty(tiles.Count * SpotsPerSquare, 1, false, Image.Format.Rgbf);
        var random = new RandomNumberGenerator { Seed = 5 };
        int spot = 0;
        foreach (var tile in tiles)
        {
            var corners = height.Corners(tile);
            float Y(float u, float v) => corners.SampleSurfaceHeight(u, v) * height.HeightScale;
            // Which of its sides, east west north south, the aura ends at.
            float Ends(int dx, int dy) => inside(new PF2eVec(tile.x + dx, tile.y + dy)) ? 0 : 1;
            var sides = new Color(Ends(1, 0), Ends(-1, 0), Ends(0, 1), Ends(0, -1));
            void Corner(float u, float v)
            {
                skin.SetColor(sides);
                skin.SetUV(new Vector2(u, v));
                skin.SetUV2(new Vector2(reach(tile.x + u, tile.y + v), 0));
                skin.SetNormal(Vector3.Up);
                skin.AddVertex(new Vector3(tile.x + u, Y(u, v) + Lift, tile.y + v));
            }
            // The floor's own diagonal (SurfacePatch), so the skin never cuts through a slope.
            bool rising = Mathf.Abs(corners.SW - corners.NE) <= Mathf.Abs(corners.SE - corners.NW);
            foreach (var (u, v) in rising ? Rising : Falling) Corner(u, v);
            for (int i = 0; i < SpotsPerSquare; i++)
            {
                float u = random.RandfRange(0.1f, 0.9f), v = random.RandfRange(0.1f, 0.9f);
                spots.SetPixel(spot++, 0, new Color(tile.x + u, Y(u, v) + 0.05f, tile.y + v));
            }
        }
        Ground.Mesh = skin.Commit();
        using var process = (ParticleProcessMaterial)Motes.ProcessMaterial;
        process.EmissionPointTexture = ImageTexture.CreateFromImage(spots);
        process.EmissionPointCount = spot;
        Motes.AmountRatio = Mathf.Clamp(tiles.Count * _look.MotesPerSquare / Motes.Amount, 0, 1);
    }

    public void End()
    {
        _ending = true;
        Growth.Sink();
        Motes.Emitting = false;
    }

    /// <summary>The aura is back before it had faded.</summary>
    public void Resume()
    {
        _ending = false;
        Motes.Emitting = true;
    }

    public override void _Process(double delta)
    {
        float next = Mathf.MoveToward(_strength, _ending ? 0 : 1, (float)delta / FadeSeconds);
        if (!Mathf.IsEqualApprox(next, _strength)) Show(next);
        if (_ending && _strength <= 0) QueueFree();
    }

    private void Show(float strength)
    {
        _strength = strength;
        _ground.SetShaderParameter("strength", strength);
        Motes.Transparency = 1 - strength;
    }
}
