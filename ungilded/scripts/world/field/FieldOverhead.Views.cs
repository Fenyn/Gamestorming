using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>What a <see cref="TurnBack"/> hides and shows whole while the camera is at its view. All of it follows the camera's share
/// of the way, so it is back as it was when the camera is.</summary>
public partial class FieldOverhead
{
    private readonly List<System.Action<float>> _viewHides = new();
    private readonly List<WholeHouse> _viewWhole = new();

    internal void TakeView(TurnBack back)
    {
        if (OverheadShader == null || OverheadGlowShader == null) return;
        var copies = new Dictionary<Material, Material>();
        foreach (var node in back.Hides)
            _viewHides.Add(_overhead.FirstOrDefault(piece => piece.Root == node) is { } hung ? hung.Keep
                : node is CutHouse { Dissolves: true } thing ? thing.Keep
                : new OverheadPiece(node, OverheadShader, OverheadGlowShader, copies).Keep);
        foreach (var house in back.ShowsWhole)
            if (house.GetParent() is HouseCutaway cutaway) _viewWhole.Add(new WholeHouse(house, cutaway, OverheadShader, OverheadGlowShader, copies));
            else GD.PushWarning($"[FieldSegment] {house.Name} is not under a HouseCutaway, so {back.Name} does not show it whole.");
    }

    internal void ChangeForView(TurnBack back, float share)
    {
        foreach (var keep in _viewHides) keep(1f - Mathf.SmoothStep(0f, back.HiddenBy, share));
        foreach (var house in _viewWhole) house.Show(Mathf.SmoothStep(back.WholeFrom, 1f, share));
    }

    internal void LeaveView()
    {
        foreach (var keep in _viewHides) keep(1f);
        foreach (var house in _viewWhole) house.Show(0f);
        _viewHides.Clear();
        _viewWhole.Clear();
    }
}
