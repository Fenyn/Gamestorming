using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Compulsion;
using PF2e.Spellcasting.Reactions;
using PF2e.Utilities;

namespace Ungilded.Combat;

/// <summary>
/// Builds the action-bar chips for a caster's spells: one per spell, or one per cost-variant of a
/// variable-cost spell. Query only — nothing here casts anything.
/// </summary>
internal static class SpellEntryFactory
{
    /// <summary>Resolves the legal aim tiles of one spell (variant) for the caster.</summary>
    internal delegate TargetingPlan TargetResolver(string spellId, int variantIndex);

    /// <summary>Why a targeted spell chip is greyed out when nothing legal is in range.</summary>
    internal const string NoTargetReason = "No valid targets in range";

    /// <summary>
    /// Every castable spell / cost-variant for the action bar, with UI-facing text + gating. A
    /// targeted spell with nothing legal to aim at is greyed out here, the same gate the skill chips
    /// apply: selecting it would otherwise enter and leave targeting with no visible effect.
    /// </summary>
    internal static List<SpellEntryView> GetSpellEntries(ICharacter character, TargetResolver targets)
    {
        var list = new List<SpellEntryView>();
        var sc = character.Spellcasting;
        if (sc == null) return list;

        foreach (var cantrip in sc.GetUniqueCantrips())
            AppendSpellEntries(list, character, cantrip as SpellCastAction, isCantrip: true, targets);
        foreach (var leveled in sc.GetCastableLeveledSpells())
            AppendSpellEntries(list, character, leveled as SpellCastAction, isCantrip: false, targets);
        AppendSpentPreparations(list, character, targets);
        AppendStaffSpells(list, character, targets);

        return list;
    }

    /// <summary>Staff Nexus: the staff's cantrip and spell, paid with staff charges instead of slots.</summary>
    private static void AppendStaffSpells(List<SpellEntryView> list, ICharacter c, TargetResolver targets)
    {
        var staff = StaffSpells.Staff(c);
        if (staff == null) return;
        foreach (var spell in staff.Spells)
        {
            string id = StaffSpells.MenuId(spell);
            int start = list.Count;
            AppendSpellEntries(list, c, spell, spell.Spell.IsCantrip, (_, variant) => targets(id, variant));
            string reason = StaffSpells.Reason(c, spell);
            for (int i = start; i < list.Count; i++)
                list[i] = list[i] with
                {
                    SpellId = id,
                    SlotsText = spell.Spell.IsCantrip ? "staff" : $"staff {staff.Charges}",
                    UnavailableReason = list[i].Castable ? "" : reason.Length > 0 ? reason : list[i].UnavailableReason,
                };
        }
    }

    internal const string SpentReason = "Cast today";

    /// <summary>A prepared caster's spells that are all cast today, shown greyed out with no slot left.</summary>
    private static void AppendSpentPreparations(List<SpellEntryView> list, ICharacter c, TargetResolver targets)
    {
        var sc = c.Spellcasting;
        if (sc == null || !sc.IsPreparedCaster) return;
        foreach (var spent in sc.ConsumedPreparedSpells.OfType<SpellCastAction>().DistinctBy(s => s.SpellId).ToList())
        {
            if (list.Any(e => e.SpellId == spent.SpellId)) continue;
            int start = list.Count;
            AppendSpellEntries(list, c, spent, isCantrip: false, targets);
            for (int i = start; i < list.Count; i++)
                list[i] = list[i] with { SlotsText = "spent", Castable = false, UnavailableReason = SpentReason };
        }
    }

    private static void AppendSpellEntries(
        List<SpellEntryView> list, ICharacter c, SpellCastAction? spell, bool isCantrip, TargetResolver targets)
    {
        if (spell?.Spell == null || string.IsNullOrEmpty(spell.SpellId)) return;
        // A reaction spell with a host trigger (Air Bubble) is offered as its own action chip.
        if (spell is ReactionSpellCastAction { TriggerKind: ReactionSpellTriggerKind.Manual }) return;

        int actions = c.Actions?.TotalActionsRemaining ?? 0;
        string slotsText = isCantrip ? "cantrip" : $"x{c.Spellcasting?.GetPreparedCount(spell) ?? 0}";
        var font = c.Spellcasting?.DivineFont;
        if (font?.HasFont(spell.Spell.Identity) == true && font.GetRemainingFontSlots(spell.Spell.Identity) > 0)
            slotsText = $"font x{font.GetRemainingFontSlots(spell.Spell.Identity)}";
        else if (font?.HasSlotsFor(spell.Spell.Identity) == true) slotsText = "restricted slots";
        bool baseCan = spell.CanPerform(c);

        if (!spell.Spell.HasCostVariants)
        {
            list.Add(BuildSpellEntry(c, spell, isCantrip, actions, baseCan, null, -1, slotsText, targets));
            return;
        }

        var variants = SpellVariantRules.Available(spell, c);
        for (int i = 0; i < variants.Count; i++)
            list.Add(BuildSpellEntry(c, spell, isCantrip, actions, baseCan, variants[i], i, slotsText, targets));
    }

