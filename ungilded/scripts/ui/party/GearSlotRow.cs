using System.Collections.Generic;
using Godot;

namespace Ungilded.UI;

/// <summary>One slot on the equipment page: what it is for, the item in it and the item's picture.</summary>
public partial class GearSlotRow : PartyRow
{
    private Label _caption = null!, _item = null!;
    private TextureRect _picture = null!;

    public string ItemText => _item.Text;

    public override void _Ready()
    {
        _caption = GetNode<Label>("%Caption");
        _item = GetNode<Label>("%Item");
        _picture = GetNode<TextureRect>("%Picture");
        base._Ready();
    }

    protected override IEnumerable<(Label Label, string Look)> Words
    {
        get
        {
            yield return (_caption, ThemeNames.PartySmall);
            yield return (_item, ThemeNames.PartyCount);
        }
    }

    public void Show(string caption, string item, Texture2D? picture)
    {
        (_caption.Text, _item.Text, _picture.Texture) = (caption, item, picture);
    }
}
