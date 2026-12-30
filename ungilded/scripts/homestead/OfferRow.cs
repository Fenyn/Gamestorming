using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <summary>An amount beside its picture.</summary>
/// <param name="Short">There is less than the offer needs.</param>
/// <param name="Have">What the player has of a cost. Empty for a price they get.</param>
/// <param name="Need">What the offer costs.</param>
public sealed record AmountView(Texture2D? Icon, string Name, string Text, bool Short = false, string Have = "", string Need = "");

/// <summary>A button of an offer.</summary>
public sealed record OfferAct(string Word, bool Works, Action Do);

/// <summary>One line of a page where the farm's goods change hands.</summary>
/// <param name="Note">Stands where the buttons would.</param>
/// <param name="Key">Tells the offer from the others when its name can change.</param>
public sealed record OfferView(string Name, string Does, Texture2D? Icon, IReadOnlyList<AmountView> Amounts, IReadOnlyList<OfferAct> Acts, string Note = "", string Key = "")
{
    public string Id => Key.Length > 0 ? Key : Name;
}

/// <summary>Draws one offer.</summary>
public partial class OfferRow : PanelContainer
{
    [Export] public PackedScene AmountScene { get; set; } = null!;
    [Export] public PackedScene ActScene { get; set; } = null!;
    [Export] public StringName ShortVariation { get; set; } = "";

    /// <summary>The look of a button that can't be used.</summary>
    [Export] public StringName OffVariation { get; set; } = "";

    public IReadOnlyList<Button> Acts { get; private set; } = Array.Empty<Button>();

    /// <summary>A button was pressed and did its work.</summary>
    public event Action? Done;

    /// <summary>Put the amounts of rows under each other, with buttons of one width.</summary>
    public void Align(float words, float act)
    {
        var name = GetNode<Control>("%Words");
        (name.CustomMinimumSize, name.SizeFlagsHorizontal) = (new(words, 0), SizeFlags.Fill);
        var amounts = GetNode<BoxContainer>("%Amounts");
        (amounts.SizeFlagsHorizontal, amounts.Alignment) = (SizeFlags.ExpandFill, BoxContainer.AlignmentMode.Begin);
        foreach (var button in Acts) button.CustomMinimumSize = new(act, 0);
    }

    public void Show(OfferView view)
    {
        GetNode<Label>("%Name").Text = view.Name;
        var does = GetNode<Label>("%Does");
        (does.Text, does.Visible) = (view.Does, view.Does.Length > 0);
        var icon = GetNode<TextureRect>("%Icon");
        (icon.Texture, icon.Visible) = (view.Icon, view.Icon != null);
        var note = GetNode<Label>("%Note");
        (note.Text, note.Visible) = (view.Note, view.Note.Length > 0);
        foreach (var amount in view.Amounts)
        {
            var chip = AmountScene.Instantiate<Control>();
            chip.TooltipText = amount.Name;
            var picture = chip.GetNode<TextureRect>("%Icon");
            (picture.Texture, picture.Visible) = (amount.Icon, amount.Icon != null);
            var text = chip.GetNode<Label>("%Text");
            text.Text = amount.Text;
            if (amount.Short) text.ThemeTypeVariation = ShortVariation;
            if (amount.Need.Length > 0)
            {
                text.Hide();
                var pair = chip.GetNode<Control>("%Pair");
                var have = pair.GetNode<Label>("%Have");
                (have.Text, pair.GetNode<Label>("%Need").Text) = (amount.Have, amount.Need);
                if (amount.Short) have.ThemeTypeVariation = ThemeNames.PartyNumberShort;
                pair.Show();
            }
            GetNode<Control>("%Amounts").AddChild(chip);
        }
        GetNode<Control>("%CostWords").Visible = view.Amounts.Any(amount => amount.Need.Length > 0);
        Acts = view.Acts.Select(act =>
        {
            var button = ActScene.Instantiate<Button>();
            (button.Text, button.Disabled) = (act.Word, !act.Works);
            if (!act.Works) button.ThemeTypeVariation = OffVariation;
            UiFocus.FollowMouse(button);
            button.Pressed += () =>
            {
                act.Do();
                Done?.Invoke();
            };
            GetNode<Control>("%Acts").AddChild(button);
            return button;
        }).ToList();
    }
}
