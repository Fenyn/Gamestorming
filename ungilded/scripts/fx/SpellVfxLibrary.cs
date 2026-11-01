using Godot;

namespace Ungilded.Fx;

/// <summary>Stock effect scenes supplied by the combat scene; imported artwork stays outside rules code.</summary>
[GlobalClass]
public partial class SpellVfxLibrary : Resource
{
    [Export] public Godot.Collections.Dictionary<string, PackedScene> Effects { get; set; } = new();
    [Export] public Godot.Collections.Dictionary<string, PackedScene> Links { get; set; } = new();
    public PackedScene? LinkFor(string? family) => family != null && Links.TryGetValue(family, out var scene) ? scene : null;
    public PackedScene? For(string family) => Effects.TryGetValue(family, out var scene) ? scene : null;
}
