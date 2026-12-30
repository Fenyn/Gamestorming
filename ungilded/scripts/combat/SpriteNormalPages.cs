using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.Combat;

/// <summary>
/// The normal page drawn beside a sprite frame: <c>idle_3.png</c> has <c>idle_3_n.png</c> in the
/// same folder (tools/art/sprite_normals.py writes them). Each page loads once and is held, as
/// <see cref="Ungilded.Data.EnemySpriteMap.Definition"/> holds its definitions. That call also asks for
/// the definition's pages ahead (<see cref="Preload"/>), so a frame drawn for the first time opens no file.
/// </summary>
public static class SpriteNormalPages
{
    public const string Suffix = "_n";

    private static readonly ConcurrentDictionary<string, Texture2D?> Pages = new();

    /// <summary>Frames whose page a worker thread was asked for and nothing has drawn yet.</summary>
    private static readonly ConcurrentDictionary<string, bool> Requested = new();

    /// <summary>False without a display: the stand-in renderer of a headless run is not safe to load images on from threads.</summary>
    public static bool LoadsOnThreads { get; } = DisplayServer.GetName() != "headless";

    /// <summary>Load the normal page of every frame of <paramref name="frames"/> on worker threads.</summary>
    public static void Preload(SpriteFrames? frames)
    {
        if (frames == null || !LoadsOnThreads) return;
        var sources = new HashSet<string>();
        foreach (string clip in frames.GetAnimationNames())
            for (int i = 0; i < frames.GetFrameCount(clip); i++)
                sources.Add(frames.GetFrameTexture(clip, i)?.ResourcePath ?? "");
        Task.Run(() => Request(sources));
    }

    /// <summary>Asking for a page opens its import file, which adds up over the hundreds of frames of a sprite.</summary>
    private static void Request(IEnumerable<string> sources)
    {
        foreach (string source in sources)
        {
            if (source.Length == 0 || Pages.ContainsKey(source) || Requested.ContainsKey(source)) continue;
            string path = PathFor(source);
            if (!ResourceLoader.Exists(path)) Pages[source] = null;
            else if (ResourceLoader.LoadThreadedRequest(path) == Error.Ok) Requested[source] = true;
        }
    }

    /// <summary>Keep the normal page of a frame the game drew itself.</summary>
    public static void Hold(Texture2D colour, Texture2D normal) => Pages[colour.ResourcePath] = normal;

    /// <summary>The normal page of <paramref name="colour"/>, or null when the frame has none.</summary>
    public static Texture2D? For(Texture2D? colour)
    {
        string source = colour?.ResourcePath ?? "";
        if (source.Length == 0) return null;
        if (Pages.TryGetValue(source, out var cached)) return cached;
        string path = PathFor(source);
        var page = Requested.TryRemove(source, out _) ? ResourceLoader.LoadThreadedGet(path) as Texture2D
            : ResourceLoader.Exists(path) ? ResourceLoader.Load<Texture2D>(path) : null;
        Pages[source] = page;
        return page;
    }

    public static string PathFor(string colourPath) =>
        colourPath.GetBaseName() + Suffix + "." + colourPath.GetExtension();
}
