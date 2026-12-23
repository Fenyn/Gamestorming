using Godot;

namespace Ungilded.Fx;

/// <summary>Stock effect scenes supplied by the combat scene; imported artwork stays outside rules code.</summary>
[GlobalClass]
public partial class SpellVfxLibrary : Resource
{
    [Export] public Godot.Collections.Dictionary<string, PackedScene> Effects { get; set; } = new();
    [Export] public Godot.Collections.Dictionary<string, PackedScene> Links { get; set; } = new();
    private readonly System.Collections.Generic.Dictionary<string, float> _veils = new();

    /// <summary>How far an effect darkens the board, read from its scene without creating it.</summary>
    public float VeilFor(string family)
    {
        if (_veils.TryGetValue(family, out float veil)) return veil;
        if (For(family)?.GetState() is { } state)
            for (int index = 0; index < state.GetNodePropertyCount(0); index++)
                if (state.GetNodePropertyName(0, index) == nameof(StockSpellFx.Veil)) veil = state.GetNodePropertyValue(0, index).AsSingle();
        return _veils[family] = veil;
    }

    public PackedScene? LinkFor(string? family) => family != null && Links.TryGetValue(family, out var scene) ? scene : null;
    public PackedScene? For(string family) => Effects.TryGetValue(family, out var scene) ? scene : null;
}
