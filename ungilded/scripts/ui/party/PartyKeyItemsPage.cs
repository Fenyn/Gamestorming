using System.Collections.Generic;
using Godot;
using Ungilded.Story;

namespace Ungilded.UI;

/// <summary>The story things the party holds: a row for each, the lit one's picture and fact below,
/// and the words on it in place of both while it is read.</summary>
public partial class PartyKeyItemsPage : VBoxContainer
{
    private Control _bag = null!, _fact = null!, _sheet = null!;
    private Label _factText = null!, _writing = null!;
    private TextureRect _picture = null!;
    private IReadOnlyList<KeyItem> _items = new List<KeyItem>();

    public PartyRowList List { get; private set; } = null!;
    public IReadOnlyList<KeyItem> Items => _items;
    public KeyItem? LitItem => List.Index < _items.Count ? _items[List.Index] : null;
    public bool CanRead => LitItem is { Writing.Length: > 0 };

    /// <summary>Show the words on the lit item in place of the list.</summary>
    public bool Reading
    {
        set
        {
            _bag.Visible = _fact.Visible = !value;
            _sheet.Visible = value;
            _writing.Text = value ? LitItem?.Writing ?? "" : "";
        }
    }

    public override void _Ready()
    {
        List = GetNode<PartyRowList>("%KeyRows");
        _bag = GetNode<Control>("%Bag");
        _fact = GetNode<Control>("%KeyFact");
        _sheet = GetNode<Control>("%Sheet");
        _factText = GetNode<Label>("%KeyFactText");
        _writing = GetNode<Label>("%Writing");
        _picture = GetNode<TextureRect>("%KeyPicture");
        List.Lit += _ => ShowLit();
    }

    /// <param name="keep">Light the same row as before.</param>
    public void Show(IReadOnlyList<KeyItem> items, bool keep)
    {
        int row = keep ? List.Index : 0;
        _items = items;
        List.SetRows(items.Count, (row, i) => (row.Text, row.Icon) = (items[i].Name, items[i].Picture), row);
    }

    private void ShowLit()
    {
        _factText.Text = LitItem?.Fact ?? "";
        if (_picture.Texture == LitItem?.Picture) return;
        _picture.Texture = LitItem?.Picture;
        MenuMotion.Punch(_picture);
    }
}
