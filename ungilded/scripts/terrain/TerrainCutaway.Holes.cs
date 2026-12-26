using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Terrain;

/// <summary>The round holes of the open room: a pillar or a free-standing block stands whole but for a dithered hole
/// round the line from the camera to the chest of each figure behind it.</summary>
public partial class TerrainCutaway
{
    /// <summary>Seconds a hole takes to grow, and to close.</summary>
    [Export] public float HoleSeconds { get; set; } = 0.28f;

    /// <summary>Metres above a figure's feet a hole is centred on.</summary>
    [Export] public float ChestHeight { get; set; } = 0.8f;

    // The holes of cutaway.gdshaderinc; keep the two in step.
    private const float HoleRadius = 1.75f, HoleFeather = 0.55f, HoleGap = 0.45f;
    private const int MostHoles = 8;

    /// <summary>Metres between two looks along the line from a figure to the camera.</summary>
    private const float HoleStep = 0.1f;

    /// <summary>By figure, in <see cref="SetFigures"/> order: the chest, and how far its hole is open.</summary>
    private readonly Dictionary<int, (Vector3 Chest, float Open)> _holes = new();

    /// <summary>Where each figure stood the frame before, and the most metres a hole looks ahead of one that walks.</summary>
    private readonly List<Vector3> _stood = new();
    private const float MostAhead = 1.5f;
    private Image? _holesImage;
    private ImageTexture? _holesTexture;

    private void StepHoles(float delta)
    {
        if (GetViewport()?.GetCamera3D() is not { } camera) return;
        var eye = camera.GlobalPosition;
        for (int i = 0; i < _figures.Count; i++)
        {
            // A figure that walks behind a pillar finds the hole open: look where it is once a hole has grown.
            var ahead = i < _stood.Count && delta > 0f ? (_figures[i] - _stood[i]) * (HoleSeconds / delta) : Vector3.Zero;
            bool hidden = HasPillars && (BehindPillar(_figures[i], eye) || BehindPillar(_figures[i] + ahead.LimitLength(MostAhead), eye));
            if (_holes.TryGetValue(i, out var hole)) _holes[i] = (_figures[i] + Vector3.Up * ChestHeight, Step(hole.Open, hidden));
            else if (hidden && _holes.Count < MostHoles) _holes[i] = (_figures[i] + Vector3.Up * ChestHeight, Step(0f, true));
        }
        foreach (int gone in _holes.Keys.Where(i => i >= _figures.Count).ToList())
            _holes[gone] = (_holes[gone].Chest, Step(_holes[gone].Open, false));
        foreach (int shut in _holes.Where(h => h.Value.Open <= 0f).Select(h => h.Key).ToList()) _holes.Remove(shut);
        WriteHoles();
        _stood.Clear();
        _stood.AddRange(_figures);

        float Step(float open, bool on) => Mathf.MoveToward(open, on ? 1f : 0f, delta / Mathf.Max(0.001f, HoleSeconds));
    }

    private void WriteHoles()
    {
        if (_holes.Count > 0)
        {
            if (_holesTexture == null)
            {
                _holesImage = Image.CreateEmpty(MostHoles, 1, false, Image.Format.Rgbaf);
                _holesTexture = ImageTexture.CreateFromImage(_holesImage);
                RenderingServer.GlobalShaderParameterSet(HolesGlobal, _holesTexture);
            }
            int at = 0;
            foreach (var (chest, open) in _holes.Values) _holesImage!.SetPixel(at++, 0, new Color(chest.X, chest.Y, chest.Z, Mathf.SmoothStep(0f, 1f, open)));
            _holesTexture.Update(_holesImage);
        }
        if (State.Z != _holes.Count) WriteState(State with { Z = _holes.Count });
    }

    private CutawayMap? _pillarsOf;
    private bool _hasPillars;

    /// <summary>Whether the map has a pillar or a free-standing block at all.</summary>
    private bool HasPillars
    {
        get
        {
            if (_pillarsOf == _map || _map == null) return _hasPillars;
            _pillarsOf = _map;
            _hasPillars = Enumerable.Range(0, _map.Width * _map.Height).Any(i => _map.IsPillar(i % _map.Width, i / _map.Width));
            return _hasPillars;
        }
    }

    /// <summary>A pillar covers the feet, the shins, the waist, the head or a shoulder of a figure.</summary>
    private bool BehindPillar(Vector3 feet, Vector3 eye)
    {
        var toEye = (eye - feet) with { Y = 0f };
        var side = toEye.LengthSquared() > Mathf.Epsilon ? toEye.Normalized().Cross(Vector3.Up) * FigureHalfWidth : Vector3.Zero;
        return PillarBetween(feet + Vector3.Up * 0.05f, eye) || FigureHeights.Any(height => PillarBetween(feet + Vector3.Up * height, eye))
            || PillarBetween(feet + Vector3.Up * ChestHeight + side, eye) || PillarBetween(feet + Vector3.Up * ChestHeight - side, eye);
    }

    private bool PillarBetween(Vector3 from, Vector3 eye)
    {
        var ray = (eye - from).Normalized();
        var at = ToLayout(from) + ray * HoleGap;
        for (float gone = HoleGap; gone < RevealReach; gone += HoleStep, at += ray * HoleStep)
        {
            int x = Mathf.FloorToInt(at.X), y = Mathf.FloorToInt(at.Z);
            if (x < 0 || y < 0 || x >= _map!.Width || y >= _map.Height) return false;
            if (_kind[y * _map.Width + x] == PillarKind && at.Y < _map.WallTop(x, y) * _heightScale && at.Y > _stub[y * _map.Width + x]) return true;
        }
        return false;
    }

    /// <summary>How far <paramref name="world"/> on a pillar lies inside a hole, 0 to 1, as the shader has it.</summary>
    private float HoleAt(Vector3 world, Vector3 eye)
    {
        float most = 0f;
        foreach (var (chest, open) in _holes.Values)
        {
            float far = chest.DistanceTo(eye);
            var axis = (chest - eye) / far;
            float along = (world - eye).Dot(axis);
            if (along > far - HoleGap) continue;
            float radius = HoleRadius * Mathf.SmoothStep(0f, 1f, open);
            most = Mathf.Max(most, 1f - Mathf.SmoothStep(radius - HoleFeather, radius, (world - eye - axis * along).Length()));
        }
        return most;
    }
}
