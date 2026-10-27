using System;
using System.Linq;
using Godot;
using PF2e.Data;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    private Action? _campBack;
    private void SetCampBack(Action action, string label)
    { _campBack = action; _assembly.GetNode<Button>("%Back").Text = label; }
    private static string ArmorName(FreeplayBuild build) => string.IsNullOrEmpty(FreeplayEquipment.ArmorId(build))
        ? "Robes (unarmored)" : RosterFeats.Name(FreeplayEquipment.ArmorId(build));
    private static string OffHandName(FreeplayBuild build) => FreeplayEquipment.OffHandName(FreeplayEquipment.OffHandId(build));

    public void ShowEquipment(string heroId, FreeplayEquipmentSlot slot, bool fromLoadout = false, string? preview = null)
    {
        _selectedHero = heroId;
        var p = Session.Progress; var h = FreeplayRoster.Find(heroId); var build = p.PreviewBuild(heroId);
        var character = PresetCharacters.BuildFreeplay(build, p.StartingLevel);
        string title = slot == FreeplayEquipmentSlot.Weapon ? "Primary weapon" : slot == FreeplayEquipmentSlot.Armor ? "Armor" : "Off hand";
        CampDetail(h.Name, $"{h.Class}   /   {title}"); _assembly.Stage.Focus(heroId);
        Action back = fromLoadout ? () => ShowCharacter(heroId) : ShowCamp;
        SetCampBack(back, fromLoadout ? "Back to loadout" : "Back to party");
        var choices = FreeplayEquipmentChoices.For(h, slot, character, p);
        string equipped = slot == FreeplayEquipmentSlot.Weapon ? build.Weapon
            : slot == FreeplayEquipmentSlot.Armor ? FreeplayEquipment.ArmorId(build) : FreeplayEquipment.OffHandId(build);
        bool occupied = slot == FreeplayEquipmentSlot.OffHand && character.Equipment.MainHandWeapon?.Hands == HandRequirement.TwoHands;
        string selected = preview ?? equipped;
        if (occupied) CampContext(_assembly.Left, "Both hands occupied");
        var group = new ButtonGroup();
        CampBrowseSections(_assembly.Left, choices, choice => choice.CanEquip || choice.Id == equipped && !occupied, choice =>
            _assembly.AddChoice(_assembly.Left, choice.Name, "", choice.Id == equipped && !occupied ? "Equipped" : choice.State,
                choice.Id == selected, group, () => Guard(() => Preview(choice.Id)), acquired: choice.Starter || choice.Access.Owned),
            choice => !choice.Starter && !choice.Access.Owned);
        Preview(selected);
        void Preview(string id)
        {
            selected = id; ClearCampPreview();
            var choice = choices.FirstOrDefault(c => c.Id == id);
            if (choice == null) return;
            CampContext(_assembly.Right, title);
            CampHeading(_assembly.Right, choice.Name);
            if (choice.Starter) CampFields(_assembly.Right, new("Access", "Starting equipment"));
            else CampAccess(_assembly.Right, choice.Access);
            CampFields(_assembly.Right, new("This slot", selected == equipped && !occupied ? "Equipped"
                : choice.CanEquip ? "Available" : "Unavailable"));
            CampRequirements(_assembly.Right, choice.Missing);
            if (occupied)
                Button(_assembly.Right, "Change primary weapon", () => ShowEquipment(heroId, FreeplayEquipmentSlot.Weapon, fromLoadout));
            Button(_assembly.Right, selected == equipped && !occupied ? "Equipped" : "Equip", () =>
            {
                if (!p.Heroes.Contains(heroId) || !choice.CanEquip || selected == equipped) return;
                var replacement = p.PreviewBuild(heroId);
                if (slot == FreeplayEquipmentSlot.Weapon) replacement.Weapon = selected;
                else if (slot == FreeplayEquipmentSlot.Armor) replacement.Armor = selected;
                else replacement.OffHand = selected;
                p.Builds[heroId] = replacement;
                Save(); back();
            }, disabled: !p.Heroes.Contains(heroId) || selected == equipped || !choice.CanEquip);
            _assembly.Right.AddChild(new HSeparator());
            CampEquipmentDetails(_assembly.Right, FreeplayEquipment.IsShieldSelection(selected) ? h.Shield ?? "wooden-shield" : selected,
                slot == FreeplayEquipmentSlot.Armor);
            if (FreeplayEquipment.IsShieldAttachment(selected)) CampEquipmentDetails(_assembly.Right, selected);
        }
    }
}
