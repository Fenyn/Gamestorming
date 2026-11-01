using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Actions;
using PF2e.Classes;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting.Prepared;
using Ungilded.Presets;
using Ungilded.UI;

namespace Ungilded.Freeplay;

/// <summary>The map's Prepare screen: a wizard's slots by rank, filled from the spellbook, and the thesis choices.</summary>
public partial class FreeplayDirector
{
    private const string SchoolSlotHover = "Holds only a curriculum spell.";
    private const string BlendingHover = "During daily preparations, trade two slots of one rank for one slot up to two ranks higher, or one slot for two cantrips.";
    private const string SubstitutionHover = "Spend 10 minutes to replace one unspent prepared spell with another spellbook spell of the same rank.";
    private const string DrainHover = "Once per day, cast a spell you already cast today without spending a slot.";
    private const string StaffHover = "During daily preparations, expend one prepared spell to give the staff charges equal to its rank.";
    private const string SpellshapeHover = "From 4th level, choose one spellshape wizard feat each day during daily preparations.";
    private const string BondHover = "Chosen during daily preparations. Call Wizardly Tools brings this item to your hand.";
    private const string ClosedHover ="Slots change during daily preparations, after a rest.";

    internal void ShowPreparation(string heroId, int rank = 1, int slot = 0)
    {
        Clear(); PresentRunStats(Session.Run);
        ResetRunBrowseScrolls();
        _heading.Text = "Prepare";
        var wizards = Session.Heroes.Where(FreeplayPreparation.Applies).ToList();
        var hero = wizards.FirstOrDefault(h => h.Id == heroId) ?? wizards.FirstOrDefault();
        PrimaryButton("Map", ShowRun);
        if (hero == null) { _rightColumn.Visible = false; return; }
        heroId = hero.Id;
        var casting = hero.Spellcasting;
        bool open = Session.PreparationOpen;
        FooterButton("Spellbook", () => ShowWizardSpellbook(heroId));

        CampHeading(_left, "Casters");
        var people = new ButtonGroup();
        foreach (var caster in wizards)
            _assembly.AddChoice(_left, caster.Name, FreeplayRoster.Find(caster.Id).Class, "", caster == hero, people,
                () => Guard(() => ShowPreparation(caster.Id)));
        ShowThesis(hero, open);

        int top = casting.HighestSlotRank;
        rank = Math.Clamp(rank, 0, top);
        CampHeading(_middle, hero.Name).TooltipText = open ? "" : ClosedHover;
        CampContext(_middle, open ? "Daily preparations" : "Prepared");
        var group = new ButtonGroup();
        for (int r = 0; r <= top; r++)
        {
            var slots = FreeplayPreparation.Slots(hero, r);
            if (slots.Count == 0) continue;
            CampHeading(_middle, r == 0 ? "Cantrips" : $"Rank {r}");
            int unrestricted = PreparedSpellbook.UnrestrictedSlots(casting, r);
            int schoolCantrip = r == 0 && FreeplaySpellbook.CurriculumCantripsRequired(hero) > 0 && casting.SchoolSlotSchool is { } school
                ? slots.FindIndex(s => school.IsCurriculumSpell(s.Spell)) : -1;
            for (int i = 0; i < slots.Count; i++)
            {
                int n = r, index = i;
                var (spell, spent) = slots[i];
                bool schoolSlot = open && (r > 0 && casting.SchoolSlotSchool != null && i >= unrestricted && i < casting.GetMaxSlots(r)
                    || i == schoolCantrip);
                var row = _assembly.AddChoice(_middle, spell.ActionName, schoolSlot ? "School slot" : $"Slot {i + 1}",
                    spent ? "Spent" : "", n == rank && index == slot, group, () => Guard(() => ShowPreparation(heroId, n, index)),
                    schoolSlot ? SchoolSlotHover : spell.Description ?? "");
                row.Name = $"PrepSlot_{r}_{i}";
            }
        }

        ClearCampRows(_right);
        var selected = FreeplayPreparation.Slots(hero, rank);
        if (selected.Count == 0) { _rightColumn.Visible = false; return; }
        slot = Math.Clamp(slot, 0, selected.Count - 1);
        var (current, isSpent) = selected[slot];
        CampHeading(_right, current.ActionName).TooltipText = current.Description ?? "";
        CampFields(_right, new DetailFieldValue("Slot", rank == 0 ? "Cantrip" : $"Rank {rank}"),
            new DetailFieldValue("State", isSpent ? "Spent" : "Ready"));
        if (open && rank > 0 && slot < casting.GetMaxSlots(rank)) ShowSplitSlot(hero, rank, slot);
        if (open) ShowSlotChoices(hero, rank, slot, current);
        else if (rank > 0 && casting.HasSpellSubstitution && !isSpent) ShowSubstitutions(hero, current);
        else Button(_right, "Prepare", () => { }, ClosedHover, true);
    }

