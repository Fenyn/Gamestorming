using Godot;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <summary>One thing an offer costs, or the price it brings.</summary>
public partial class NeedRow : HBoxContainer
{
    public void Present(AmountView amount)
    {
        GetNode<TextureRect>("%Icon").Texture = amount.Icon;
        GetNode<Label>("%Name").Text = amount.Name;
        var have = GetNode<Label>("%Have");
        have.Text = amount.Have;
        if (amount.Short) have.ThemeTypeVariation = ThemeNames.PartyNumberShort;
        GetNode<Label>("%Need").Text = amount.Need.Length > 0 ? amount.Need : amount.Text;
    }
}
