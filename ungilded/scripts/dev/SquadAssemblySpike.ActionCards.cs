using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Data;
using Ungilded.Freeplay;
using Ungilded.Presets;
using Ungilded.UI;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private void CheckActionMetadata()
    {
        CheckSpellDescriptions();
        foreach (var option in FreeplayOptions.All)
        {
            var details = ActionDetails.ForOption(option);
            Check($"{option.Id} has complete card data", details.Count > 0
                && details.All(d => !string.IsNullOrWhiteSpace(d.Name)
                    && d.Fields.All(f => !string.IsNullOrWhiteSpace(f.Label) && !string.IsNullOrWhiteSpace(f.Value))
                    && d.Traits.All(t => !string.IsNullOrWhiteSpace(t))));
        }
        foreach (string heroId in new[] { "fenwick", "flick", "tharr" })
        {
            var entry = FreeplayRoster.Find(heroId);
            var hero = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = heroId, Weapon = entry.Weapon }, 10);
            var spells = Enumerable.Range(0, 6).SelectMany(rank => FreeplaySpellbook.Eligible(hero, rank, 0))
                .DistinctBy(spell => spell.SpellId).ToArray();
            Check($"{heroId} supported spell pool has usable card metadata", spells.Length > 0 && spells.All(spell =>
            {
                var active = spell.ActiveVariant;
                var details = ActionDetails.ForSpellVariants(spell, 5);
                return ReferenceEquals(active, spell.ActiveVariant) && details.Count > 0
                    && details.All(detail => detail.Name == spell.ActionName && Field(detail, "Rank").Length > 0
                        && Field(detail, "Defense").Length > 0 && detail.Fields.All(f => !string.IsNullOrWhiteSpace(f.Value)));
            }));
        }
        var dodge = ActionDetails.ForOption(FreeplayOptions.Find("nimble-dodge"));
        Check("Nimble Dodge is a reaction without an action cost", dodge.Any(d => d.Use == ActionUseKind.Reaction && d.ActionCost == null));
        Check("Nimble Dodge separates trigger and requirements", dodge.SelectMany(d => d.Fields).Any(f => f.Label == "Trigger")
            && dodge.SelectMany(d => d.Fields).Any(f => f.Label == "Requirements"));
        var fleet = ActionDetails.ForOption(FreeplayOptions.Find("fleet"));
        Check("Fleet keeps a passive rule and a modified Stride", fleet[0].Use == ActionUseKind.Passive && fleet[0].ActionCost == null
            && fleet.Skip(1).Any(d => d.Name == "Stride" && Field(d, "Relation") == "Modified action"));
        var doubleSlice = ActionDetails.ForOption(FreeplayOptions.Find("double-slice-fighter"));
        Check("granted Double Slice exposes its two-action cost", doubleSlice.Any(d => d.Name == "Double Slice"
            && d.Use == ActionUseKind.Action && d.ActionCost == 2));
        var quickened = ActionDetails.ForOption(FreeplayOptions.Find("quickened-casting-fenwick"));
        Check("Quickened Casting remains a free action", quickened.Any(d => d.Name == "Quickened Casting"
            && d.Use == ActionUseKind.FreeAction && d.ActionCost == null));
        var bastion = ActionDetails.ForOption(FreeplayOptions.Find("bastion-dedication"));
        Check("Bastion grants a separate shield reaction", bastion[0].Use == ActionUseKind.Passive
            && bastion.Any(d => d.Name == "Reactive Shield" && d.Use == ActionUseKind.Reaction && Field(d, "Relation") == "Granted action"));
        var intimidation = ActionDetails.ForOption(FreeplayOptions.Find("raging-intimidation"));
        Check("Raging Intimidation modifies Demoralize", intimidation[0].Use == ActionUseKind.Passive
            && intimidation.Any(d => d.Name == "Demoralize" && Field(d, "Relation") == "Modified action"));
        var heal = PresetSpells.Get(PresetSpells.HealId)!;
        var modes = ActionDetails.ForSpellVariants(heal, 2);
        Check("Heal keeps all three casting modes", modes.Count == 3 && modes.Select(m => m.ActionCost).SequenceEqual(new int?[] { 1, 2, 3 }));
        Check("Heal modes keep touch, ranged and emanation distinct", Field(modes[0], "Range") == "Touch"
            && Field(modes[1], "Range") == "30 ft" && Field(modes[2], "Area").Contains("30 ft")
            && Field(modes[2], "Area").Contains("emanation"));
        Check("rank-two Heal modes match their executable formulas", modes.Select((mode, index) => Field(mode, "Healing")
            == heal.Spell.CostVariants[index].GetEffectiveHealing(heal.Spell, 2).ToString()).All(match => match));
        var fire = PresetSpells.Get(PresetSpells.BreatheFireId)!;
        var fireCard = ActionDetails.ForSpell(fire, effectiveRank: 2);
        Check("Breathe Fire card shows supported range, area, defense and damage", fireCard.ActionCost == fire.ActionCostCount
            && Field(fireCard, "Area").Contains("15 ft") && Field(fireCard, "Area").Contains("cone")
            && Field(fireCard, "Defense") == "Basic Reflex save"
            && Field(fireCard, "Damage").Contains(fire.Spell.GetEffectiveDamage(2)!.ToString()));
        Check("Breathe Fire traits come from executable metadata", fireCard.Traits.Order().SequenceEqual(
            fire.Traits?.Traits.Select(t => string.IsNullOrEmpty(t.DisplayName) ? t.TraitId : t.DisplayName).Order()
                ?? Enumerable.Empty<string>(), StringComparer.OrdinalIgnoreCase));
        var healingHands = ActionDetails.ForOption(FreeplayOptions.Find("healing-hands"));
        Check("Healing Hands keeps its passive rule and related Heal modes", healingHands[0].Use == ActionUseKind.Passive
            && healingHands.Skip(1).Any(d => d.Name == "Heal" && Field(d, "Relation") == "Modified action"
                && Field(d, "1 action").Length > 0 && Field(d, "2 actions").Length > 0 && Field(d, "3 actions").Length > 0));
        Check("Healing Hands changes related healing dice without mutating Heal", healingHands.Where(d => d.Name == "Heal").All(d =>
                new[] { "1 action", "2 actions", "3 actions" }.All(label => Field(d, label).Contains("d10")))
            && heal.Spell.CostVariants.All(v => v.HealingFormula.DieSize == 8));
        var precise = ActionDetails.ForOption(FreeplayOptions.Find("precise-finisher"));
        Check("Precise Finisher related action uses full precision on failure", precise.Any(d => d.Name == "Confident Finisher"
            && Field(d, "Failure") == "Full precision damage" && !d.Description.Contains("half", StringComparison.OrdinalIgnoreCase)));
        var directed = ActionDetails.ForOption(FreeplayOptions.Find("directed-channel"));
        Check("Directed Channel explains both area choices", Field(directed[0], "Requirements").Length > 0
            && directed.Any(d => d.Name == "Heal" && Field(d, "Relation") == "Related action"
                && Field(d, "3 actions").Contains("emanation") && Field(d, "Channel mode").Contains("60 ft cone")));
        var castDown = ActionDetails.ForOption(FreeplayOptions.Find("cast-down"));
        Check("Cast Down shows its action and the modified divine spells", castDown[0].Use == ActionUseKind.Action && castDown[0].ActionCost == 1
            && castDown.Any(detail => detail.Name == "Heal" && Field(detail, "Damaged target").Contains("prone")));
        var eidolon = ActionDetails.ForOption(FreeplayOptions.Find("eidolons-opportunity"));
        Check("Eidolon's Opportunity grants the reaction to its eidolon", eidolon.Any(d => d.Name == "Reactive Strike"
            && Field(d, "Relation") == "Granted action" && Field(d, "Actor") == "Your eidolon"));
    }

    private static string Field(ActionDetail detail, string name) =>
        string.Join("; ", detail.Fields.Where(f => f.Label == name).Select(f => f.Value));

    private async Task CheckActionCardLayout(FreeplayDirector screen, SquadAssembly ui, Vector2I resolution)
    {
        int startingLevel = screen.Session.Progress.StartingLevel;
        string longest = FreeplayOptions.All.Where(o => o.Slot == FreeplayOptions.Class && o.Level <= screen.Session.Progress.StartingLevel
                && o.Factory().Category != PF2e.RuleEvents.FeatureCategory.ClassFeature)
            .OrderByDescending(o => ActionDetails.ForOption(o).Max(detail => detail.Description.Length)).First().Name;
        foreach (var (name, file) in new[] { ("Sudden Charge", "sudden_charge"), ("Nimble Dodge", "nimble"), ("Healing Hands", "related_heal"),
            ("Domain Initiate (Fire)", "domain_fire"), ("Domain Initiate (Truth)", "domain_truth"),
            ("Rapid Response", "rapid_response"), ("Cast Down", "cast_down"), ("Directed Channel", "directed_channel"),
            ("Divine Infusion", "divine_infusion"), ("Selective Energy", "selective_energy"), ("Magic Hands", "magic_hands"),
            ("Raise Symbol", "raise_symbol"), ("Channel Smite", "channel_smite"), ("Restorative Strike", "restorative_strike"),
            ("Divine Weapon", "divine_weapon"), ("Divine Rebuttal", "divine_rebuttal"), ("Sacred Ground", "sacred_ground"),
            ("Expanded Domain Initiate (Repose)", "expanded_repose"), ("Resilient Mind", "resilient_mind"),
            ("Prayer-Touched Weapon", "prayer_touched"), ("Undying Conviction", "undying_conviction"),
            ("Detonating Spell", "detonating_spell"), ("Versatile Font", "versatile_font"), ("Command Undead", "command_undead"),
            ("Domain Initiate (Destruction)", "domain_destruction"), ("Domain Initiate (Knowledge)", "domain_knowledge"),
            ("Domain Initiate (Magic)", "domain_magic"), ("Domain Initiate (Protection)", "domain_protection"), (longest, "long_rules") })
        {
            screen.Session.Progress.StartingLevel = file is "cast_down" or "directed_channel" or "divine_infusion" or "selective_energy" or "magic_hands" or "raise_symbol" or "channel_smite" or "restorative_strike" or "divine_weapon" or "divine_rebuttal" or "sacred_ground" or "expanded_repose" or "resilient_mind" or "prayer_touched" or "undying_conviction" or "detonating_spell" or "versatile_font" or "command_undead" ? 6 : startingLevel;
            screen.ShowUnlocks();
            Press(ui.Middle.GetChildren().OfType<AssemblyChoice>().Single(row => row.Title == name));
            await WaitSeconds(.25f);
            var cards = Descendants<ActionDetailCard>(ui.Right).ToArray();
            Check($"{file} uses shared cards at {resolution}", cards.Length > 0 && cards.All(c => c.Detail != null));
            var nestedActions = Descendants<GrantedDetailPanel>(ui.Right).ToArray();
            Check($"{file} frames every sub-action inside its parent at {resolution}", nestedActions.Length == cards.Length - 1
                && cards.Skip(1).All(card => cards[0].IsAncestorOf(card)
                    && nestedActions.Any(inset => inset.Card == card) && card.Size.X < cards[0].Size.X
                    && card.GetNode<Label>("%ActionName").GetThemeFontSize("font_size")
                        < cards[0].GetNode<Label>("%ActionName").GetThemeFontSize("font_size")));
            Check($"{file} keeps every field label and value at {resolution}", cards.All(c =>
                Descendants<DetailFieldRow>(c.GetNode<VBoxContainer>("%ActionFields")).Where(row => row.IsVisibleInTree())
                    .Select(row => (Label: row.GetNode<Label>("%FieldLabel").Text, Value: row.GetNode<Label>("%FieldValue").Text))
                    .OrderBy(field => field.Label).ThenBy(field => field.Value)
                    .SequenceEqual(c.Detail!.Fields.Where(field => !string.IsNullOrWhiteSpace(field.Value))
                        .Select(field => (field.Label, field.Value)).OrderBy(field => field.Label).ThenBy(field => field.Value))));
            if (file is "domain_fire" or "domain_truth")
            {
                var insets = Descendants<GrantedDetailPanel>(ui.Right).ToArray();
                Check($"{file} places each granted spell in an inset inside its feat at {resolution}", insets.Length == 1
                    && cards[0].IsAncestorOf(insets[0]) && insets[0].Card.Detail?.IsGranted == true
                    && insets[0].Card.Size.X < cards[0].Size.X
                    && insets[0].Card.GetNode<Label>("%ActionName").GetThemeFontSize("font_size")
                        < cards[0].GetNode<Label>("%ActionName").GetThemeFontSize("font_size"));
            }
            Check($"{file} card labels wrap within their column at {resolution}", cards.All(c =>
                c.Size.X <= ui.Right.Size.X + 1 && Descendants<Label>(c).Where(l => l.IsVisibleInTree())
                    .All(l => l.GetGlobalRect().Position.X >= c.GlobalPosition.X - 1 && l.GetGlobalRect().End.X <= c.GetGlobalRect().End.X + 1)));
            Check($"{file} card rows do not overlap at {resolution}", cards.All(c => Descendants<VBoxContainer>(c).Prepend(c)
                .Where(box => box.IsVisibleInTree()).All(box => box.GetChildren().OfType<Control>()
                    .Where(x => x.Visible).Zip(box.GetChildren().OfType<Control>().Where(x => x.Visible).Skip(1))
                    .All(pair => pair.First.GetGlobalRect().End.Y <= pair.Second.GetGlobalRect().Position.Y + 1))));
            SaveViewportCapture(ShotPath.PathJoin($"squad_card_{file}_{resolution.X}x{resolution.Y}.png"));
            if (file == "long_rules")
            {
                var scroll = ui.Right.GetParent<ScrollContainer>();
                var button = ui.Right.GetChildren().OfType<Button>().First();
                Check($"long rules keep their acquisition control above effects at {resolution}",
                    scroll.GetGlobalRect().Grow(1).Encloses(button.GetGlobalRect())
                    && button.GetGlobalRect().End.Y <= cards[0].GlobalPosition.Y);
                scroll.ScrollVertical = (int)scroll.GetVScrollBar().MaxValue;
                await WaitSeconds(.1f);
                var lastRule = cards.Last().GetNode<Label>("%ActionRules");
                Check($"long rules remain reachable below acquisition controls at {resolution}",
                    lastRule.GetGlobalRect().End.Y <= scroll.GetGlobalRect().End.Y + 1);
                SaveViewportCapture(ShotPath.PathJoin($"squad_card_{file}_bottom_{resolution.X}x{resolution.Y}.png"));
            }
        }
        screen.Session.Progress.StartingLevel = startingLevel;
        screen.ShowSpellbook("tharr", 1);
        var heal = Descendants<SpellbookPaletteRow>(ui.Left).Single(row => row.Title == "Heal");
        Press(heal);
        await WaitSeconds(.25f);
        var spellCards = Descendants<ActionDetailCard>(ui.Middle).ToArray();
        Check($"spell preview uses the same card layout at {resolution}", spellCards.Length > 0
            && spellCards.All(c => c.Detail?.Name == "Heal" && c.Size.X <= ui.Middle.Size.X + 1));
        SaveViewportCapture(ShotPath.PathJoin($"squad_card_spell_{resolution.X}x{resolution.Y}.png"));
    }
}
