using Godot;
using System.Linq;
using PF2e.Core;
using Ungilded.UI;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    private void CampFields(Node parent, DetailFieldValue first, params DetailFieldValue[] fields)
        => CampFieldsFrom(DetailFieldGroupScene, parent, first, fields);

    private void CampEquipmentFields(Node parent, DetailFieldValue first, params DetailFieldValue[] fields)
        => CampFieldsFrom(EquipmentFieldGroupScene, parent, first, fields);

    private static void CampFieldsFrom(PackedScene scene, Node parent, DetailFieldValue first, DetailFieldValue[] fields)
    {
        var group = scene.Instantiate<DetailFieldGroup>();
        group.Present(fields.Prepend(first));
        parent.AddChild(group);
    }

    private void CampStats(Node parent, PF2eCharacter character)
    {
        parent.AddChild(new HSeparator());
        CampFields(parent, new("HP", character.Health.MaxHP.ToString()));
        parent.AddChild(new HSeparator());
        CampFields(parent,
            new("STR", character.Stats.Strength.ToString()),
            new("DEX", character.Stats.Dexterity.ToString()),
            new("CON", character.Stats.Constitution.ToString()),
            new("INT", character.Stats.Intelligence.ToString()),
            new("WIS", character.Stats.Wisdom.ToString()),
            new("CHA", character.Stats.Charisma.ToString()));
    }
}
