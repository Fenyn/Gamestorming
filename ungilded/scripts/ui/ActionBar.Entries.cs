using System;
using System.Collections.Generic;
using System.Linq;
using Ungilded.Combat;
using Godot;

namespace Ungilded.UI;

/// <summary>The sub-menu entries: Raise Shield, the skill and feat actions, and the spells, each
/// under its <see cref="ActionMenuGroup"/>, plus the pinned rows on the menu itself.</summary>
public partial class ActionBar
{
    [Export] public ItemIconCatalog? AbilityIcons { get; set; }

    private const string StrikeId = "strike";
    private const string ShieldId = "raise-shield";
    private const string SkillPrefix = "skill:";
    private const string SpellPrefix = "spell:";
    private const string ShieldName = "Raise Shield";

    /// <summary>One sub-menu row. <see cref="Section"/> heads a run of rows in the open sub-menu;
    /// <see cref="Priority"/> orders the default hotkeys (0 never gets one).</summary>
    private sealed record MenuEntry(ChipSpec Chip, ActionMenuGroup Group, Action Fire)
    {
        public bool Pinned { get; init; }
        public int Priority { get; init; }
        public string Section { get; init; } = "";
        public string SpellBase { get; init; } = "";
        /// <summary>A slot rank row: listed only in its spell's rank list, never in the Spells sub-menu.</summary>
        public bool RankRow { get; init; }
    }

    private const string RankListPrefix = "ranks:";

    private readonly List<MenuEntry> _entries = new();

    /// <summary>Rebuild the entries from the last rendered state and the tutorial gate, then the
    /// sub-menu rows, the pinned rows and any open sub-menu.</summary>
    private void RebuildEntries()
    {
        _entries.Clear();
        var state = _state;
        if (state.HasShield)
            _entries.Add(new MenuEntry(new ChipSpec
            {
                Id = ShieldId, Name = ShieldName, Icon = AbilityIcons?.For(ShieldId), ActionCost = 1,
                CostText = SpellOutCost(1, ""), Enabled = _interactable && state.CanRaiseShield && Allowed(ShieldName),
                UnavailableReason = state.ShieldDisabledReason ?? "",
            }, ActionMenuGroup.Defend, () => RaiseShieldPressed?.Invoke()));

        foreach (var skill in state.SkillEntries.OrderByDescending(s => s.IsCharacterAbility))
            _entries.Add(new MenuEntry(SkillChip(skill), skill.Group, () => SkillChipPressed?.Invoke(skill.ActionId))
            {
                Pinned = skill.Pinned, Priority = skill.Pinned ? 0 : skill.SignaturePriority,
                Section = skill.Group == ActionMenuGroup.Spells ? "Actions" : "",
            });

        foreach (var spell in state.SpellEntries.OrderByDescending(s => s.IsCantrip))
        {
            // A spontaneous spell with two or more slot ranks opens its rank list instead of casting.
            string rankList = $"{RankListPrefix}{spell.SpellId}:{spell.VariantIndex}";
            bool picksRank = spell.SlotRanks.Count > 1;
            _entries.Add(new MenuEntry(SpellChip(spell), ActionMenuGroup.Spells,
                picksRank ? () => SetFlyout(ActionMenuGroup.Spells, rankList)
                    : () => SpellChipPressed?.Invoke(spell.SpellId, spell.VariantIndex))
            {
                Priority = spell.SignaturePriority, Section = spell.IsCantrip ? "Cantrips" : "Spells",
                SpellBase = SignatureAbilities.BaseId(spell.SpellId),
            });
            if (!picksRank) continue;
            foreach (var rank in spell.SlotRanks)
                _entries.Add(new MenuEntry(RankChip(spell, rank), ActionMenuGroup.Spells,
                    () => SpellRankPressed?.Invoke(spell.SpellId, spell.VariantIndex, rank.SlotRank))
                {
                    Section = spell.Name, SpellBase = rankList, RankRow = true,
                });
        }
        // Spell-group actions sort after the spells themselves.
        var spellRows = _entries.Where(e => e.Group == ActionMenuGroup.Spells).OrderBy(e => e.Section == "Actions").ToList();
        _entries.RemoveAll(e => e.Group == ActionMenuGroup.Spells);
        _entries.AddRange(spellRows);

        if (!_bindsSaved) _binds = DefaultBinds();
        _strikeBtn.SetKeyText(KeyFor(StrikeId));
        RefreshGroupButtons();
        RebuildPinned();
        if (_openGroup != null) RebuildFlyout();
    }

