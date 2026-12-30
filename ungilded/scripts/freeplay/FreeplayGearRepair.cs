using System;
using System.Linq;
using PF2e.Equipment;
using PF2e.Import;

namespace Ungilded.Freeplay;

/// <summary>Takes the shields, runes and lights the game no longer has out of what heroes carry, on a trip and between trips, and leaves
/// the rest. A carried weapon the game no longer has becomes a dagger in <see cref="FreeplayWeaponInventory.Restore(PF2e.Core.PF2eCharacter)"/>.</summary>
public static class FreeplayGearRepair
{
    /// <param name="log">Takes a line for each thing that was dropped.</param>
    public static void Repair(FreeplayProgress progress, Action<string>? log = null)
    {
        foreach (var (hero, standing) in progress.Home?.Heroes ?? new())
        {
            var kit = standing.Kit ??= new();
            (kit.Weapons, kit.Pack) = (kit.Weapons ?? new(), kit.Pack ?? new());
            for (int i = 0; i < kit.Weapons.Count; i++)
                kit.Weapons[i] = kit.Weapons[i] with { Runes = Known(kit.Weapons[i].Runes, hero, log) };
            kit.UnarmedRunes = Known(kit.UnarmedRunes, hero, log);
        }
        foreach (var (hero, state) in progress.Run?.Resources ?? new())
        {
            if (state == null) continue;
            state.UnarmedRunes = Known(state.UnarmedRunes, hero, log);
            if (state.Weapons is { } carried) Repair(carried, hero, log);
        }
    }

    private static void Repair(FreeplayWeaponInventory carried, string hero, Action<string>? log)
    {
        carried.Items = (carried.Items ?? []).Select(item => item with { Runes = Known(item.Runes, hero, log) }).ToArray();
        carried.ShieldRunes = Known(carried.ShieldRunes, hero, log);
        carried.Lights = (carried.Lights ?? []).Where(light => Lights(light.Id, hero, log)).ToArray();
        // Without the packs every shield looks unknown. A session repairs the gear again when they are read.
        if (GameDataLoader.Equipment.Count == 0) return;
        if (carried.ShieldId != null && !Is(carried.ShieldId, gear => gear.ToShieldDefinition() != null))
        {
            log?.Invoke($"{hero}: the shield '{carried.ShieldId}' is unknown and was dropped");
            (carried.ShieldId, carried.ShieldState, carried.ShieldHeld, carried.ShieldBraced) = (null, null, false, false);
            (carried.ShieldAttachmentId, carried.AttachmentState, carried.ShieldRunes) = (null, null, []);
        }
        if (carried.ShieldAttachmentId != null && !Is(carried.ShieldAttachmentId, gear => gear.ToWeaponDefinition() != null))
        {
            log?.Invoke($"{hero}: the shield attachment '{carried.ShieldAttachmentId}' is unknown and was dropped");
            (carried.ShieldAttachmentId, carried.AttachmentState, carried.ShieldRunes) = (null, null, []);
        }
        carried.Shields = (carried.Shields ?? []).Where(shield =>
        {
            if (Is(shield.Id, gear => gear.ToShieldDefinition() != null)) return true;
            log?.Invoke($"{hero}: the packed shield '{shield.Id}' is unknown and was dropped");
            return false;
        }).Select(shield =>
        {
            if (shield.Attachment == null || Is(shield.Attachment, gear => gear.ToWeaponDefinition() != null)) return shield with { Runes = Known(shield.Runes, hero, log) };
            log?.Invoke($"{hero}: the shield attachment '{shield.Attachment}' is unknown and was dropped");
            return shield with { Attachment = null, AttachmentState = null, Runes = [] };
        }).ToArray();
    }

    private static bool Is(string id, Func<ImportedEquipment, bool> fits) => FreeplayWeaponInventory.Find(id) is { } gear && fits(gear);

    private static string[] Known(string[]? runes, string hero, Action<string>? log) => (runes ?? []).Where(rune =>
    {
        if (rune != null && PropertyRuneRegistry.CreateDefinition(rune) != null) return true;
        log?.Invoke($"{hero}: the rune '{rune}' is unknown and was dropped");
        return false;
    }).ToArray();

    private static bool Lights(string id, string hero, Action<string>? log)
    {
        try
        {
            if (LightItems.Create(id) != null) return true;
        }
        catch (Exception)
        {
            // An unknown id. The line below names it.
        }
        log?.Invoke($"{hero}: the light '{id}' is unknown and was dropped");
        return false;
    }
}
