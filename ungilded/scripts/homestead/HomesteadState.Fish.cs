using System.Collections.Generic;

namespace Ungilded.Homestead;

/// <summary>The longest fish of each kind.</summary>
public sealed partial class HomesteadState
{
    private Dictionary<string, int> _longest = new();

    /// <summary>Centimetres, by the fish's item id.</summary>
    public IReadOnlyDictionary<string, int> Longest => _longest;

    /// <summary>Keep the length if it beats the best of its kind. True when it does.</summary>
    public bool KeepBest(string fish, int length)
    {
        if (length <= _longest.GetValueOrDefault(fish)) return false;
        _longest[fish] = length;
        return true;
    }
}
