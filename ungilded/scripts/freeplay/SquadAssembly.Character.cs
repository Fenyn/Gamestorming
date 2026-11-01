using System;
using Godot;

namespace Ungilded.Freeplay;

public partial class SquadAssembly
{
    [Export] public Rect2 EquipmentChoicesBounds { get; set; }
    [Export] public Rect2 EquipmentPreviewBounds { get; set; }
    private Rect2 _rightBounds;
    public event Action<string>? CharacterTabRequested;
    public event Action<int>? CharacterStepRequested;
    public event Action<FreeplayEquipmentSlot>? CharacterSlotRequested;
    public VBoxContainer CombatSummary => GetNode<VBoxContainer>("%CombatSummaryRows");

    private void WireCharacterNavigation()
    {
        _rightBounds = Bounds(GetNode<Control>("%DetailRight"));
        foreach (string tab in new[] { "Equipment", "Feats", "Spellbook", "Stats" })
            GetNode<Button>($"%Tab{tab}").Pressed += () => CharacterTabRequested?.Invoke(tab);
        GetNode<Button>("%PreviousHero").Pressed += () => CharacterStepRequested?.Invoke(-1);
        GetNode<Button>("%NextHero").Pressed += () => CharacterStepRequested?.Invoke(1);
        GetNode<Button>("%SlotWeapon").Pressed += () => CharacterSlotRequested?.Invoke(FreeplayEquipmentSlot.Weapon);
        GetNode<Button>("%SlotArmor").Pressed += () => CharacterSlotRequested?.Invoke(FreeplayEquipmentSlot.Armor);
        GetNode<Button>("%SlotOffHand").Pressed += () => CharacterSlotRequested?.Invoke(FreeplayEquipmentSlot.OffHand);
    }

    private void ResetCharacterLayout()
    {
        GetNode<Control>("%CharacterTabs").Hide();
        GetNode<Control>("%HeroNavigation").Hide();
        GetNode<Control>("%EquipmentSlots").Hide();
        GetNode<Control>("%CombatSummary").Hide();
        SetBounds(GetNode<Control>("%DetailRight"), _rightBounds);
        ClearRows(CombatSummary);
    }

    public void CharacterNavigation(string selected, bool caster, int index, int count)
    {
        GetNode<Control>("%CharacterTabs").Show();
        GetNode<Control>("%HeroNavigation").Visible = index >= 0 && count > 1;
        GetNode<Label>("%HeroIndex").Text = $"{index + 1} / {count}";
        foreach (string tab in new[] { "Equipment", "Feats", "Spellbook", "Stats" })
        {
            var button = GetNode<Button>($"%Tab{tab}");
            button.SetPressedNoSignal(tab == selected);
            button.Disabled = tab == "Spellbook" && !caster;
            if (tab == selected) button.GrabFocus();
        }
        foreach (string name in new[] { "%DetailLeft", "%DetailMiddle", "%DetailRight" })
            GetNode<Control>(name).AnchorTop = EquipmentChoicesBounds.Position.Y;
    }

    public void EquipmentLayout(string weapon, string armor, string offHand, FreeplayEquipmentSlot slot)
    {
        GetNode<Control>("%EquipmentSlots").Show();
        GetNode<Control>("%CombatSummary").Show();
        GetNode<Control>("%DetailMiddle").Hide();
        SetBounds(GetNode<Control>("%DetailLeft"), EquipmentChoicesBounds);
        SetBounds(GetNode<Control>("%DetailRight"), EquipmentPreviewBounds);
        Right.AddThemeConstantOverride("separation", 6);
        PresentSlot("%SlotWeapon", $"Primary weapon\n{weapon}", slot == FreeplayEquipmentSlot.Weapon);
        PresentSlot("%SlotArmor", $"Armor\n{armor}", slot == FreeplayEquipmentSlot.Armor);
        PresentSlot("%SlotOffHand", $"Off hand\n{offHand}", slot == FreeplayEquipmentSlot.OffHand);
    }

    public void FocusEquipmentSlot(FreeplayEquipmentSlot slot)
        => GetNode<Button>(slot == FreeplayEquipmentSlot.Weapon ? "%SlotWeapon"
            : slot == FreeplayEquipmentSlot.Armor ? "%SlotArmor" : "%SlotOffHand").GrabFocus();

    private void PresentSlot(string name, string text, bool selected)
    {
        var button = GetNode<Button>(name);
        button.Text = text;
        button.SetPressedNoSignal(selected);
    }
}
