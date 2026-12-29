using System;
using System.Collections.Generic;
using Godot;
using Ungilded.UI;

namespace Ungilded.Freeplay.Setup;

/// <summary>Asks once before choices become permanent.</summary>
public partial class SetupPrompt : Control
{
    [Export] public float BareHeight { get; set; } = 170;

    private Action? _confirmed;
    private float _fullHeight;
    private Control? _before;

    public override void _Ready()
    {
        _fullHeight = GetNode<Control>("Panel").Size.Y;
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
        Resize(lines.Count > 0 ? _fullHeight : BareHeight);
        Show();
        GetNode<Button>("%Cancel").GrabFocus();
    }

    private void Resize(float height)
    {
        foreach (string name in new[] { "Back", "Panel" })
        {
            var box = GetNode<Control>(name);
            float middle = box.Position.Y + box.Size.Y / 2;
            box.Size = new Vector2(box.Size.X, height);
            box.Position = new Vector2(box.Position.X, middle - height / 2);
        }
    }

    public void Close()
    {
        Hide();
        if (IsInstanceValid(_before) && _before!.IsVisibleInTree()) _before.GrabFocus();
    }
}
