using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Fx;

/// <summary>The look of each lasting aura, by the id of its ability, spell or feature. An aura without its own takes
/// the look of one of its traits, else the plain helpful or harmful one.</summary>
[GlobalClass]
public partial class AuraLooks : Resource
{
    public const string Helpful = "helpful", Harmful = "harmful", Other = "other";
    /// <summary>In front of the key of an area that an ability leaves on the ground.</summary>
    public const string Zone = "zone:";

    [Export] public Godot.Collections.Dictionary<string, AuraLook> Named { get; set; } = new();

    /// <summary>The first of <paramref name="ids"/> that has a look, with its id.</summary>
    public (string Id, AuraLook Look)? Find(IEnumerable<string?> ids)
        => ids.Where(id => id != null && Named.ContainsKey(id)).Select(id => ((string, AuraLook)?)(id!, Named[id!])).FirstOrDefault();
}
