using Godot;
using Ungilded.Look;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Props;

/// <summary>A fire bowl standing free on a floor tile (<see cref="PropKind.Brazier"/>): the
/// <see cref="BrazierScene"/> at the tile's centre, its rule light lighting the rules from that
/// tile, its flickering light listed with the torches'. The torch rules keep their gap from it.</summary>
public partial class SewerDressing
{
    private void PlaceBrazier(Node3D holder, Vector2I tile, Vector3 centre)
    {
        if (BrazierScene!.Instantiate() is not Node3D brazier) return;
        brazier.Name = $"{brazier.Name}_{tile.X}_{tile.Y}";
        brazier.Position = centre;
        holder.AddChild(brazier);
        _painter?.PaintModel(brazier);
        _torches.Add(brazier);
        if (brazier.GetNodeOrNull<RuleLight>("%RuleLight") is { } rule)
            _lights.Add(new PlacedLight(new PF2eVec(tile.X, tile.Y), rule));
        if (brazier.GetNodeOrNull<FlickerLight>("%Light") is { } flicker)
            _torchLights.Add(new PlacedTorch(tile, flicker));
        _ledger.Add(new DressPlacement(DressKind.Torch, tile, tile, new Vector2(centre.X, centre.Z), "brazier"));
    }
}
