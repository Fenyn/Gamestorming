using System.Linq;
using Godot;
using Ungilded.UI;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    public void ShowBlueprints() => ShowBlueprintChoices(false);

    private void ShowBlueprintChoices(bool armor, string? selectedId = null)
    {
        var p = Session.Progress;
        CampDetail("Starting blueprints", $"{p.Blueprints.Count + p.ArmorBlueprints.Count} unlocked", true);
        CampHeading(_assembly.Left, "Equipment types");
        var categories = new ButtonGroup();
        var weapons = FreeplayEquipment.Blueprints.Where(b => b.Level <= p.StartingLevel).ToArray();
        var armors = FreeplayEquipment.ArmorBlueprints.Where(b => b.Level <= p.StartingLevel).ToArray();
        _assembly.AddChoice(_assembly.Left, "Weapons", $"{weapons.Count(b => p.Blueprints.Contains(b.Id))} / {weapons.Length} unlocked",
            "", !armor, categories, () => ShowBlueprintChoices(false));
        _assembly.AddChoice(_assembly.Left, "Armor", $"{armors.Count(b => p.ArmorBlueprints.Contains(b.Id))} / {armors.Length} unlocked",
            "", armor, categories, () => ShowBlueprintChoices(true));
        var choices = armor
            ? armors
                .Select(b => (b.Id, b.Name, b.Level, Owned: p.ArmorBlueprints.Contains(b.Id))).ToArray()
            : weapons
                .Select(b => (b.Id, b.Name, b.Level, Owned: p.Blueprints.Contains(b.Id))).OrderBy(b => b.Name).ToArray();
        var selected = choices.FirstOrDefault(b => b.Id == selectedId);
        if (selected.Id == null) selected = choices.FirstOrDefault(b => b.Owned);
        if (selected.Id == null && choices.Length > 0) selected = choices[0];
        CampContext(_assembly.Middle, $"{choices.Length} blueprints");
        var group = new ButtonGroup();
        CampBrowseSections(_assembly.Middle, choices, blueprint => blueprint.Owned, blueprint =>
        {
            var access = FreeplayAccess.Blueprint(blueprint.Owned);
            _assembly.AddChoice(_assembly.Middle, blueprint.Name, $"Level {blueprint.Level}", access.Status,
                blueprint.Id == selected.Id, group, () => Guard(() => Preview(blueprint.Id)), acquired: blueprint.Owned);
        }, blueprint => !blueprint.Owned, availableHeading: "Unlocked");
        if (selected.Id != null) Preview(selected.Id);
        void Preview(string id)
        {
            var blueprint = choices.First(b => b.Id == id);
            ClearCampPreview();
            CampHeading(_assembly.Right, blueprint.Name);
            CampAccess(_assembly.Right, FreeplayAccess.Blueprint(blueprint.Owned));
            CampFields(_assembly.Right, new("Use", "Starting equipment"), new DetailFieldValue("Starting level", blueprint.Level.ToString()));
            var source = CampContext(_assembly.Right, "Treasure / Boss victory");
            source.TooltipText = "Treasure and boss victories each grant one random undiscovered weapon or armor blueprint. A blueprint does not equip the item.";
            _assembly.Right.AddChild(new HSeparator());
            CampEquipmentDetails(_assembly.Right, id);
        }
    }
}
