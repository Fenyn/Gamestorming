using System;
using Godot;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <summary>The picture, count and name of the items of the backpack.</summary>
public sealed class PackView
{
    private readonly HomesteadState _state;
    private readonly ItemIconCatalog _icons;
    private readonly Func<string, string> _name;

    public PackView(HomesteadState state, ItemIconCatalog icons, Func<string, string> name) => (_state, _icons, _name) = (state, icons, name);

    public string NameOf(string? item) => item == null ? "" : _state.Data.Tool(item)?.Name ?? _name(item);

    /// <summary>What eating one gives, as shown beside the name. Empty for what is no food.</summary>
    public string GainOf(string? item) => HomesteadState.GainText(_state.FoodIn(item));

    public bool CanEat(string? item) => _state.CanEat(item);

    public SlotView Of(string? item)
    {
        if (item == null) return SlotView.Empty;
        if (_state.Data.Tool(item) is not { } tool) return new(_icons.For(item), _state.Count(item));
        return new(_icons.For(item), null, Array.IndexOf(tool.Works, ToolWork.Water) < 0 ? null : (float)_state.Water / _state.Data.CanSquares);
    }
}
