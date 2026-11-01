using Godot;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;
using Ungilded.Presets;
using Ungilded.UI;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    [Export] public PackedScene CharacterStatSectionScene { get; set; } = null!;
    [Export] public PackedScene DetailDividerScene { get; set; } = null!;
    [Export] public PackedScene EquipmentComparisonRowScene { get; set; } = null!;
    [Export] public PackedScene CharacterFieldGroupScene { get; set; } = null!;
    private string _characterTab = "Equipment";
    private FreeplayEquipmentSlot _characterSlot = FreeplayEquipmentSlot.Weapon;

    private void WireCharacterEditor()
    {
        _assembly.CharacterTabRequested += tab => Guard(() => OpenCharacterTab(_selectedHero, tab));
        _assembly.CharacterSlotRequested += slot => Guard(() =>
        {
            ShowEquipment(_selectedHero, slot);
            _assembly.FocusEquipmentSlot(slot);
        });
        _assembly.CharacterStepRequested += step => Guard(() =>
        {
            var party = Session.Progress.Party;
            int index = party.IndexOf(_selectedHero);
            if (index < 0 || party.Count == 0) return;
            OpenCharacterTab(party[(index + step + party.Count) % party.Count], _characterTab);
            _assembly.GetNode<Button>(step < 0 ? "%PreviousHero" : "%NextHero").GrabFocus();
        });
    }

    public void ShowCharacter(string heroId) => ShowEquipment(heroId, FreeplayEquipmentSlot.Weapon);

    private void OpenCharacterTab(string heroId, string tab)
    {
        switch (tab)
        {
            case "Feats": ShowCharacterFeats(heroId); break;
            case "Stats": ShowCharacterStats(heroId); break;
            case "Spellbook":
                var hero = PresetCharacters.BuildFreeplay(Session.Progress.PreviewBuild(heroId), Session.Progress.StartingLevel);
                if (hero.Spellcasting != null) ShowSpellbook(heroId);
                else ShowCharacter(heroId);
                break;
            default: ShowEquipment(heroId, _characterSlot); break;
        }
    }

    private void CharacterNavigation(string heroId, string tab, PF2eCharacter character)
    {
        _characterTab = tab;
        _assembly.CharacterNavigation(tab, character.Spellcasting != null,
            Session.Progress.Party.IndexOf(heroId), Session.Progress.Party.Count);
    }

    public void ShowCharacterStats(string heroId)
    {
        _selectedHero = heroId;
        var p = Session.Progress;
        var character = PresetCharacters.BuildFreeplay(p.PreviewBuild(heroId), p.StartingLevel);
        CampDetail(character.Name, $"{FreeplayRoster.Find(heroId).Class}   /   Level {p.StartingLevel}");
        _assembly.Stage.Focus(heroId);
        CharacterNavigation(heroId, "Stats", character);
        _assembly.Left.AddThemeConstantOverride("separation", 10);
        CampHeading(_assembly.Left, "Combat stats");
        CharacterCombatStats(_assembly.Left, character);
        CharacterFields(CharacterSection(_assembly.Left, "Saving throws"),
            new DetailFieldValue("Fortitude", Signed(StatsCalculator.CalculateSave(character, SavingThrow.Fortitude))),
            new DetailFieldValue("Reflex", Signed(StatsCalculator.CalculateSave(character, SavingThrow.Reflex))),
            new DetailFieldValue("Will", Signed(StatsCalculator.CalculateSave(character, SavingThrow.Will))));
        CampStats(CharacterSection(_assembly.Right, "Attributes"), character);
        var proficiencies = CharacterSection(_assembly.Right, "Armor proficiencies");
        foreach (ArmorCategory tier in System.Enum.GetValues<ArmorCategory>())
            CharacterFields(proficiencies, new(tier.ToString(), FreeplayEquipment.ArmorProficiency(character, tier).ToString()));
    }

    private VBoxContainer CharacterSection(Node parent, string title = "")
    {
        var panel = CharacterStatSectionScene.Instantiate<PanelContainer>();
        parent.AddChild(panel);
        var rows = panel.GetNode<VBoxContainer>("%SectionRows");
        if (title.Length > 0) CampContext(rows, title).ThemeTypeVariation = "StatSectionHeading";
        return rows;
    }

    private void CharacterDivider(Node parent) => parent.AddChild(DetailDividerScene.Instantiate<Control>());

    private void CharacterFields(Node parent, Ungilded.UI.DetailFieldValue first, params Ungilded.UI.DetailFieldValue[] fields)
        => CampFieldsFrom(CharacterFieldGroupScene, parent, first, fields);

    private static string Signed(int value) => value.ToString("+0;-0;0");

    private void CharacterCombatStats(Node parent, PF2eCharacter character, bool full = true)
    {
        CharacterFields(CharacterSection(parent, full ? "Vitals" : ""), new DetailFieldValue("HP", character.Health.MaxHP.ToString()),
            new DetailFieldValue("AC", StatsCalculator.CalculateAC(character).ToString()),
            new DetailFieldValue("Speed", $"{StatsCalculator.GetEffectiveSpeed(character)} ft"));
        if (character.Spellcasting != null)
            CharacterFields(CharacterSection(parent, full ? "Spellcasting" : ""), new DetailFieldValue("Spell attack", Signed(StatsCalculator.CalculateSpellAttack(character))),
                new DetailFieldValue("Spell DC", StatsCalculator.CalculateSpellDC(character).ToString()));
        if (full || character.Spellcasting == null)
        {
            var weapon = WeaponAttackCalculator.ResolveWeapon(character);
            CharacterFields(CharacterSection(parent, full ? "Weapon" : ""), new DetailFieldValue("Attack", Signed(WeaponAttackCalculator.CalculateAttackBonus(character, weapon))),
                new DetailFieldValue("Weapon dice", $"{weapon.GetEffectiveDamageDice()} {weapon.DamageType}"));
        }
    }

    private void ComparisonRow(string field, string current, string preview, bool heading = false, int change = 0)
    {
        var row = EquipmentComparisonRowScene.Instantiate<EquipmentComparisonRow>();
        _assembly.Right.AddChild(row);
        row.Present(field, current, preview, heading, change);
        if (field == "Weapon dice") row.TooltipText = "Base weapon dice. Color compares average rolls; ability modifiers and conditional damage are not included.";
    }

    private void EquipmentComparison(PF2eCharacter current, PF2eCharacter candidate, FreeplayEquipmentSlot slot)
    {
        ComparisonRow("", "Current", "Preview", heading: true);
        CharacterDivider(_assembly.Right);
        if (slot != FreeplayEquipmentSlot.Armor)
        {
            var oldWeapon = slot == FreeplayEquipmentSlot.OffHand ? current.Equipment.OffHandWeapon : current.Equipment.MainHandWeapon;
            var newWeapon = slot == FreeplayEquipmentSlot.OffHand ? candidate.Equipment.OffHandWeapon : candidate.Equipment.MainHandWeapon;
            string Attack(PF2eCharacter actor, PF2e.Equipment.WeaponInstance? weapon) => weapon == null ? "-"
                : Signed(WeaponAttackCalculator.CalculateAttackBonus(actor, weapon));
            if (oldWeapon != null || newWeapon != null)
            {
                ComparisonRow("Attack", Attack(current, oldWeapon), Attack(candidate, newWeapon), change:
                    oldWeapon == null || newWeapon == null ? 0 : WeaponAttackCalculator.CalculateAttackBonus(candidate, newWeapon)
                        .CompareTo(WeaponAttackCalculator.CalculateAttackBonus(current, oldWeapon)));
                ComparisonRow("Weapon dice", oldWeapon?.GetEffectiveDamageDice().ToString() ?? "-", newWeapon?.GetEffectiveDamageDice().ToString() ?? "-", change:
                    oldWeapon == null || newWeapon == null ? 0 : newWeapon.GetEffectiveDamageDice().GetAverage()
                        .CompareTo(oldWeapon.GetEffectiveDamageDice().GetAverage()));
                ComparisonRow("Type", oldWeapon?.DamageType.ToString() ?? "-", newWeapon?.DamageType.ToString() ?? "-");
                CharacterDivider(_assembly.Right);
            }
        }
        ComparisonRow("AC", StatsCalculator.CalculateAC(current).ToString(), StatsCalculator.CalculateAC(candidate).ToString(), change:
            StatsCalculator.CalculateAC(candidate).CompareTo(StatsCalculator.CalculateAC(current)));
        ComparisonRow("Speed", $"{StatsCalculator.GetEffectiveSpeed(current)} ft", $"{StatsCalculator.GetEffectiveSpeed(candidate)} ft", change:
            StatsCalculator.GetEffectiveSpeed(candidate).CompareTo(StatsCalculator.GetEffectiveSpeed(current)));
        if (candidate.Equipment.MainHandWeapon?.Hands == HandRequirement.TwoHands)
            CampContext(_assembly.Right, "Both hands occupied");
    }
}
