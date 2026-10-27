using System;
using Godot;

namespace Ungilded.Freeplay;

public partial class SquadCard : VBoxContainer
{
    public event Action? EditRequested;
    public event Action? ReplaceRequested;
    public event Action<FreeplayEquipmentSlot>? EquipmentRequested;
    public event Action? SpellbookRequested;
    public override void _Ready()
    {
        GetNode<Button>("%Weapon").Pressed += () => EquipmentRequested?.Invoke(FreeplayEquipmentSlot.Weapon);
        GetNode<Button>("%ArmorPanel").Pressed += () => EquipmentRequested?.Invoke(FreeplayEquipmentSlot.Armor);
        GetNode<Button>("%OffHandPanel").Pressed += () => EquipmentRequested?.Invoke(FreeplayEquipmentSlot.OffHand);
        GetNode<Button>("%Spellbook").Pressed += () => SpellbookRequested?.Invoke();
        GetNode<Button>("%Identity").Pressed += () => EditRequested?.Invoke();
        GetNode<Button>("%Replace").Pressed += () => ReplaceRequested?.Invoke();
    }
    public void Present(string name, string role, string weapon, string armor, string offHand, int level, int hp, bool caster)
    {
        GetNode<Button>("%Weapon").Text = weapon + "\nPrimary weapon";
        GetNode<Label>("%Armor").Text = armor;
        GetNode<Label>("%Armor").TooltipText = armor;
        GetNode<Label>("%OffHand").Text = offHand;
        GetNode<Label>("%OffHand").TooltipText = offHand;
        GetNode<Label>("%Rank").Text = $"Level {level}   /   {role}";
        GetNode<Label>("%HeroName").Text = name;
        GetNode<Label>("%Health").Text = $"+  {hp} HP";
        GetNode<Button>("%Spellbook").Visible = caster;
    }
    public void Empty(int slot)
    {
        GetNode<Button>("%Weapon").Text = "No weapon";
        GetNode<Button>("%Weapon").Disabled = true;
        GetNode<Button>("%ArmorPanel").Disabled = true;
        GetNode<Button>("%OffHandPanel").Disabled = true;
        GetNode<Button>("%Spellbook").Visible = false;
        GetNode<Label>("%Armor").Text = "-";
        GetNode<Label>("%OffHand").Text = "-";
        GetNode<Label>("%Rank").Text = $"Slot {slot + 1}";
        GetNode<Label>("%HeroName").Text = "Add character";
        GetNode<Button>("%Identity").Pressed += () => ReplaceRequested?.Invoke();
        GetNode<Label>("%Health").Text = "Vacant";
        GetNode<ProgressBar>("%HealthBar").Value = 0;
    }
}
