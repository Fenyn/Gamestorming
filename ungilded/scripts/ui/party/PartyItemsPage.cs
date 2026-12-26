using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using Ungilded.Content;

namespace Ungilded.UI;

/// <summary>One hero's bag: a row for each item and the lit item's fact below. Scrolls to keep the lit
/// row on screen.</summary>
public partial class PartyItemsPage : VBoxContainer
{
    [Export] public ItemIconCatalog Icons { get; set; } = null!;
    [Export] public int MostRows { get; set; }
    [Export] public float RowHeight { get; set; }

    private RowScroll _scroll = null!;
    private Label _fact = null!, _empty = null!;
    private Control _factPanel = null!;
    private IReadOnlyList<BagItem> _items = new List<BagItem>();

    public PartyHeader Header { get; private set; } = null!;
    public PartyRowList List { get; private set; } = null!;
    public IReadOnlyList<BagItem> Items => _items;
    public BagItem? LitItem => List.Index < _items.Count ? _items[List.Index] : null;
    public string FactText => _fact.Text;

    public override void _Ready()
    {
        Header = GetNode<PartyHeader>("%BagHeader");
        List = GetNode<PartyRowList>("%BagRows");
        _scroll = GetNode<RowScroll>("%BagScroll");
        _fact = GetNode<Label>("%Fact");
        _factPanel = GetNode<Control>("%FactPanel");
        _empty = GetNode<Label>("%Empty");
        List.Lit += _ => ShowLit();
    }

    /// <param name="keep">Light the same item as before when the bag still holds it.</param>
    public void Show(ICharacter hero, bool keep)
    {
        string? lit = keep ? LitItem?.Id : null;
        int row = keep ? List.Index : 0;
        _items = FieldItems.Bag(hero);
        int same = _items.ToList().FindIndex(i => i.Id == lit);
        _scroll.Fit(_items.Count, MostRows, RowHeight);
        List.SetRows(_items.Count, Fill, same >= 0 ? same : row);
        _empty.Visible = _items.Count == 0;
        _factPanel.Visible = _items.Count > 0;
        _scroll.Visible = _items.Count > 0;
    }

    private void Fill(PartyRow row, int index)
    {
        var item = _items[index];
        row.Text = item.Name;
        row.CountText = item.Count.ToString();
        row.Icon = Icons.For(item.Id);
        row.Dim = !item.Usable;
    }

    private void ShowLit()
    {
        _fact.Text = LitItem?.Fact ?? "";
        _scroll.Reveal(List.Index);
    }
}