    private const string SplitHover = "Prepare two spells in one slot at least 1 rank below your highest. Casting one removes the other.";

    /// <summary>Split Slot: a second spell for this slot, from the spellbook at the slot's rank.</summary>
    private void ShowSplitSlot(PF2eCharacter hero, int rank, int slot)
    {
        var feature = hero.Features.FindFeatureAs<PF2e.RuleEvents.Features.SplitSlotFeature>();
        if (feature == null || rank >= hero.Spellcasting.HighestSlotRank) return;
        var split = Session.WizardBook(hero.Id)?.Split;
        bool here = split != null && split.Rank == rank && split.Slot == slot;
        CampHeading(_right, "Split Slot").TooltipText = SplitHover;
        var group = new ButtonGroup();
        var first = FreeplaySpellbook.Assigned(hero, rank).ElementAtOrDefault(slot);
        foreach (var spell in PreparedSpellbook.PreparableAt(hero.Spellcasting, rank)
                     .Where(s => first == null || FreeplaySpellbook.BaseId(s) != FreeplaySpellbook.BaseId(first)))
        {
            bool chosen = here && split!.SpellId == spell.SpellId;
            _assembly.AddChoice(_right, spell.ActionName, $"Rank {spell.Spell.SpellLevel}", chosen ? "Second spell" : "", chosen, group,
                () => Guard(() => { if (Session.SetSplitSlot(hero.Id, rank, slot, chosen ? null : spell.SpellId)) Save(); ShowPreparation(hero.Id, rank, slot); }),
                spell.Description ?? "");
        }
    }

    private void ShowSlotChoices(PF2eCharacter hero, int rank, int slot, SpellAction current)
    {
        var choices = FreeplaySpellbook.Eligible(hero, rank, slot);
        CampHeading(_right, "Spellbook");
        if (choices.Count == 0) { CampContext(_right, "No spellbook spells"); return; }
        var group = new ButtonGroup();
        foreach (var spell in choices)
        {
            var row = _assembly.AddChoice(_right, spell.ActionName, spell.Spell.IsCantrip ? "Cantrip" : $"Rank {spell.Spell.SpellLevel}",
                FreeplaySpellbook.BaseId(current) == spell.SpellId ? "Prepared" : "", false, group,
                () => Guard(() => { if (Session.PrepareSpell(hero.Id, rank, slot, spell.SpellId)) Save(); ShowPreparation(hero.Id, rank, slot); }),
                spell.Description ?? "");
            row.Name = $"PrepChoice_{spell.SpellId}";
        }
    }

    private void ShowSubstitutions(PF2eCharacter hero, SpellAction current)
    {
        int rank = current.Spell.SpellLevel;
        CampHeading(_right, "Spell Substitution").TooltipText = SubstitutionHover;
        var group = new ButtonGroup();
        foreach (var spell in PreparedSpellbook.PreparableAt(hero.Spellcasting, rank)
                     .Where(s => FreeplaySpellbook.BaseId(s) != FreeplaySpellbook.BaseId(current)))
        {
            var row = _assembly.AddChoice(_right, spell.ActionName, $"Rank {spell.Spell.SpellLevel}", "10 min", false, group,
                () => Guard(() => { if (Session.SubstituteSpell(hero.Id, current.SpellId, spell.SpellId)) Save(); ShowPreparation(hero.Id, rank); }),
                spell.Description ?? "");
            row.Name = $"Substitute_{spell.SpellId}";
        }
    }

