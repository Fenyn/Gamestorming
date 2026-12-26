using System.Collections.Generic;
using Godot;

namespace Ungilded.UI;

/// <summary>One save slot: its number, where the run stands and when it was saved.</summary>
public partial class SaveSlotRow : PartyRow
{
    private Label _number = null!, _place = null!, _when = null!;

    public string PlaceText => _place.Text;
    public string WhenText => _when.Text;

    public override void _Ready()
    {
        _number = GetNode<Label>("%Number");
        _place = GetNode<Label>("%Place");
        _when = GetNode<Label>("%When");
        base._Ready();
    }

    protected override IEnumerable<(Label Label, string Look)> Words
    {
        get
        {
            yield return (_place, ThemeNames.PartyCount);
            yield return (_when, ThemeNames.PartySmall);
        }
    }

    public void Show(int number, string place, string when)
    {
        (_number.Text, _place.Text, _when.Text) = (number.ToString(), place, when);
        _when.Visible = when.Length > 0;
    }
}
