using System.Collections.Generic;
using Godot;

namespace Ungilded.Fx;

/// <summary>The scene files of the spell and ability effects by family, supplied by the combat scene.
/// Only the names load with it, because there are hundreds of effects and a fight plays a few dozen.
/// <see cref="SpellVfxWarmup"/> asks for a fight's own on worker threads as it opens. Any other
/// effect loads the first time it plays.</summary>
[GlobalClass]
public partial class SpellVfxLibrary : Resource
{
    [Export] public Godot.Collections.Dictionary<string, string> Effects { get; set; } = new();
    [Export] public Godot.Collections.Dictionary<string, string> Links { get; set; } = new();
    private readonly Dictionary<string, float> _veils = new();
    private readonly Dictionary<string, PackedScene?> _scenes = new();

    /// <summary>Paths a worker thread was asked for and nothing has taken yet.</summary>
    private readonly HashSet<string> _requested = new();

    /// <summary>How far an effect darkens the board, read from its scene without creating it.</summary>
    public float VeilFor(string family)
    {
        if (_veils.TryGetValue(family, out float veil)) return veil;
        if (For(family)?.GetState() is { } state)
            for (int index = 0; index < state.GetNodePropertyCount(0); index++)
                if (state.GetNodePropertyName(0, index) == nameof(StockSpellFx.Veil)) veil = state.GetNodePropertyValue(0, index).AsSingle();
        return _veils[family] = veil;
    }

    public PackedScene? LinkFor(string? family) => LinkPath(family) is { } path ? Take(path) : null;
    public PackedScene? For(string family) => EffectPath(family) is { } path ? Take(path) : null;

    public string? LinkPath(string? family) => family != null && Links.TryGetValue(family, out string? path) ? path : null;
    public string? EffectPath(string? family) => family != null && Effects.TryGetValue(family, out string? path) ? path : null;

    /// <summary>Start to load a scene on a worker thread, unless it is loaded or on its way.</summary>
    public void Request(string path)
    {
        if (_scenes.ContainsKey(path) || _requested.Contains(path)) return;
        if (ResourceLoader.LoadThreadedRequest(path) == Error.Ok) _requested.Add(path);
    }

    /// <summary>False while a worker thread still loads the scene.</summary>
    public bool IsReady(string path) => !_requested.Contains(path)
        || ResourceLoader.LoadThreadedGetStatus(path) != ResourceLoader.ThreadLoadStatus.InProgress;

    /// <summary>The scene, waiting for its thread or loading it now if need be.</summary>
    public PackedScene? Take(string path)
    {
        if (_scenes.TryGetValue(path, out var scene)) return scene;
        scene = _requested.Remove(path) ? ResourceLoader.LoadThreadedGet(path) as PackedScene : GD.Load<PackedScene>(path);
        return _scenes[path] = scene;
    }
}
