using System;
using System.Collections.Generic;
using Godot;

namespace Ungilded.UI;

/// <summary>
/// Loads a scene one file at a time, what it uses first, so a caller can spread the load over frames and
/// knows how many files are left. The files load on the main thread. Loading the Prologue on worker threads
/// (<c>ResourceLoader.LoadThreadedRequest</c> with sub-threads) crashed the engine in two runs of three.
/// </summary>
public sealed class SceneFiles
{
    /// <summary>The kinds of file that name other files. Pictures and scripts are most of a scene and name none.</summary>
    private static readonly HashSet<string> NameOthers = new() { "tscn", "tres", "scn", "res", "glb" };

    /// <summary>Share for finding the files. How many there are is not known until then, so each one found
    /// takes <see cref="FoundStep"/> of what is left of it.</summary>
    private const float FindShare = 0.1f;
    private const float FoundStep = 0.005f;

    private readonly string _path;
    private readonly List<string> _files = new();
    private readonly HashSet<string> _seen = new();

    /// <summary>Holds each file until the scene that uses it is in.</summary>
    private readonly List<Resource> _held = new();

    public SceneFiles(string path) => _path = path;

    /// <summary>The scene, once every step ran.</summary>
    public PackedScene? Scene { get; private set; }

    /// <summary>The share of the work done, 0 to 1.</summary>
    public float Share { get; private set; }

    /// <summary>Find the files, then load them, one a step.</summary>
    public IEnumerable<Func<bool>?> Steps()
    {
        foreach (var _ in Find(_path))
        {
            Share += (FindShare - Share) * FoundStep;
            yield return null;
        }
        for (int i = 0; i < _files.Count; i++)
        {
            if (ResourceLoader.Load(_files[i]) is { } file) _held.Add(file);
            Share = FindShare + (1f - FindShare) * (i + 1f) / _files.Count;
            yield return null;
        }
        Scene = ResourceLoader.Load<PackedScene>(_path);
        _held.Clear();
    }

    /// <summary>Lists what <paramref name="path"/> uses before the file itself. A file already in memory brings nothing new.</summary>
    private IEnumerable<string> Find(string path)
    {
        if (!_seen.Add(path) || ResourceLoader.HasCached(path) || !ResourceLoader.Exists(path)) yield break;
        if (NameOthers.Contains(path.GetExtension()))
            foreach (string used in ResourceLoader.GetDependencies(path))
                // Godot lists a file as "uid::type::path", or as the bare path.
                foreach (string found in Find(used.Contains("::") ? used[(used.LastIndexOf("::") + 2)..] : used)) yield return found;
        _files.Add(path);
        yield return path;
    }
}
