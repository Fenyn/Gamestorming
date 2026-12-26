using System;
using System.Collections.Generic;
using Godot;

namespace Ungilded.Terrain;

/// <summary>The wooded hills past the made land of a walked map (<see cref="FieldSkirt"/>). They meet its rim and rise from
/// it, so no view ends in a flat plane. In the skirt's tiles.</summary>
public sealed class FarHills
{
    /// <summary>Metres past the rim of each ring of corners. The first is a hem that hangs inside the rim, so no gap shows
    /// where the made ground or its water ends.</summary>
    private static readonly float[] Rings = { -0.5f, 0f, 1.5f, 3f, 5f, 7f, 9f, 12f, 15f, 18f, 22f, 26f, 32f, 42f, 60f, 90f };
    private const float HemDrop = 1.5f;

    /// <summary>How much darker the grass is in places, and how wide a patch is.</summary>
    private const float Patchy = 0.35f, PatchMetres = 3.5f;

    /// <summary>Metres the hills stand over the rim's mean height, how much they swell, and how long a swell is.</summary>
    private const float Rise = 3f, Swell = 5f, SwellMetres = 19f;

    /// <summary>Metres over which they climb to that.</summary>
    private const float Slope = 24f;

    /// <summary>Trees stand this far past the rim, on this share of the square metres.</summary>
    private const int WoodedMetres = 26;
    private const float TreeShare = 0.13f;

    private const int SwellSalt = 0x2E77, TreeSalt = 0x4A09;

    private readonly TerrainHeightMap _heights;
    private readonly int _w, _h, _seed;
    private readonly float _mean;

    public FarHills(SkirtResult skirt, TerrainHeightMap heights)
    {
        (_w, _h, _seed, _heights) = (skirt.Layout.Width, skirt.Layout.Height, skirt.Layout.Seed, heights);
        float sum = 0f;
        for (int i = 0; i < Round; i++) sum += Rim(i).Y;
        _mean = sum / Round;
    }

    private int Round => 2 * (_w + _h);

    /// <summary>A corner on the rim, the <paramref name="i"/>th round.</summary>
    private Vector3 Rim(int i)
    {
        i %= Round;
        var (x, y) = i < _w ? (i, 0) : i < _w + _h ? (_w, i - _w) : i < 2 * _w + _h ? (2 * _w + _h - i, _h) : (0, Round - i);
        return new Vector3(x, RimHeight(x, y), y);
    }

    private float RimHeight(float x, float z)
    {
        int tx = Math.Clamp((int)x, 0, _w - 1), ty = Math.Clamp((int)z, 0, _h - 1);
        return _heights.SampleY(new PF2e.Vector2Int(tx, ty), Math.Clamp(x - tx, 0f, 1f), Math.Clamp(z - ty, 0f, 1f));
    }

    private float HeightAt(float x, float z)
    {
        float rx = Math.Clamp(x, 0f, _w), rz = Math.Clamp(z, 0f, _h);
        float past = new Vector2(x - rx, z - rz).Length();
        float hill = _mean + Rise + Swell * SkirtRelief.Noise(x / SwellMetres, z / SwellMetres, _seed + SwellSalt);
        return Mathf.Lerp(RimHeight(rx, rz), hill, SkirtRelief.Smooth(past / Slope));
    }

    /// <summary>The ground of the hills.</summary>
    public MeshInstance3D Build(Material skin, int margin)
    {
        var buffer = new MeshBuffer(withUv: false);
        foreach (float metres in Rings)
            for (int i = 0; i <= Round; i++)
            {
                var at = Out(i, metres);
                buffer.Add(at, Normal(at), Colour(at));
            }
        for (int ring = 0; ring + 1 < Rings.Length; ring++)
            for (int i = 0; i < Round; i++)
            {
                int inner = ring * (Round + 1) + i, outer = inner + Round + 1;
                buffer.AddIndices(outer, outer + 1, inner);
                buffer.AddIndices(outer + 1, inner + 1, inner);
            }
        return new MeshInstance3D
        {
            Name = "FarHills", Mesh = buffer.ToArrayMesh("far_hills", skin), Position = new Vector3(-margin, 0f, -margin),
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
        };

        Vector3 Out(int i, float metres)
        {
            var at = Rim(i);
            float x = at.X * (_w + 2f * metres) / _w - metres, z = at.Z * (_h + 2f * metres) / _h - metres;
            return new Vector3(x, HeightAt(x, z) - (metres < 0f ? HemDrop : 0f), z);
        }

        Color Colour(Vector3 at) => Colors.White.Darkened(Patchy * SkirtRelief.Noise(at.X / PatchMetres, at.Z / PatchMetres, _seed));

        Vector3 Normal(Vector3 at) => new Vector3(HeightAt(at.X - 1f, at.Z) - HeightAt(at.X + 1f, at.Z), 2f, HeightAt(at.X, at.Z - 1f) - HeightAt(at.X, at.Z + 1f)).Normalized();
    }

    /// <summary>The foot of each tree on the hills, with a roll for its kind.</summary>
    public IEnumerable<(Vector3 Foot, float Roll)> Trees()
    {
        for (int z = -WoodedMetres; z < _h + WoodedMetres; z++)
            for (int x = -WoodedMetres; x < _w + WoodedMetres; x++)
            {
                if (x >= 0 && z >= 0 && x < _w && z < _h || MapHash.Hash01(x, z, _seed + TreeSalt) >= TreeShare) continue;
                yield return (new Vector3(x + 0.5f, HeightAt(x + 0.5f, z + 0.5f), z + 0.5f), MapHash.Hash01(z, x, _seed + TreeSalt + 1));
            }
    }
}
