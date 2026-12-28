using System;
using System.Collections.Generic;
using Godot;
using Ungilded.UI;

namespace Ungilded.Freeplay.Setup;

/// <summary>Asks once before choices become permanent.</summary>
public partial class SetupPrompt : Control
{
    private Action? _confirmed;
    private Control? _before;

    public override void _Ready()
    {
        GetNode<Button>("%Cancel").Pressed += Close;
        GetNode<Button>("%Confirm").Pressed += () => { var act = _confirmed; Close(); act?.Invoke(); };
    }

    public void Ask(string title, IReadOnlyList<SetupSection> lines, string confirm, Action confirmed)
    {
        (_confirmed, _before) = (confirmed, GetViewport().GuiGetFocusOwner());
        GetNode<Label>("%PromptTitle").Text = title;
        GetNode<SetupList>("%Lines").Present(lines);
        GetNode<Button>("%Confirm").Text = confirm;
        GetNode<ScrollContainer>("%LineScroll").ScrollVertical = 0;
        Show();
        GetNode<Button>("%Cancel").GrabFocus();
    }

    public void Close()
    {
        Hide();
        if (IsInstanceValid(_before) && _before!.IsVisibleInTree()) _before.GrabFocus();
    }
}
