using System.Linq;
using PF2e.Core;
using Ungilded.Content;
using Ungilded.Freeplay;

namespace Ungilded.UI;

/// <summary>Equipment: choose a slot, then what goes in it. The choice closes when it is made.</summary>
public partial class PartyMenu
{
    public PartyEquipmentPage Equipment { get; private set; } = null!;

    private void WireEquipment()
    {
        Equipment = GetNode<PartyEquipmentPage>("%EquipmentPage");
        Equipment.Header.KeyClicked += OnKey;
        Equipment.Slots.Lit += _ => ShowHints();
        Equipment.Choices.Lit += _ => ShowHints();
        Equipment.Slots.Chosen += _ => BeginEquip();
        Equipment.Choices.Chosen += _ => Equip();
    }

    private void ShowGear(bool keep, bool roll)
    {
        Equipment.Choosing = false;
        Equipment.Header.Show(Party.Select(h => h.Name).ToList(), Stage.Index);
        Equipment.Show(Stage.Pointed, Party, keep, roll);
    }

    private void BeginEquip()
    {
        if (Page == PartyPage.Equip) EndEquip();
        if (!Equipment.CanChange) return;
        Page = PartyPage.Equip;
        Equipment.Choosing = true;
        ShowHints();
    }

    private void Equip()
    {
        if (Equipment.LitChoice is not { } choice) return;
        FieldGear.Equip(Stage.Pointed, Equipment.LitSlot, choice);
        OwnHeroHands.Show(Stage.Pointed);
        PartyChanged?.Invoke();
        EndEquip();
        Stage.Figures[Stage.Index].React();
    }

    private void EndEquip()
    {
        Page = PartyPage.Equipment;
        ShowGear(keep: true, roll: true);
        ShowHints();
    }
}
