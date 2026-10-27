using Godot;

namespace Ungilded.Freeplay;

/// <summary>The active spell rank's assignment strip.</summary>
public partial class SpellbookSlotBar : PanelContainer
{
    public HBoxContainer Slots => GetNode<HBoxContainer>("%SpellSlots");
    public ScrollContainer Scroll => GetNode<ScrollContainer>("%SlotScroll");

    public void Present(string title, string context)
    {
        GetNode<Label>("%SlotBarTitle").Text = title;
        GetNode<Label>("%SlotBarContext").Text = context;
        Visible = true;
    }

    public void Clear()
    {
        Visible = false;
        Scroll.ScrollHorizontal = 0;
        foreach (var child in Slots.GetChildren())
        {
            Slots.RemoveChild(child);
            child.QueueFree();
        }
    }
}