    /// <summary>Left column: the thesis and its daily choices, and Drain Bonded Item.</summary>
    private void ShowThesis(PF2eCharacter hero, bool open)
    {
        var casting = hero.Spellcasting;
        var thesis = ArcaneThesisFeature.Get(hero)?.Thesis ?? casting.Sources.FirstOrDefault()?.ArcaneThesis ?? ArcaneThesis.None;
        var build = Session.Run.Party.First(b => b.HeroId == hero.Id);
        bool drained = DrainBondedItemAction.UsedToday(hero);
        var bond = ArcaneBondFeature.Get(hero)?.GrantedActions.FirstOrDefault();
        if (bond != null) AddPairs(_left, (bond.ActionName, drained ? "Used" : "Ready", DrainHover));
        if (bond != null && ImprovedFamiliarAttunementFeature.Get(hero) == null)
        {
            CampHeading(_left, "Bonded item").TooltipText = BondHover;
            var bonded = PF2e.RuleEvents.Features.WizardBondedItem.Get(hero);
            var items = new ButtonGroup();
            foreach (var item in FreeplayWizardChassis.BondCandidates(hero))
                _assembly.AddChoice(_left, item.ItemName, "", item.ItemId == bonded?.ItemId ? "Bonded" : "", item.ItemId == bonded?.ItemId, items,
                    () => Guard(() => { if (Session.SetBondedItem(hero.Id, item.ItemId)) Save(); ShowPreparation(hero.Id); }),
                    open ? "" : ClosedHover).Disabled = !open;
        }

        if (thesis == ArcaneThesis.SpellBlending)
        {
            CampHeading(_left, "Spell Blending").TooltipText = BlendingHover;
            var trades = casting.ActiveBlendTrades.ToList();
            foreach (var trade in trades)
                CampContext(_left, BlendText(trade));
            foreach (var option in BlendOptions(casting, trades))
            {
                var next = trades.Append(option).Select(t => new FreeplayBlend(t.SacrificeRank, t.BonusRank)).ToList();
                string text = $"Trade {BlendText(option)}";
                Button(_left, text, () => { if (Session.SetSpellBlends(hero.Id, next)) Save(); ShowPreparation(hero.Id); }, open ? "" : ClosedHover, !open);
            }
            if (trades.Count > 0)
                Button(_left, "Clear trades", () => { if (Session.SetSpellBlends(hero.Id, Array.Empty<FreeplayBlend>())) Save(); ShowPreparation(hero.Id); },
                    open ? "" : ClosedHover, !open);
        }
        else if (thesis == ArcaneThesis.SpellSubstitution)
            CampHeading(_left, "Spell Substitution").TooltipText = SubstitutionHover;
        else if (thesis == ArcaneThesis.StaffNexus && StaffNexusFeature.Get(hero)?.Staff(hero) is { } staff)
        {
            CampHeading(_left, "Staff Nexus").TooltipText = StaffHover;
            AddPairs(_left, ("Charges", $"{staff.Charges}", ""));
            int chosen = FreeplayWizardChassis.Choice(build).StaffChargeRank;
            var group = new ButtonGroup();
            for (int rank = 0; rank <= casting.HighestSlotRank; rank++)
            {
                int n = rank;
                _assembly.AddChoice(_left, rank == 0 ? "Expend none" : $"Expend a rank {rank} spell", rank == 0 ? "" : $"+{rank} charges",
                    chosen == rank ? "Chosen" : "", chosen == rank, group,
                    () => Guard(() => { if (Session.SetStaffCharge(hero.Id, n)) Save(); ShowPreparation(hero.Id); }),
                    open ? "" : ClosedHover).Disabled = !open;
            }
        }
        else if (thesis == ArcaneThesis.ExperimentalSpellshaping)
        {
            CampHeading(_left, "Experimental Spellshaping").TooltipText = SpellshapeHover;
            var options = FreeplayWizardChassis.DailySpellshapeOptions(hero.Stats.Level, build);
            string? today = FreeplayWizardChassis.EffectiveOption(FreeplayWizardChassis.Choice(build).DailySpellshapeFeat, options);
            if (options.Count == 0) CampContext(_left, "From level 4");
            var group = new ButtonGroup();
            foreach (var option in options)
                _assembly.AddChoice(_left, option.Name, "Today", option.Id == today ? "Chosen" : "", option.Id == today, group,
                    () => Guard(() => { if (Session.SetDailySpellshape(hero.Id, option.Id)) Save(); ShowPreparation(hero.Id); }),
                    open ? option.Description : ClosedHover).Disabled = !open;
        }
    }

    /// <summary>A secondary footer button at the primary button's width, before the primary one.</summary>
    private void FooterButton(string text, Action action)
    {
        var button = Button(_footer, text, action);
        button.SizeFlagsHorizontal = Control.SizeFlags.ShrinkBegin;
        button.CustomMinimumSize = new Vector2(PrimaryButtonWidth, 0);
        button.Alignment = HorizontalAlignment.Center;
        _footer.MoveChild(button, 0);
    }

    private static string BlendText(SpellBlendTrade trade) => trade.BonusRank == 0
        ? $"1 rank {trade.SacrificeRank} slot for 2 cantrips" : $"2 rank {trade.SacrificeRank} slots for 1 rank {trade.BonusRank} slot";

    /// <summary>Trades that can join the current ones: two slots for one up to two ranks higher, or one slot for two cantrips.</summary>
    private static IEnumerable<SpellBlendTrade> BlendOptions(PF2e.CharacterComponents.Spellcasting casting, List<SpellBlendTrade> trades)
    {
        for (int sacrifice = 1; sacrifice <= casting.HighestSlotRank; sacrifice++)
        {
            for (int bonus = sacrifice + 1; bonus <= sacrifice + 2; bonus++)
            {
                var trade = new SpellBlendTrade { SacrificeRank = sacrifice, BonusRank = bonus };
                if (casting.ValidateBlendTrades(trades.Append(trade).ToList())) yield return trade;
            }
            var cantrips = new SpellBlendTrade { SacrificeRank = sacrifice, BonusRank = 0 };
            if (casting.ValidateBlendTrades(trades.Append(cantrips).ToList())) yield return cantrips;
        }
    }
}
