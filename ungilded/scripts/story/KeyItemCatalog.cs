using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Story;

/// <summary>Every key item of a chapter, in the order the menu lists them.</summary>
[GlobalClass]
public partial class KeyItemCatalog : Resource
{
    [Export] public Godot.Collections.Array<KeyItem> Items { get; set; } = new();

    /// <summary>The items a party holds once everything in <paramref name="played"/> has played.</summary>
    public IReadOnlyList<KeyItem> Held(IReadOnlySet<string> played) => Items
        .Where(i => (i.TakenBy.Length == 0 || played.Contains(i.TakenBy)) && !played.Contains(i.GoneAfter)).ToList();
}
