using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Content;

namespace Ungilded.UI;

/// <summary>What the party can do between fights: a row for each action, and below it the lit one's numbers.</summary>
public partial class PartyActionsPage : VBoxContainer
{
    [Export] public ItemIconCatalog Icons { get; set; } = null!;
    [Export] public PackedScene NumberScene { get; set; } = null!;
    /// <summary>The mark on the plate of a hero who has had the lit action.</summary>
    [Export] public string TreatedText { get; set; } = "";

    private VBoxContainer _numbers = null!;
    private IReadOnlyList<FieldAction> _actions = new List<FieldAction>();

    public PartyRowList List { get; private set; } = null!;
    public FieldAction? LitAction => List.Index < _actions.Count ? _actions[List.Index] : null;
    public IReadOnlyList<string> Lines => _numbers.GetChildren().OfType<GearNumberRow>().Select(r => $"{r.Label} {r.Shown}").ToList();

    public override void _Ready()
    {
        List = GetNode<PartyRowList>("%ActionRows");
        _numbers = GetNode<VBoxContainer>("%Numbers");
        List.Lit += _ => ShowLit();
    }

    /// <param name="keep">Leave the lit row where it is.</param>
    public void Show(IReadOnlyList<FieldAction> actions, bool keep = false)
    {
        _actions = actions;
        List.SetRows(actions.Count, Fill, keep ? List.Index : 0);
    }

    private void Fill(PartyRow row, int index)
    {
        var action = _actions[index];
        (row.Text, row.Icon, row.Dim, row.CountText) = (action.Name, Icons.For(action.Id), !action.Ready, $"{action.Uses}");
        ((PartyActionRow)row).Rule = action.Rule;
    }

    private void ShowLit()
    {
        foreach (var old in _numbers.GetChildren())
        {
            _numbers.RemoveChild(old);
            old.QueueFree();
        }
        foreach (var (label, value) in LitAction?.Numbers ?? new List<(string, string)>())
        {
            var row = NumberScene.Instantiate<GearNumberRow>();
            _numbers.AddChild(row);
            row.ShowValue(label, value, roll: false);
        }
    }
}
