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

    public void ShowEquipment(string heroId, FreeplayEquipmentSlot slot, bool fromLoadout = false, string? preview = null, bool focusEquipped = false)
    {
        _selectedHero = heroId;
        _characterSlot = slot;
        var p = Session.Progress; var h = FreeplayRoster.Find(heroId); var build = p.PreviewBuild(heroId);
        var character = PresetCharacters.BuildFreeplay(build, p.StartingLevel);
        string title = slot == FreeplayEquipmentSlot.Weapon ? "Primary weapon" : slot == FreeplayEquipmentSlot.Armor ? "Armor" : "Off hand";
        CampDetail(h.Name, $"{h.Class}   /   {title}"); _assembly.Stage.Focus(heroId);
        Action back = fromLoadout ? () => ShowCharacterFeats(heroId) : ShowCamp;
        CharacterNavigation(heroId, "Equipment", character);
        _assembly.EquipmentLayout(RosterFeats.Name(build.Weapon), ArmorName(build),
            character.Equipment.MainHandWeapon?.Hands == HandRequirement.TwoHands ? "Two hands" : OffHandName(build), slot);
        _assembly.GetNode<Button>("%SlotWeapon").Icon = _assembly.ItemIcon(build.Weapon);
        _assembly.GetNode<Button>("%SlotArmor").Icon = _assembly.ItemIcon(FreeplayEquipment.ArmorId(build));
        _assembly.GetNode<Button>("%SlotOffHand").Icon = character.Equipment.MainHandWeapon?.Hands == HandRequirement.TwoHands ? null
            : _assembly.ItemIcon(character.Equipment.HasShieldEquipped ? h.Shield ?? "wooden-shield" : FreeplayEquipment.OffHandId(build));
        CampHeading(_assembly.CombatSummary, "Combat stats");
        CharacterCombatStats(_assembly.CombatSummary, character, full: false);
        SetCampBack(back, fromLoadout ? "Back to loadout" : "Back to party");
        var choices = FreeplayEquipmentChoices.For(h, slot, character, p);
        string equipped = slot == FreeplayEquipmentSlot.Weapon ? build.Weapon
            : slot == FreeplayEquipmentSlot.Armor ? FreeplayEquipment.ArmorId(build) : FreeplayEquipment.OffHandId(build);
        bool occupied = slot == FreeplayEquipmentSlot.OffHand && character.Equipment.MainHandWeapon?.Hands == HandRequirement.TwoHands;
        string selected = preview ?? equipped;
        if (occupied) CampContext(_assembly.Left, "Both hands occupied");
        var group = new ButtonGroup();
        AssemblyChoice? equippedRow = null;
        foreach (var choice in choices.OrderBy(choice => choice.CanEquip || choice.Id == equipped && !occupied ? 0
            : !choice.Starter && !choice.Access.Owned ? 2 : 1))
        {
            var row = _assembly.AddChoice(_assembly.Left, choice.Name, "", choice.Id == equipped && !occupied ? "Equipped" : choice.State,
                choice.Id == selected, group, () => Guard(() => Preview(choice.Id)), acquired: choice.Starter || choice.Access.Owned);
            if (choice.Id == equipped) equippedRow = row;
        }
        Preview(selected);
        if (focusEquipped) equippedRow?.GrabFocus();
        void Preview(string id)
        {
            selected = id; ClearCampPreview();
            var choice = choices.FirstOrDefault(c => c.Id == id);
            if (choice == null) return;
            CampContext(_assembly.Right, title);
            var candidateBuild = p.PreviewBuild(heroId);
            if (slot == FreeplayEquipmentSlot.Weapon) candidateBuild.Weapon = selected;
            else if (slot == FreeplayEquipmentSlot.Armor) candidateBuild.Armor = selected;
            else candidateBuild.OffHand = selected;
            CampHeading(_assembly.Right, choice.Name);
            if (!choice.Starter && !choice.Access.Owned) CampAccess(_assembly.Right, choice.Access);
            CampRequirements(_assembly.Right, choice.Missing);
            if (choice.CanEquip || selected == equipped)
            {
                var candidate = PresetCharacters.BuildFreeplay(candidateBuild, p.StartingLevel);
                EquipmentComparison(character, candidate, slot);
            }
            if (occupied)
                Button(_assembly.Right, "Change primary weapon", () => ShowEquipment(heroId, FreeplayEquipmentSlot.Weapon, fromLoadout));
            var equip = Button(_assembly.Right, selected == equipped && !occupied ? "Equipped" : "Equip", () =>
            {
                if (!p.Heroes.Contains(heroId) || !choice.CanEquip || selected == equipped) return;
                var replacement = p.PreviewBuild(heroId);
                if (slot == FreeplayEquipmentSlot.Weapon) replacement.Weapon = selected;
                else if (slot == FreeplayEquipmentSlot.Armor) replacement.Armor = selected;
                else replacement.OffHand = selected;
                p.Builds[heroId] = replacement;
                Save(); ShowEquipment(heroId, slot, fromLoadout, focusEquipped: true);
            }, disabled: !p.Heroes.Contains(heroId) || selected == equipped || !choice.CanEquip);
            equip.ThemeTypeVariation = "AccentButton";
            var detailsPanel = CharacterStatSectionScene.Instantiate<PanelContainer>();
            detailsPanel.Visible = false;
            var toggle = Button(_assembly.Right, "Item details", () => detailsPanel.Visible = !detailsPanel.Visible);
            toggle.ToggleMode = true;
            _assembly.Right.AddChild(detailsPanel);
            var details = detailsPanel.GetNode<VBoxContainer>("%SectionRows");
            CampEquipmentDetails(details, FreeplayEquipment.IsShieldSelection(selected) ? h.Shield ?? "wooden-shield" : selected,
                slot == FreeplayEquipmentSlot.Armor);
            if (FreeplayEquipment.IsShieldAttachment(selected)) CampEquipmentDetails(details, selected);
        }
    }
}