    private ChipSpec SkillChip(SkillEntryView skill) => new()
    {
        Id = SkillPrefix + skill.ActionId, Name = skill.Name, Icon = SkillIcon(skill),
        ActionCost = skill.ActionCost, CostText = SpellOutCost(skill.ActionCost, skill.CostText),
        BadgeText = skill.BadgeText, Enabled = _interactable && skill.Castable && Allowed(skill.Name),
        Description = skill.Description, UnavailableReason = skill.UnavailableReason,
    };

    private Texture2D? SkillIcon(SkillEntryView skill)
    {
        if (skill.Group == ActionMenuGroup.Spells && SpellIcons is { } icons
            && icons.Icons.TryGetValue(skill.ActionId, out var spellIcon)) return spellIcon;
        return AbilityIcons?.For(skill.ActionId);
    }

    private ChipSpec SpellChip(SpellEntryView spell) => new()
    {
        Id = $"{SpellPrefix}{spell.SpellId}:{spell.VariantIndex}", Name = spell.Name,
        Icon = SpellIcons?.ForSpell(spell.SpellId), ActionCost = spell.ActionCost,
        CostText = SpellOutCost(spell.ActionCost, spell.CostText),
        BadgeText = spell.IsCantrip ? null : $"[{spell.SlotsText}]",
        Enabled = _interactable && spell.Castable && Allowed(spell.Name),
        Detail = spell.IsCantrip ? "cantrip"
            : string.IsNullOrEmpty(spell.SlotsText) ? "" : $"{spell.SlotsText.TrimStart('x')} remaining",
        Description = spell.Description, UnavailableReason = spell.UnavailableReason, Card = spell.Card,
    };

    /// <summary>One slot rank of a spontaneous spell: "Rank 3", or "Rank 3 (as 1)" when the spell is
    /// not heightened from that slot. The badge counts the slots of that rank left.</summary>
    private ChipSpec RankChip(SpellEntryView spell, SlotRankView rank) => new()
    {
        Id = $"{RankListPrefix}{spell.SpellId}:{spell.VariantIndex}:{rank.SlotRank}",
        Name = rank.EffectiveRank == rank.SlotRank ? $"Rank {rank.SlotRank}" : $"Rank {rank.SlotRank} (as {rank.EffectiveRank})",
        Icon = SpellIcons?.ForSpell(spell.SpellId), ActionCost = spell.ActionCost,
        CostText = SpellOutCost(spell.ActionCost, spell.CostText), BadgeText = $"[x{rank.SlotsLeft}]",
        Enabled = _interactable && spell.Castable && Allowed(spell.Name),
        Description = rank.EffectiveRank == rank.SlotRank ? ""
            : $"Takes effect at rank {rank.EffectiveRank}. Only a signature spell heightens to the slot's rank.",
        UnavailableReason = spell.UnavailableReason,
    };

    /// <summary>A sub-menu row shows while it lists an entry. It stays usable while its own label
    /// or one of its entries passes the tutorial gate, so a disabled entry can still be read.</summary>
    private void RefreshGroupButtons()
    {
        foreach (var (group, button) in _groupButtons)
        {
            var entries = _entries.Where(e => e.Group == group).ToList();
            button.Visible = entries.Count > 0;
            button.Disabled = !_interactable || !(Allowed(button) || entries.Any(e => Allowed(e.Chip.Name)));
            button.TooltipText = _interactable ? "" : UnavailableTooltip(WaitingReason);
            if (_openGroup == group && (button.Disabled || !button.Visible)) CloseFlyout();
        }
    }

    /// <summary>The pinned rows stay while a sub-menu is open: hiding them would change the menu's
    /// height under the cursor.</summary>
    private void RebuildPinned()
    {
        _pinned.Clear();
        var pinned = _entries.Where(e => e.Pinned).ToList();
        if (pinned.Count > 0)
        {
            var flow = _pinned.AddFlow();
            foreach (var entry in pinned) _pinned.AddChip(flow, entry.Chip with { KeyText = KeyFor(entry.Chip.Id) });
        }
        _pinned.Visible = _interactable && pinned.Count > 0;
    }

    private void OnEntryPressed(ChipSpec spec)
    {
        if (!_interactable || Blocked) return;
        if (_entries.FirstOrDefault(e => e.Chip.Id == spec.Id) is not { } entry) return;
        CloseFlyout();
        entry.Fire();
    }

    private void OnEntryHovered(ChipSpec? spec)
    {
        SpendPreviewed?.Invoke(spec?.ActionCost ?? 0);
        PresentHover(spec);
    }

    /// <summary>1 -> "1 action", 2 -> "2 actions"; the raw cost text when there is no action count.</summary>
    private static string SpellOutCost(int actionCost, string costText)
        => actionCost switch
        {
            1 => "1 action",
            > 1 => $"{actionCost} actions",
            _ => costText,
        };
}
