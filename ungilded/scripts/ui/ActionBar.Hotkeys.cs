using System.Collections.Generic;
using System.Linq;
using Ungilded.Combat;
using Godot;

namespace Ungilded.UI;

/// <summary>
/// Player hotkeys. Pressing a free key with the pointer on Strike or a sub-menu row binds that key
/// to the entry (one key per entry; the key leaves any entry it held). Backspace or Delete there
/// clears the entry's key. Binds are kept per character in <see cref="HotkeyFile"/>. A character
/// with none saved gets Strike, Raise Shield and its signature actions on the number keys.
/// </summary>
public partial class ActionBar
{
    /// <summary>Where the binds are saved.</summary>
    [Export] public string HotkeyFile { get; set; } = "user://hotkeys.cfg";

    /// <summary>Keys the camera reads directly rather than through the input map, so a bind can
    /// never take them.</summary>
    [Export] public Godot.Collections.Array<Key> UnbindableKeys { get; set; } = new() { Key.W, Key.A, Key.S, Key.D };

    /// <summary>Input actions with this prefix belong to the paged screens, not to combat, so their
    /// keys stay free to bind.</summary>
    [Export] public string ScreenActionPrefix { get; set; } = "menu_";

    /// <summary>The keys the defaults fill, in order.</summary>
    private static readonly Key[] DefaultKeys =
        { Key.Key1, Key.Key2, Key.Key3, Key.Key4, Key.Key5, Key.Key6, Key.Key7, Key.Key8, Key.Key9, Key.Key0 };

    private HotkeyBinds _hotkeys = null!;
    private Dictionary<Key, string> _binds = new();
    private string _bindsCharacter = "";
    private bool _bindsSaved;
    private HashSet<Key>? _reservedKeys;

    private void LoadBinds(ActionBarState state)
    {
        _bindsCharacter = state.ActorId.Length > 0 ? state.ActorId : state.ActorName;
        _bindsSaved = _hotkeys.TryGet(_bindsCharacter, out _binds);
    }

    /// <summary>Strike, Raise Shield, then the signature actions by priority. A spell with several
    /// cost variants gets one key that opens its variants.</summary>
    private Dictionary<Key, string> DefaultBinds()
    {
        var ids = new List<string> { StrikeId };
        if (_entries.Any(e => e.Chip.Id == ShieldId)) ids.Add(ShieldId);
        var signatures = _entries.Where(e => e.Priority > 0)
            .GroupBy(e => e.SpellBase.Length > 0 ? SpellGroupPrefix + e.SpellBase : e.Chip.Id)
            .OrderBy(g => g.Min(e => e.Priority)).ThenBy(g => g.Key, System.StringComparer.Ordinal);
        foreach (var group in signatures)
            ids.Add(group.Count() > 1 ? group.Key : group.First().Chip.Id);
        var binds = new Dictionary<Key, string>();
        for (int i = 0; i < ids.Count && i < DefaultKeys.Length; i++) binds[DefaultKeys[i]] = ids[i];
        return binds;
    }

    private const string SpellGroupPrefix = "spells:";

    private string KeyFor(string entryId)
    {
        foreach (var (key, id) in _binds)
            if (id == entryId) return OS.GetKeycodeString(key);
        return "";
    }

    /// <summary>Bind or clear the key of the entry under the pointer. False when the pointer is on
    /// no entry or the key cannot be bound.</summary>
    private bool TryBindUnderPointer(Key key)
    {
        string? id = EntryUnderPointer();
        if (id == null) return false;
        bool clear = key is Key.Backspace or Key.Delete;
        if (!clear && !IsBindable(key)) return false;
        foreach (var held in _binds.Where(b => b.Value == id).Select(b => b.Key).ToList()) _binds.Remove(held);
        if (!clear) _binds[key] = id;
        _bindsSaved = true;
        _hotkeys.Save(_bindsCharacter, _binds);
        RebuildEntries();
        return true;
    }

    private string? EntryUnderPointer()
    {
        var point = GetGlobalMousePosition();
        if (_strikeBtn.IsVisibleInTree() && _strikeBtn.GetGlobalRect().HasPoint(point)) return StrikeId;
        return (_flyout.SpecAt(point) ?? _pinned.SpecAt(point))?.Id;
    }

    /// <summary>Fire the entry a bound key names. False when the key is unbound or the entry cannot
    /// be used now.</summary>
    private bool TryFireHotkey(Key key)
    {
        if (!_binds.TryGetValue(key, out var id)) return false;
        if (id == StrikeId) return Activate(_strikeBtn, () => StrikePressed?.Invoke());
        if (id.StartsWith(SpellGroupPrefix))
        {
            var spells = _groupButtons[ActionMenuGroup.Spells];
            return Activate(spells, () => SetFlyout(ActionMenuGroup.Spells, id[SpellGroupPrefix.Length..]));
        }
        if (_entries.FirstOrDefault(e => e.Chip.Id == id) is not { Chip.Enabled: true } entry) return false;
        CloseFlyout();
        entry.Fire();
        return true;
    }

    /// <summary>A letter or digit (number pad digits count as digits) that no combat or camera
    /// control uses.</summary>
    private bool IsBindable(Key key)
        => key is (>= Key.Key0 and <= Key.Key9) or (>= Key.A and <= Key.Z) && !ReservedKeys().Contains(key);

    private static Key Normalize(Key key) => key is >= Key.Kp0 and <= Key.Kp9 ? Key.Key0 + (key - Key.Kp0) : key;

    private HashSet<Key> ReservedKeys()
    {
        if (_reservedKeys != null) return _reservedKeys;
        _reservedKeys = new HashSet<Key>(UnbindableKeys);
        foreach (var action in InputMap.GetActions())
        {
            if (action.ToString().StartsWith(ScreenActionPrefix)) continue;
            foreach (var evt in InputMap.ActionGetEvents(action))
            {
                if (evt is not InputEventKey { CtrlPressed: false, AltPressed: false, ShiftPressed: false, MetaPressed: false } k) continue;
                _reservedKeys.Add(k.Keycode != Key.None ? k.Keycode : DisplayServer.KeyboardGetKeycodeFromPhysical(k.PhysicalKeycode));
            }
        }
        return _reservedKeys;
    }
}
