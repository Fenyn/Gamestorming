using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Devices;

/// <summary>Gives the game's fonts the button pictures, and takes the key plate away behind them: a
/// button picture brings its own outline.</summary>
public partial class PadCaps : Node
{
    [Export] public Theme Theme { get; set; } = null!;
    [Export] public Font Glyphs { get; set; } = null!;
    [Export] public Font[] TextFonts { get; set; } = System.Array.Empty<Font>();
    [Export] public string[] CapTypes { get; set; } = System.Array.Empty<string>();
    [Export] public string DarkLabelType { get; set; } = "";
    [Export] public Color PadLabelColor { get; set; } = Colors.White;

    private const string Panel = "panel", FontColor = "font_color";
    private readonly Dictionary<string, (StyleBox Key, StyleBox Pad)> _plates = new();
    private Color _keyLabelColor;

    public override void _Ready()
    {
        foreach (var font in TextFonts)
        {
            if (font.Fallbacks.Contains(Glyphs)) continue;
            var fallbacks = font.Fallbacks.Duplicate();
            fallbacks.Add(Glyphs);
            font.Fallbacks = fallbacks;
        }
        foreach (string type in CapTypes)
        {
            var key = Theme.GetStylebox(Panel, type);
            var bare = new StyleBoxEmpty();
            foreach (var side in new[] { Side.Left, Side.Top, Side.Right, Side.Bottom })
                bare.SetContentMargin(side, key.GetMargin(side));
            _plates[type] = (key, bare);
        }
        _keyLabelColor = Theme.GetColor(FontColor, DarkLabelType);
        InputDevice.Changed += Apply;
    }

    public override void _ExitTree()
    {
        InputDevice.Changed -= Apply;
        Dress(false);
    }

    private void Apply() => Dress(InputDevice.PadActive);

    /// <summary>One change signal for the lot, because each one lays every screen out again.</summary>
    private void Dress(bool pad)
    {
        if (_plates.Count == 0) return;
        Theme.SetBlockSignals(true);
        foreach (var (type, plate) in _plates) Theme.SetStylebox(Panel, type, pad ? plate.Pad : plate.Key);
        Theme.SetColor(FontColor, DarkLabelType, pad ? PadLabelColor : _keyLabelColor);
        Theme.SetBlockSignals(false);
        Theme.EmitChanged();
    }
}
