using System;
using System.Collections.Generic;
using Godot;

namespace Ungilded.Terrain;

/// <summary>
/// The state of each tile, down or standing, and what a camera turn does to it. The cut goes
/// straight to the view the turn ends in, and what was down stays down for the first half of the
/// turn, while the camera can still look over it, so a wall changes at most once on a turn.
/// </summary>
public partial class TerrainCutaway
{
    /// <summary>What a standing tile's texel holds: a height nothing reaches (cutaway.gdshaderinc).</summary>
    private const float Standing = 1e6f;

    private bool[] _down = Array.Empty<bool>();

    /// <summary>What each tile's texel holds.</summary>
    private float[] _limits = Array.Empty<float>();

    /// <summary>The tiles that were down when a turn started. Null outside its first half.</summary>
    private bool[]? _kept;
    private float _turnAtStart;

    private void StandAll(CutawayMap map)
    {
        _down = new bool[map.Width * map.Height];
        _limits = new float[_down.Length];
        Array.Fill(_limits, Standing);
        _image = Image.CreateEmpty(map.Width, map.Height, false, Image.Format.Rf);
        _image.Fill(new Color(Standing, 0f, 0f));
        _texture = ImageTexture.CreateFromImage(_image);
        RenderingServer.GlobalShaderParameterSet(MapGlobal, _texture);
    }

    /// <summary>Set every tile's state from the map, the view and the reveals, and draw the ones that changed.</summary>
    private void DrawTiles()
    {
        if (_map == null || _image == null || _texture == null) return;
        bool changed = false;
        for (int i = 0; i < _down.Length; i++)
        {
            int x = i % _map.Width, y = i / _map.Width;
            bool down = _map.IsCutFrom(x, y, _view) || _kept?[i] == true || _revealed.Contains((x, y));
            float limit = down ? _map.StubTop(x, y) * _heightScale : Standing;
            if (_dug.TryGetValue((x, y), out float dug)) (down, limit) = (dug < Standing, dug);
            if (down == _down[i] && limit == _limits[i]) continue;
            _down[i] = down;
            _limits[i] = limit;
            _image.SetPixel(x, y, new Color(limit, 0f, 0f));
            changed = true;
        }
        if (!changed) return;
        _texture.Update(_image);
        foreach (var (node, tiles, keepLights) in _tracked)
            if (IsInstanceValid(node)) SetCut(node, keepLights, Hides(node, tiles));
    }

    private bool AnyDown((int X, int Y)[] tiles)
    {
        foreach (var (x, y) in tiles)
            if (CutsNow(x, y)) return true;
        return false;
    }

    /// <summary>The node <paramref name="camera"/> orbits, and how far it still turns.</summary>
    private static (Node3D? Pivot, float Left) Turn(Camera3D camera)
    {
        for (var node = camera.GetParent(); node != null; node = node.GetParent())
            if (node is ITurningCamera turning) return (node as Node3D, turning.TurnLeft);
        return (null, 0f);
    }

    private static float TurnLeft(Camera3D camera) => Turn(camera).Left;

    private void KeepForTurn()
    {
        _kept = null;
        if (_held || _view < 0 || GetViewport()?.GetCamera3D() is not { } camera) return;
        _turnAtStart = Mathf.Abs(TurnLeft(camera));
        if (_turnAtStart > 0f) _kept = (bool[])_down.Clone();
    }

    /// <summary>Let the kept tiles go once the turn is half done. True on that frame.</summary>
    private bool EndKeep()
    {
        if (_kept == null) return false;
        if (GetViewport()?.GetCamera3D() is { } camera && Mathf.Abs(TurnLeft(camera)) > _turnAtStart * 0.5f) return false;
        _kept = null;
        return true;
    }

    /// <summary>Where the figures are seen from: the camera, and on a turn also the place it turns to.
    /// Passing is true for a camera still on its way.</summary>
    private static IEnumerable<(Vector3 From, bool Passing)> Eyes(Camera3D camera)
    {
        var (pivot, left) = Turn(camera);
        yield return (camera.GlobalPosition, left != 0f);
        if (left == 0f || pivot == null) yield break;
        yield return (pivot.GlobalPosition + (camera.GlobalPosition - pivot.GlobalPosition).Rotated(Vector3.Up, left), false);
    }
}
