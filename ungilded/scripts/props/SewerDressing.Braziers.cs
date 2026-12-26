using Godot;
using Ungilded.Look;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Props;

/// <summary>A fire bowl standing free on a floor tile (<see cref="PropKind.Brazier"/>): the
/// <see cref="BrazierScene"/> at the tile's centre, its rule light lighting the rules from that
/// tile, its flickering light listed with the torches'. The torch rules keep their gap from it.</summary>
public partial class SewerDressing
{
    /// <summary>The rule light of <paramref name="scene"/>'s fire on <paramref name="tile"/>, with no fire. The
    /// dressing holds the node, so it goes with the next build.</summary>
    private void AddRuleLight(PackedScene scene, PF2eVec tile)
    {
        var fire = scene.Instantiate();
        if (fire.GetNodeOrNull<RuleLight>("%RuleLight") is { } rule)
        {
            fire.RemoveChild(rule);
            rule.Owner = null;
            rule.UniqueNameInOwner = false;
            (rule.Light, rule.Flame) = (null, null);
            AddChild(rule);
            _ruleOnly.Add(rule);
            _lights.Add(new PlacedLight(tile, rule));
        }
        fire.Free();
    }

    private readonly System.Collections.Generic.List<RuleLight> _ruleOnly = new();

    private void PlaceBrazier(Pass pass, Node3D holder, Vector2I tile, Vector3 centre)
    {
        if (BrazierScene!.Instantiate() is not Node3D brazier) return;
        brazier.Name = $"{brazier.Name}_{tile.X}_{tile.Y}";
        brazier.Position = centre;
        holder.AddChild(brazier);
        _painter?.PaintModel(brazier);
        if (pass.Context.TorchMode == TorchMode.RulesOnly)
        {
            foreach (var fire in new[] { "Flame", "%Light" }) brazier.GetNodeOrNull<Node3D>(fire)?.Hide();
            AddRuleLight(BrazierScene, new PF2eVec(tile.X, tile.Y));
            return;
        }
        _torches.Add(brazier);
        if (brazier.GetNodeOrNull<RuleLight>("%RuleLight") is { } rule)
            _lights.Add(new PlacedLight(new PF2eVec(tile.X, tile.Y), rule));
        if (brazier.GetNodeOrNull<FlickerLight>("%Light") is { } flicker)
            _torchLights.Add(new PlacedTorch(tile, flicker));
        _ledger.Add(new DressPlacement(DressKind.Torch, tile, tile, new Vector2(centre.X, centre.Z), "brazier"));
    }
}
