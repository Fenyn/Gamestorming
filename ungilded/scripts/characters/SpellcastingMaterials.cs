using System.Linq;
using PF2e.Core;
using PF2e.Equipment;
using PF2e.Utilities;

namespace Ungilded.Characters;

/// <summary>Ordinary starting material for spells that require a physical piece of metal.</summary>
public static class SpellcastingMaterials
{
    public const string IronFragmentId = "spellcasting-iron-fragment";

    public static void Give(ICharacter actor)
    {
        if (actor.Spellcasting == null || ItemRules.Owned(actor).Any(item => item.ItemId == IronFragmentId)) return;
        CarriedItemRules.Add(actor, new ItemInstance(new MiscItemDefinition
        {
            ItemId = IronFragmentId, ItemName = "Iron fragment", IsMetal = true,
            Description = "A small piece of ordinary iron for spellcasting.",
            Traits = new(new[] { new TraitDefinition { TraitId = "metal" } }),
        }));
    }
}
