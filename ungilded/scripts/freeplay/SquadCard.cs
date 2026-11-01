using System;
using Godot;

namespace Ungilded.Freeplay;

public partial class SquadCard : VBoxContainer
{
    public event Action? EditRequested;
    public event Action? ReadinessRequested;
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
        GetNode<Button>("%Readiness").Pressed += () => ReadinessRequested?.Invoke();
        GetNode<Button>("%Edit").Pressed += () => EditRequested?.Invoke();
        GetNode<Button>("%Replace").Pressed += () => ReplaceRequested?.Invoke();
    }
    public void Present(string name, string role, string weapon, string armor, string offHand, int level, int hp, bool caster, int unassigned = 0)
    {
        GetNode<Label>("%WeaponName").Text = weapon;
        GetNode<Button>("%Weapon").TooltipText = $"Primary weapon: {weapon}";
        GetNode<Button>("%Readiness").Text = unassigned == 0 ? "" : $"{unassigned} feat{(unassigned == 1 ? "" : "s")} unassigned";
        GetNode<Button>("%Readiness").Disabled = unassigned == 0;
        GetNode<Button>("%Readiness").TooltipText = unassigned == 0 ? "" : "Choose an unassigned feat";
        GetNode<Label>("%Armor").Text = armor;
        GetNode<Button>("%ArmorPanel").TooltipText = armor;
        GetNode<Label>("%OffHand").Text = offHand;
        GetNode<Button>("%OffHandPanel").TooltipText = offHand;
        GetNode<Label>("%Rank").Text = $"{role} / Level {level}";
        GetNode<Label>("%HeroName").Text = name;
        GetNode<Label>("%Health").Text = $"{hp} HP";
        GetNode<Button>("%Spellbook").Visible = caster;
    }
    public void PresentIcons(Texture2D? weapon, Texture2D? armor, Texture2D? offHand)
    {
        GetNode<TextureRect>("%WeaponIcon").Texture = weapon;
        GetNode<TextureRect>("%ArmorIcon").Texture = armor;
        GetNode<TextureRect>("%OffHandIcon").Texture = offHand;
    }
    public void Empty(int slot)
    {
        GetNode<Label>("%WeaponName").Text = "No weapon";
        GetNode<Button>("%Readiness").Disabled = true;
        GetNode<Button>("%Edit").Disabled = true;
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