    /// <summary>True when the spell (variant) has something legal to aim at. A self-centered
    /// emanation needs no aim, so it always has.</summary>
    private static bool HasTargets(TargetingPlan plan)
        => plan.Kind == TargetingKind.SelfArea || plan.Tiles.Count > 0;

    /// <summary>
    /// One action-bar chip for a spell. <paramref name="variant"/> null = the spell's fixed cost
    /// (<paramref name="variantIndex"/> -1); otherwise this is one cost-variant of a variable-cost
    /// spell and the label carries its <c>Label</c>.
    /// </summary>
    private static SpellEntryView BuildSpellEntry(
        ICharacter c, SpellCastAction spell, bool isCantrip, int actions, bool baseCan,
        SpellCostVariant? variant, int variantIndex, string slotsText, TargetResolver targets)
    {
        int cost = (variant?.ActionCost ?? spell.ActionCostCount) + SpeechRules.ExtraActions(spell, c);
        if (variant != null && spell.SupportsIsolatedExecution) baseCan = spell.CreateExecution(variant).CanPerform(c);
        bool hasTargets = HasTargets(targets(spell.SpellId, variantIndex));
        string? compelled = CompulsionRules.Restriction(c, spell);
        bool reaction = spell is IReactionSpell;
        bool castable = baseCan && actions >= cost && hasTargets && compelled == null && !reaction;

        return new SpellEntryView
        {
            SpellId = spell.SpellId,
            SignaturePriority = SignatureAbilities.Priority(spell.SpellId),
            SignatureName = spell.ActionName,
            VariantIndex = variantIndex,
            Name = variant == null ? spell.ActionName : $"{spell.ActionName} ({variant.Label})",
            IsCantrip = isCantrip,
            IsFocus = spell.Spell.IsFocusSpell,
            Rank = spell.Spell.SpellLevel,
            SpellName = spell.ActionName,
            SpellCard = variant == null ? null : Ungilded.Data.ActionDetails.ForSpell(spell, effectiveRank: spell.GetPlannedCastRank(c)),
            ActionCost = cost,
            CostText = $"{cost}a",
            SlotsText = slotsText,
            Targeting = SpellActions.KindOf(spell, variant),
            Castable = castable,
            Description = spell.Description ?? "",
            Card = Ungilded.Data.ActionDetails.ForSpell(variant == null ? spell : spell.CreateExecution(variant),
                effectiveRank: spell.GetPlannedCastRank(c)),
            UnavailableReason = castable ? ""
                : reaction ? ReactionReason
                : compelled ?? SpellUnavailableReason(c, spell, isCantrip, actions, cost, hasTargets),
            SlotRanks = SlotRanks(c, spell),
        };
    }

    internal const string ReactionReason = "Cast as a reaction when its trigger happens";

    /// <summary>The slots a spontaneous cast may spend. Empty when the divine font pays, for a
    /// prepared caster, and for spells that use no slot.</summary>
    private static IReadOnlyList<SlotRankView> SlotRanks(ICharacter c, SpellCastAction spell)
    {
        var sc = c.Spellcasting;
        if (sc == null || sc.IsPreparedCaster || spell is IReactionSpell) return Array.Empty<SlotRankView>();
        var font = sc.DivineFont;
        if (font != null && spell.Spell.Identity != null && font.HasSlotsFor(spell.Spell.Identity)) return Array.Empty<SlotRankView>();
        var ranks = new List<SlotRankView>();
        foreach (var rank in sc.GetCastableSlotRanks(spell))
            ranks.Add(new SlotRankView(rank.SlotRank, rank.EffectiveRank, rank.SlotsRemaining));
        return ranks;
    }

    /// <summary>
    /// Player-facing reason a spell chip is greyed out, mirroring the exact gates that computed
    /// Castable=false: action economy first, then the checks inside SpellAction.CanPerform
    /// (condition restrictions, focus points, spell slots incl. the divine-font pool), then the
    /// board (no legal target in range). Empty when the cause isn't determinable — the tooltip then
    /// adds nothing. Derived from the actor's own state only; never from bestiary-masked knowledge.
    /// </summary>
    private static string SpellUnavailableReason(
        ICharacter c, SpellCastAction spell, bool isCantrip, int actions, int cost, bool hasTargets)
    {
        if (actions < cost)
            return CombatantQuery.NeedsActionsReason(cost, actions);

        string? restriction = c.Conditions?.GetActionRestriction(spell, null);
        if (restriction != null)
            return restriction;

        if (spell.Spell.IsFocusSpell)
            return c.Spellcasting?.HasFocusPoints == true ? "" : "No Focus Points left";

        if (!isCantrip)
        {
            var sc = c.Spellcasting;
            var font = sc?.DivineFont;
            bool fontPays = font != null && spell.Spell.Identity != null
                && font.HasSlotsFor(spell.Spell.Identity);
            bool hasSlot = sc != null && (sc.IsPreparedCaster
                ? sc.HasPreparedSpell(spell)
                : sc.HasSlotsAvailableAtOrAbove(spell.Spell.SpellLevel));
            if (!fontPays && !hasSlot)
                return "No spell slots left";
        }
        return hasTargets ? "" : NoTargetReason;
    }
}
