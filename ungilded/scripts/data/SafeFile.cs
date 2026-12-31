using System;
using System.IO;
using System.Linq;
using System.Text;

namespace Ungilded.Data;

/// <summary>How every save file goes to the disk: the one before it stays as a backup, and a file that can't be used is renamed, never deleted.</summary>
public static class SafeFile
{
    /// <summary>Where the save before the last one is.</summary>
    public static string BackupOf(string path) => path + ".bak";

    /// <summary>Write over the last save, which becomes the backup. The new one is on the disk before it takes the place, so a write that
    /// breaks off leaves the last one whole.</summary>
    public static void Write(string path, string save)
    {
        string fresh = path + ".tmp";
        byte[] text = Encoding.UTF8.GetBytes(save);
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        using (var stream = File.Create(fresh))
        {
            stream.Write(text);
            stream.Flush(flushToDisk: true);
        }
        if (File.Exists(path)) File.Copy(path, BackupOf(path), overwrite: true);
        File.Move(fresh, path, overwrite: true);
    }

    /// <summary>Give a file a free name beside <paramref name="path"/> with the reason and the time in it.</summary>
    public static void SetAside(string file, string path, string why, Action<string> log)
    {
        string stem = Path.Combine(Path.GetDirectoryName(path)!, $"{Path.GetFileNameWithoutExtension(path)}.{why}-{DateTime.Now:yyyyMMdd-HHmmss}");
        string aside = Enumerable.Range(1, int.MaxValue).Select(n => $"{stem}-{n}.json").First(name => !File.Exists(name));
        File.Move(file, aside);
        log($"{file} is now {aside}");
    }

    /// <summary>Copy an older file beside its place, because the next write is in the new form.</summary>
    public static void Keep(string path, int version)
    {
        string kept = $"{path}.v{version}-backup";
        if (!File.Exists(kept)) File.Copy(path, kept);
    }
}
