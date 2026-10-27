using System.Linq;
using Godot;
using PF2e.Data;
using PF2e.Import;
using Ungilded.Presets;
using Ungilded.UI;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    private void CampEquipmentDetails(Node parent, string id, bool unarmored = false)
    {
        var item = string.IsNullOrEmpty(id) ? null : FreeplayEquipment.ArmorItem(id) ?? GameDataLoader.FindEquipment(id);
        if (item?.IsWeapon == true)
        {
            var weapon = item.ToWeaponDefinition();
            CampTags(parent, item.Traits.Select(RosterFeats.Name), weapon.Category.ToString(), weapon.Group.ToString());
            parent.AddChild(new HSeparator());
            CampEquipmentFields(parent, new("Damage", $"{weapon.DamageDice} {weapon.DamageType}"));
            CampEquipmentFields(parent,
                new("Hands", weapon.Hands == HandRequirement.TwoHands ? "Two hands" : "One hand"),
                new DetailFieldValue("Range", weapon.RangeFeet > 0 ? $"{weapon.RangeFeet} ft" : ""));
        }
        else if (item?.IsArmor == true)
        {
            var armor = item.ToArmorDefinition();
            CampTags(parent, item.Traits.Select(RosterFeats.Name), $"{armor.Category} armor");
            parent.AddChild(new HSeparator());
            CampEquipmentFields(parent, new("AC bonus", $"+{armor.ACBonus}"),
                new DetailFieldValue("Dexterity cap", $"+{armor.DexCap}"));
            parent.AddChild(new HSeparator());
            CampEquipmentFields(parent, new("Strength modifier", $"{armor.StrengthModRequired:+0;-0;0}"),
                new("Check penalty", armor.CheckPenalty.ToString()), new("Speed penalty", $"{armor.SpeedPenalty} ft"));
        }
        else if (item?.IsShield == true)
        {
            var shield = item.ToShieldDefinition();
            CampTags(parent, item.Traits.Select(RosterFeats.Name));
            parent.AddChild(new HSeparator());
            CampEquipmentFields(parent, new("Raised AC", $"+{shield.ACBonus}"));
            CampEquipmentFields(parent, new("Hardness", shield.Hardness.ToString()), new DetailFieldValue("HP", shield.MaxHP.ToString()));
        }
        else if (unarmored && string.IsNullOrEmpty(id))
        {
            CampTags(parent, [], "Unarmored");
            parent.AddChild(new HSeparator());
            CampEquipmentFields(parent, new("AC bonus", "+0"));
        }
        else if (!string.IsNullOrEmpty(id)) CampContext(parent, "Equipment data unavailable");
    }

    private void CampTags(Node parent, System.Collections.Generic.IEnumerable<string> tags, params string[] categories)
    {
        var list = TagListScene.Instantiate<TagList>();
        parent.AddChild(list);
        list.Present(tags, categories);
    }
}
