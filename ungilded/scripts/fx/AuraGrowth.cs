using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Grid;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Fx;

/// <summary>What an aura raises from the floor of its squares: spikes, rocks, roots. Each piece comes up when the aura
/// reaches its square and sinks when the aura has left it.</summary>
public partial class AuraGrowth : Node3D
{
    [Export] public float RiseSeconds { get; set; } = 0.35f;
    /// <summary>How far a piece stands from the middle of its square, where a creature's feet are.</summary>
    [Export] public Vector2 FromMiddle { get; set; } = new(0.3f, 0.43f);
    [Export] public Vector2 Sizes { get; set; } = new(0.75f, 1.2f);
    /// <summary>Squares nearer than this to the source's middle are its own, and stay clear.</summary>
    [Export] public float OwnSpace { get; set; } = 0.8f;

    private sealed class Piece
    {
        public PF2eVec Tile;
        public int Kind;
        public Transform3D At;
        public float Up;
        public bool Wanted;
    }

    private readonly List<Piece> _pieces = new();
    private MultiMesh[] _kinds = Array.Empty<MultiMesh>();
    private float _perSquare;
    private bool _moving;

    /// <summary>Pieces standing or on their way up. Dev spikes read it.</summary>
    public int Standing => _pieces.Count(piece => piece.Wanted);

    public void Begin(AuraLook look)
    {
        _perSquare = look.GrowthPerSquare;
        _kinds = look.Growth.Select(mesh => new MultiMesh { TransformFormat = MultiMesh.TransformFormatEnum.Transform3D, Mesh = mesh }).ToArray();
        foreach (var kind in _kinds) AddChild(new MultiMeshInstance3D { Multimesh = kind });
    }

    public void Cover(IReadOnlyCollection<PF2eVec> tiles, TerrainHeightMap height, Func<float, float, float> reach)
    {
        if (_kinds.Length == 0) return;
        var wanted = tiles.Where(tile => reach(tile.x + 0.5f, tile.y + 0.5f) > OwnSpace).ToHashSet();
        foreach (var piece in _pieces) piece.Wanted = wanted.Contains(piece.Tile);
        wanted.ExceptWith(_pieces.Select(piece => piece.Tile));
        foreach (var tile in wanted) Plant(tile, height);
        _moving = true;
    }

    private void Plant(PF2eVec tile, TerrainHeightMap height)
    {
        // The same square always grows the same pieces.
        var random = new RandomNumberGenerator { Seed = (uint)((tile.x * 73856093) ^ (tile.y * 19349663)) };
        var corners = height.Corners(tile);
        float first = random.RandfRange(0, Mathf.Tau);
        // Less than one piece a square leaves some squares empty.
        int count = Mathf.FloorToInt(_perSquare + random.Randf());
        for (int i = 0; i < count; i++)
        {
            float angle = first + Mathf.Tau * i / count + random.RandfRange(-0.4f, 0.4f), far = random.RandfRange(FromMiddle.X, FromMiddle.Y);
            float u = 0.5f + Mathf.Cos(angle) * far, v = 0.5f + Mathf.Sin(angle) * far;
            var turn = Basis.FromEuler(new Vector3(0, random.RandfRange(0, Mathf.Tau), 0)).Scaled(Vector3.One * random.RandfRange(Sizes.X, Sizes.Y));
            _pieces.Add(new Piece { Tile = tile, Kind = random.RandiRange(0, _kinds.Length - 1), Wanted = true, Up = -random.RandfRange(0, 0.6f),
                At = new Transform3D(turn, new Vector3(tile.x + u, corners.SampleSurfaceHeight(u, v) * height.HeightScale, tile.y + v)) });
        }
    }

    public void Sink()
    {
        foreach (var piece in _pieces) piece.Wanted = false;
        _moving = true;
    }

    public override void _Process(double delta)
    {
        if (!_moving) return;
        _moving = false;
        foreach (var piece in _pieces)
        {
            float to = piece.Wanted ? 1 : 0;
            if (Mathf.IsEqualApprox(piece.Up, to)) continue;
            piece.Up = Mathf.MoveToward(piece.Up, to, (float)delta / RiseSeconds);
            _moving = true;
        }
        _pieces.RemoveAll(piece => !piece.Wanted && piece.Up <= 0);
        for (int kind = 0; kind < _kinds.Length; kind++)
        {
            var shown = _pieces.Where(piece => piece.Kind == kind && piece.Up > 0).ToList();
            _kinds[kind].InstanceCount = shown.Count;
            for (int i = 0; i < shown.Count; i++)
                _kinds[kind].SetInstanceTransform(i, shown[i].At.ScaledLocal(new Vector3(1, Overshoot(shown[i].Up), 1)));
        }
    }

    /// <summary>A piece comes up a little too far and settles.</summary>
    private static float Overshoot(float t) => t >= 1 ? 1 : Mathf.Max(0.02f, Mathf.Sin(t * Mathf.Pi * 0.62f) / Mathf.Sin(Mathf.Pi * 0.62f));
}
