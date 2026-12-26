using System.Collections.Generic;
using Godot;
using PF2e.MapGen;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Terrain;

/// <summary>A bridge of felled trunks, one to a row of planks, their ends resting on both banks. Looks only.</summary>
public static class LogBridge
{
    private const string Skin = "res://assets/textures/terrain/snow/log.png";
    private const int LogsPerRow = 1, Stubs = 4, SaltEnd = 1711, SaltSize = 1722, SaltStub = 1733;
    private const float Proud = 0.1f, Rest = 0.6f, StubRadius = 0.09f, StubLength = 0.32f;

    /// <summary>The logs of <paramref name="layout"/>, a skirt whose board lies <paramref name="margin"/> tiles in.</summary>
    public static Node3D Build(MapLayout layout, TerrainHeightMap heights, int margin)
    {
        var root = new Node3D { Name = "LogBridge", Position = new Vector3(-margin, 0f, -margin) };
        var bark = new StandardMaterial3D { AlbedoTexture = GD.Load<Texture2D>(Skin), Roughness = 1f, TextureFilter = BaseMaterial3D.TextureFilterEnum.Nearest };
        for (int y = margin; y < layout.Height - margin; y++)
        {
            var planks = new List<int>();
            for (int x = margin; x < layout.Width - margin; x++)
                if (layout.GetTile(x, y) == TileRole.Bridge) planks.Add(x);
            if (planks.Count == 0) continue;
            float top = GridSpace.GridToWorld(new PF2eVec(planks[0], y), heights).Y + Proud;
            for (int i = 0; i < LogsPerRow; i++)
            {
                float Roll(int salt) => MapHash.Hash01(y * LogsPerRow + i, 3, layout.Seed + salt);
                float radius = 0.5f / LogsPerRow * (1f + 0.12f * Roll(SaltSize));
                float from = planks[0] - Rest - 0.7f * Roll(SaltEnd), to = planks[^1] + 1 + Rest + 0.7f * Roll(SaltEnd + 1);
                float z = y + (i + 0.5f) / LogsPerRow;
                // The log's own +x, where its strip of snow lies, turns up. Its length runs along the board's x.
                var turn = new Basis(Vector3.Up, y % 2 == 0 ? Vector3.Right : Vector3.Left, y % 2 == 0 ? Vector3.Forward : Vector3.Back);
                root.AddChild(new MeshInstance3D
                {
                    Mesh = new CylinderMesh { TopRadius = radius, BottomRadius = radius * 1.08f, Height = to - from, RadialSegments = 14, Rings = 1, Material = bark },
                    Transform = new Transform3D(turn, new Vector3((from + to) * 0.5f, top - radius, z)),
                });
                // Where the branches were cut off, out to both sides.
                for (int s = 0; s < Stubs; s++)
                {
                    float side = s % 2 == 0 ? 1f : -1f, at = Mathf.Lerp(from + 1f, to - 1f, (s + Roll(SaltStub + s)) / Stubs);
                    var outward = new Vector3(0.25f, 0.55f, side).Normalized();
                    root.AddChild(new MeshInstance3D
                    {
                        Mesh = new CylinderMesh { TopRadius = StubRadius * 0.8f, BottomRadius = StubRadius, Height = StubLength, RadialSegments = 8, Rings = 1, Material = bark },
                        Transform = new Transform3D(new Basis(new Quaternion(Vector3.Up, outward)), new Vector3(at, top - radius, z) + outward * (radius + StubLength * 0.3f)),
                    });
                }
            }
        }
        return root;
    }
}
