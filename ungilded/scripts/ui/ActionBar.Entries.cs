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
        public string SpellId { get; init; } = "";
        /// <summary>A cost variant or slot rank row: listed only in its spell's own list.</summary>
        public bool Nested { get; init; }
        /// <summary>The one row standing for a spell with cost variants; pressing it lists them.</summary>
        public bool Fold { get; init; }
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
            }, ActionMenuGroup.Abilities, () => RaiseShieldPressed?.Invoke()) { Section = OwnSection });

        AddSpellEntries(state);
        foreach (var skill in state.SkillEntries.OrderByDescending(s => s.IsCharacterAbility))
            _entries.Add(new MenuEntry(SkillChip(skill), skill.Group, skill.HasOptions ? () => SetFlyout(skill.Group, skill.ActionId)
                : () => SkillChipPressed?.Invoke(skill.ActionId))
            {
                SpellBase = skill.OptionOf, Nested = skill.OptionOf.Length > 0, Fold = skill.HasOptions,
                Pinned = skill.Pinned, Priority = skill.Pinned ? 0 : skill.SignaturePriority,
                Section = skill.OptionOf.Length > 0 ? state.SkillEntries.First(s => s.ActionId == skill.OptionOf).Name : skill.Group switch
                {
                    ActionMenuGroup.Spells => CantripSection,
                    ActionMenuGroup.Abilities => skill.IsCharacterAbility || skill.ActionId == "shield-strike" ? OwnSection : "Maneuvers",
                    _ => "",
                },
            });

        if (!_bindsSaved) _binds = DefaultBinds();
        _strikeBtn.SetKeyText(KeyFor(StrikeId));
        RefreshGroupButtons();
        RebuildPinned();
        if (_openGroup != null) RebuildFlyout();
    }

    private const string CantripSection = "Cantrips";
    private const string StaffSection = "Staff";
    private const string FontSection = "Font";

    /// <summary>Heads the hero's own abilities: the class name.</summary>
    private string OwnSection => _state.ClassName.Length > 0 ? _state.ClassName : "Abilities";

    /// <summary>One row per spell. A spell with cost variants gets a row that lists them, and a
    /// spontaneous spell with two or more slot ranks opens its rank list instead of casting.</summary>
    private void AddSpellEntries(ActionBarState state)
    {
        foreach (var variants in state.SpellEntries.GroupBy(s => s.SpellId))
        {
            var first = variants.First();
            bool folds = variants.Count() > 1;
            string section = SpellSection(first);
            string spellBase = SignatureAbilities.BaseId(first.SpellId);
            if (folds)
                _entries.Add(new MenuEntry(FoldChip(variants.ToList()), ActionMenuGroup.Spells,
                    () => SetFlyout(ActionMenuGroup.Spells, first.SpellId))
                    { Section = section, SpellId = first.SpellId, Fold = true });
            foreach (var spell in variants)
            {
                var chip = folds ? SpellChip(spell) : SpellChip(spell) with { Name = PlainName(spell.SpellName) };
                string rankList = $"{RankListPrefix}{spell.SpellId}:{spell.VariantIndex}";
                bool picksRank = spell.SlotRanks.Count > 1;
                _entries.Add(new MenuEntry(chip, ActionMenuGroup.Spells,
                    picksRank ? () => SetFlyout(ActionMenuGroup.Spells, rankList)
                        : () => SpellChipPressed?.Invoke(spell.SpellId, spell.VariantIndex))
                {
                    Priority = spell.SignaturePriority, Section = folds ? PlainName(spell.SpellName) : section,
                    SpellBase = spellBase, SpellId = spell.SpellId, Nested = folds,
                });
                if (!picksRank) continue;
                foreach (var rank in spell.SlotRanks)
                    _entries.Add(new MenuEntry(RankChip(spell, rank), ActionMenuGroup.Spells,
                        () => SpellRankPressed?.Invoke(spell.SpellId, spell.VariantIndex, rank.SlotRank))
                    {
                        Section = PlainName(spell.Name), SpellBase = rankList, Nested = true,
                    });
            }
        }
    }

    private static string SpellSection(SpellEntryView spell)
        => spell.SlotsText.StartsWith("staff") ? StaffSection
            : spell.SlotsText.StartsWith("font") || spell.SlotsText == "restricted slots" ? FontSection
            : spell.IsCantrip || spell.IsFocus ? CantripSection : RankSection(spell.Rank);

    private static string RankSection(int rank) => $"Rank {rank}";

    /// <summary>A spell's name without " (rank 4)": its row already names the rank.</summary>
    private static string PlainName(string name) => RankSuffix().Replace(name, "");

    [System.Text.RegularExpressions.GeneratedRegex(@" \(rank \d+\)")]
    private static partial System.Text.RegularExpressions.Regex RankSuffix();

    private ChipSpec FoldChip(IReadOnlyList<SpellEntryView> variants)
    {
        var first = variants[0];
        bool usable = variants.Any(v => v.Castable);
        int least = variants.Min(v => v.ActionCost), most = variants.Max(v => v.ActionCost);
        return SpellChip(first) with
        {
            Id = SpellGroupPrefix + first.SpellId, Variant = -1, Name = PlainName(first.SpellName),
            ActionCost = least, MaxActionCost = most,
            CostText = least == most ? SpellOutCost(least, first.CostText) : $"{least} to {most} actions",
            Enabled = _interactable && usable && Allowed(PlainName(first.SpellName)),
            UnavailableReason = usable ? "" : first.UnavailableReason, Card = first.SpellCard ?? first.Card,
        };
    }

    private ChipSpec SkillChip(SkillEntryView skill) => new()
    {
        Id = SkillPrefix + skill.ActionId, Name = skill.Name, Icon = SkillIcon(skill),
        ActionCost = skill.ActionCost, CostText = SpellOutCost(skill.ActionCost, skill.CostText),
        BadgeText = skill.BadgeText, Enabled = _interactable && skill.Castable && Allowed(skill.Name),
        Description = skill.Description, UnavailableReason = skill.UnavailableReason, Card = skill.Card,
    };

    private Texture2D? SkillIcon(SkillEntryView skill)
    {
        if (skill.SpellId.Length > 0) return SpellIcons?.ForSpell(skill.SpellId);
        if (skill.OptionOf.Length > 0) return AbilityIcons?.For(skill.OptionOf);
        if (skill.Group == ActionMenuGroup.Spells && SpellIcons is { } icons
            && icons.Icons.TryGetValue(skill.ActionId, out var spellIcon)) return spellIcon;
        // "strike-with:0" names a weapon slot after the colon; every such Strike shares one icon.
        if (skill.ActionId.StartsWith("strike-with:")) return AbilityIcons?.For("strike-with");
        // "granted:sustain:0" names its source after the second colon; a reaction spell keeps its own icon.
        if (AbilityIcons?.Icons.ContainsKey(skill.ActionId) == true || skill.ActionId.Split(':') is not ["granted", var kind, var source, ..])
            return AbilityIcons?.For(skill.ActionId);
        return kind == "react" ? SpellIcons?.ForSpell(source) : AbilityIcons?.For("granted:" + kind);
    }

    private ChipSpec SpellChip(SpellEntryView spell) => new()
    {
        Id = $"{SpellPrefix}{spell.SpellId}:{spell.VariantIndex}", Name = PlainName(spell.Name),
        Icon = SpellIcons?.ForSpell(spell.SpellId), ActionCost = spell.ActionCost,
        CostText = spell.UnavailableReason == SpellEntryFactory.ReactionReason ? "Reaction" : SpellOutCost(spell.ActionCost, spell.CostText),
        Reaction = spell.UnavailableReason == SpellEntryFactory.ReactionReason,
        BadgeText = SpellBadge(spell),
        Enabled = _interactable && spell.Castable && Allowed(spell.Name),
        Detail = spell.IsCantrip ? "cantrip"
            : string.IsNullOrEmpty(spell.SlotsText) ? "" : $"{spell.SlotsText.TrimStart('x')} remaining",
        Description = spell.Description, UnavailableReason = spell.UnavailableReason, Card = spell.Card,
    };

    /// <summary>Casts left, when the row does not already say it: a prepared spell shows a count only
    /// when it is prepared twice or already cast, and a spontaneous spell's slots stand in the row label.</summary>
    private static string? SpellBadge(SpellEntryView spell)
        => spell.IsCantrip || spell.SlotRanks.Count > 0 ? null
            : spell.SlotsText == "spent" ? "x0"
            : spell.SlotsText.StartsWith("font ") ? spell.SlotsText["font ".Length..]
            : spell.SlotsText.StartsWith("staff ") ? $"x{spell.SlotsText["staff ".Length..]}"
            : spell.SlotsText == "restricted slots" || (spell.SlotsText == "x1" && !spell.IsFocus) ? null
            : spell.SlotsText;

    /// <summary>One slot rank of a spontaneous spell: "Rank 3", or "Rank 3 (as 1)" when the spell is
    /// not heightened from that slot. The badge counts the slots of that rank left.</summary>
    private ChipSpec RankChip(SpellEntryView spell, SlotRankView rank) => new()
    {
        Id = $"{RankListPrefix}{spell.SpellId}:{spell.VariantIndex}:{rank.SlotRank}",
        Name = rank.EffectiveRank == rank.SlotRank ? $"Rank {rank.SlotRank}" : $"Rank {rank.SlotRank} (as {rank.EffectiveRank})",
        Icon = SpellIcons?.ForSpell(spell.SpellId), ActionCost = spell.ActionCost,
        CostText = SpellOutCost(spell.ActionCost, spell.CostText), BadgeText = $"x{rank.SlotsLeft}",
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
        PreviewAbility(spec?.ActionCost ?? 0);
        PresentHover(spec);
    }

    /// <summary>0 -> "Free", 1 -> "1 action", 2 -> "2 actions"; the raw cost text when there is no action count.</summary>
    private static string SpellOutCost(int actionCost, string costText)
        => actionCost switch
        {
            0 => "Free",
            1 => "1 action",
            > 1 => $"{actionCost} actions",
            _ => costText,
        };
}
