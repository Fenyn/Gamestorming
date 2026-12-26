using Godot;
using PF2e.Hazards;

namespace Ungilded.Hazards;

/// <summary>The model of each kind of hazard.</summary>
[GlobalClass]
public partial class HazardLibrary : Resource
{
    /// <summary>A <see cref="HazardModel"/> by <see cref="HazardKind.Id"/>.</summary>
    [Export] public Godot.Collections.Dictionary<string, PackedScene> Models { get; set; } = new();

    public HazardModel Stand(HazardSite site)
    {
        var model = Models[site.Hazard.Kind.Id].Instantiate<HazardModel>();
        model.Stand(site);
        return model;
    }
}
