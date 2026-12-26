using System.Collections.Generic;
using Godot;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Hazards;

/// <summary>The hazards on a fight's board.</summary>
public partial class HazardBoardView : Node3D
{
    [Export] public HazardLibrary Library { get; set; } = null!;

    private readonly Dictionary<PF2eVec, HazardModel> _models = new();

    public void Lay(IEnumerable<HazardSite> sites, TerrainHeightMap heights)
    {
        Clear();
        foreach (var site in sites)
        {
            var model = Library.Stand(site);
            model.Position = GridSpace.GridToWorld(site.Hazard.At, heights);
            AddChild(model);
            _models[site.Hazard.At] = model;
        }
    }

    public void Clear()
    {
        foreach (var model in _models.Values) model.QueueFree();
        _models.Clear();
    }

    /// <summary>Play the hazard at a square going off. Returns the seconds until it strikes.</summary>
    public float GoOff(PF2eVec at, IReadOnlyList<PF2eVec> tiles) => _models.TryGetValue(at, out var model) ? model.GoOff(tiles) : 0f;
}
