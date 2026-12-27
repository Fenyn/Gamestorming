using System;
using System.IO;
using System.Text.RegularExpressions;
using Godot;

namespace Ungilded.Feedback;

/// <summary>Takes out of a log what a report must not carry: folders of the PC, the user's name, the PC's name and web addresses.</summary>
public static class PrivateText
{
    private static readonly Regex DrivePath = new(@"\b[A-Za-z]:[\\/][^\s""'<>|]*");
    private static readonly Regex WebAddress = new(@"\bhttps?://[^\s""'<>]+", RegexOptions.IgnoreCase);

    public static string Scrub(string text)
    {
        text = WebAddress.Replace(text, "<address>");
        // Whole folders first: their names may hold spaces, where the drive path pattern stops.
        text = WithoutFolder(text, OS.GetUserDataDir(), "<user data>");
        text = WithoutFolder(text, OS.GetExecutablePath().GetBaseDir(), "<game>");
        text = WithoutFolder(text, System.Environment.GetFolderPath(System.Environment.SpecialFolder.UserProfile), "<home>");
        text = DrivePath.Replace(text, "<path>");
        text = WithoutName(text, System.Environment.UserName, "<user>");
        return WithoutName(text, System.Environment.MachineName, "<pc>");
    }

    private static string WithoutFolder(string text, string folder, string mark)
    {
        folder = folder.TrimEnd('/', '\\');
        if (folder.Length < 3) return text;
        return text.Replace(folder.Replace('\\', '/'), mark, StringComparison.OrdinalIgnoreCase)
            .Replace(folder.Replace('/', '\\'), mark, StringComparison.OrdinalIgnoreCase);
    }

    private static string WithoutName(string text, string name, string mark) =>
        name.Length < 3 ? text : Regex.Replace(text, $@"(?<!\w){Regex.Escape(name)}(?!\w)", mark, RegexOptions.IgnoreCase);
}
