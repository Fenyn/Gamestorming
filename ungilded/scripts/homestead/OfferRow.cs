using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Homestead;

/// <summary>An amount beside its picture.</summary>
/// <param name="Short">There is less than the offer needs.</param>
public sealed record AmountView(Texture2D? Icon, string Name, string Text, bool Short = false);

/// <summary>A button of an offer.</summary>
public sealed record OfferAct(string Word, bool Works, Action Do);

/// <summary>One line of a page where the farm's goods change hands.</summary>
/// <param name="Note">Stands where the buttons would.</param>
public sealed record OfferView(string Name, string Does, Texture2D? Icon, IReadOnlyList<AmountView> Amounts, IReadOnlyList<OfferAct> Acts, string Note = "");

/// <summary>Draws one offer.</summary>
public partial class OfferRow : PanelContainer
{
    [Export] public PackedScene AmountScene { get; set; } = null!;
    [Export] public PackedScene ActScene { get; set; } = null!;
    [Export] public StringName ShortVariation { get; set; } = "";

    public IReadOnlyList<Button> Acts { get; private set; } = Array.Empty<Button>();

    /// <summary>A button was pressed and did its work.</summary>
    public event Action? Done;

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
            chip.GetNode<TextureRect>("%Icon").Texture = amount.Icon;
            var text = chip.GetNode<Label>("%Text");
            text.Text = amount.Text;
            if (amount.Short) text.ThemeTypeVariation = ShortVariation;
            GetNode<Control>("%Amounts").AddChild(chip);
        }
        Acts = view.Acts.Select(act =>
        {
            var button = ActScene.Instantiate<Button>();
            (button.Text, button.Disabled) = (act.Word, !act.Works);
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
