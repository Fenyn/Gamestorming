using System.Collections.Generic;
using Godot;

namespace Ungilded.UI;

/// <summary>One choice in a party menu list: a name, and in a bag an icon and a count. The list
/// lights it; a dim row can still be lit.</summary>
public partial class PartyRow : Button
{
    /// <summary>Theme variation of the row; the lit, dim and lit dim looks add their own ending.</summary>
    [Export] public string Look { get; set; } = "";

    private Label? _count;
    private CanvasItem? _mark;
    private bool _lit, _dim, _built;

    public bool Lit { get => _lit; set { _lit = value; Paint(); } }
    public bool Dim { get => _dim; set { _dim = value; Paint(); } }
    public string CountText { get => _count?.Text ?? ""; set { if (_count != null) _count.Text = value; } }

    /// <summary>A mark at the row's end: something waits on the page behind it, or a creature is fully known.</summary>
    public bool Marked { get => _mark?.Visible == true; set { if (_mark != null) _mark.Visible = value; } }

    /// <summary>The words that change colour with the row, and the look each starts from.</summary>
    protected virtual IEnumerable<(Label Label, string Look)> Words
    {
        get { if (_count != null) yield return (_count, ThemeNames.PartyCount); }
    }

    public override void _Ready()
    {
        _count = GetNodeOrNull<Label>("%Count");
        _mark = GetNodeOrNull<CanvasItem>("%Mark");
        _built = true;
        Paint();
    }

    protected virtual void Paint()
    {
        if (!_built) return;
        string ending = (_lit ? "Lit" : "") + (_dim ? "Dim" : "");
        ThemeTypeVariation = Look + ending;
        foreach (var (label, look) in Words) label.ThemeTypeVariation = look + ending;
    }
}
