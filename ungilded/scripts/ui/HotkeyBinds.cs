using System.Collections.Generic;
using Godot;

namespace Ungilded.UI;

/// <summary>
/// The player's hotkeys, one key-to-entry map per character, kept in a config file. A section is
/// one character; each line is a keycode and the menu entry id it fires. A character with no
/// section has no saved binds, and the menu fills in its defaults.
/// </summary>
public sealed class HotkeyBinds
{
    private readonly string _path;
    private readonly ConfigFile _file = new();

    public HotkeyBinds(string path)
    {
        _path = path;
        _file.Load(path);
    }

    public bool TryGet(string character, out Dictionary<Key, string> binds)
    {
        binds = new Dictionary<Key, string>();
        if (!_file.HasSection(character)) return false;
        foreach (string code in _file.GetSectionKeys(character))
            if (long.TryParse(code, out long key))
                binds[(Key)key] = _file.GetValue(character, code).AsString();
        return true;
    }

    public void Save(string character, IReadOnlyDictionary<Key, string> binds)
    {
        if (_file.HasSection(character)) _file.EraseSection(character);
        foreach (var (key, entry) in binds)
            _file.SetValue(character, ((long)key).ToString(), entry);
        // An empty map still needs its section, or the defaults would come back next load.
        if (binds.Count == 0) _file.SetValue(character, "none", "");
        var error = _file.Save(_path);
        if (error != Error.Ok) GD.PushWarning($"[HotkeyBinds] Could not save {_path}: {error}");
    }
}
