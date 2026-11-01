using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Actions;
using Ungilded.Data;
using Ungilded.Freeplay;
using Ungilded.Presets;
using Ungilded.UI;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private void CheckSpellDescriptions()
    {
        var exposed = FreeplayRoster.All.Select(entry => PresetCharacters.BuildFreeplay(
                new FreeplayBuild { HeroId = entry.Id, Weapon = entry.Weapon }, 10))
            .Where(hero => hero.Spellcasting != null)
            .SelectMany(hero => hero.Spellcasting.Cantrips.Concat(hero.Spellcasting.LeveledSpells)
                .Concat(Enumerable.Range(0, 6).SelectMany(rank => FreeplaySpellbook.Pool(hero, rank))))
            .DistinctBy(spell => (spell.SpellId, spell.GetType())).ToArray();
        Check("description coverage includes a focus spell and Core spell subclasses", exposed.Any(s => s.Spell.IsFocusSpell)
            && exposed.Any(s => s.GetType() != typeof(SpellCastAction)));
        foreach (var spell in exposed)
        {
            var cards = ActionDetails.ForSpellVariants(spell, 5);
            Check($"{spell.SpellId} ({spell.GetType().Name}) describes its effect in every casting mode", cards.Count > 0
                && cards.All(card => MeaningfulDescription(card.Description)
                    && card.Description == spell.Description));
        }
        var thunder = PresetSpells.Get(PresetSpells.ThunderstrikeId)!;
        var thunderCard = ActionDetails.ForSpell(thunder);
        // H1: Thunderstrike is the Core Remaster spell, a basic Reflex save with sonic damage, not the host spell attack.
        Check("Thunderstrike describes its lightning and uses a basic Reflex save",
            thunderCard.Description.Contains("lightning", StringComparison.OrdinalIgnoreCase)
            && Field(thunderCard, "Defense") == "Basic Reflex save");
        var heal = PresetSpells.Get(PresetSpells.HealId)!;
        foreach (int rank in new[] { 1, 2, 5 })
        {
            var modes = ActionDetails.ForSpellVariants(heal, rank);
            Check($"rank {rank} Heal keeps effect prose across all three modes", modes.Count == 3
                && modes.All(card => MeaningfulDescription(card.Description)
                    && card.Description.Contains("HP", StringComparison.OrdinalIgnoreCase)));
            Check($"rank {rank} Healing Hands preserves text and adjusts each variant without source mutation",
                Enumerable.Range(0, 3).All(index =>
                {
                    var card = ActionDetails.ForSpell(heal, index, rank, healingDieSize: 10);
                    return card.Description == modes[index].Description && Field(card, "Healing").Contains("d10");
                }) && heal.Spell.CostVariants.All(variant => variant.HealingFormula.DieSize == 8));
        }
        foreach (var option in FreeplayOptions.All)
        {
            var spellCards = ActionDetails.ForOption(option)
                .Where(card => card.Id == PresetSpells.HealId || card.Id == PresetSpells.HarmId).ToArray();
            if (spellCards.Length == 0) continue;
            Check($"{option.Id} describes the effects of its related spell forms", spellCards.All(card =>
                MeaningfulDescription(card.Description) && (option.Id == "restorative-strike"
                    ? card.Description.Contains("heal yourself", StringComparison.OrdinalIgnoreCase) && card.ActionCost == 1
                        && Field(card, "Healing").Length > 0 && Field(card, "2 actions").Length == 0 && Field(card, "3 actions").Length == 0
                    : option.Id == "command-undead"
                        ? Field(card, "Defense").Contains("Will") && Field(card, "Failure").Contains("Controlled")
                            && Field(card, "Healing").Length == 0 && Field(card, "Damage").Length == 0
                        : card.Description == PresetSpells.Get(card.Id)!.Description)
                && Field(card, "Relation").Length > 0));
        }
    }

    private static bool MeaningfulDescription(string description) => description.Trim().Length >= 25
        && !new[] { "placeholder", "TODO", "TBD", "description unavailable", "cast this spell", "spell effect" }
            .Any(term => description.Contains(term, StringComparison.OrdinalIgnoreCase));

    private async Task CheckSpellDescriptionLayout(FreeplayDirector screen, SquadAssembly ui, Vector2I resolution)
    {
        var wizardBuild = screen.Session.Progress.BuildFor("fenwick");
        wizardBuild.WizardBook ??= FreeplayPreparation.Default(PresetCharacters.BuildFreeplay(wizardBuild,
            screen.Session.Progress.StartingLevel));
        if (!FreeplayPreparation.Contains(wizardBuild.WizardBook, PresetSpells.ThunderstrikeId))
            wizardBuild.WizardBook.Learned.Add(PresetSpells.ThunderstrikeId);
        foreach (var (hero, id, file) in new[]
        {
            ("fenwick", PresetSpells.ThunderstrikeId, "thunderstrike"),
            ("tharr", PresetSpells.HealId, "heal"),
            ("tharr", "feat-haunting-hymn", "haunting_hymn"),
        })
        {
            screen.ShowSpellbook(hero, id == "feat-haunting-hymn" ? 0 : 1, selectedId: id);
            await WaitSeconds(.3f);
            var card = Descendants<ActionDetailCard>(ui.Middle).Single();
            var body = card.GetNode<Label>("%RulesText");
            var bodyPanel = card.GetNode<ScrollContainer>("%RulesTextScroll");
            var scroll = ui.Middle.GetParent<ScrollContainer>();
            var assign = Descendants<Button>(ui.Middle).Single();
            Check($"{file} renders its rulebook text at {resolution}", body.IsVisibleInTree()
                && body.Text == card.Detail!.RulesText && MeaningfulDescription(body.Text)
                && !card.GetNode<Label>("%ActionRules").Visible);
            Check($"{file} delegates rulebook scrolling to its preview at {resolution}",
                card.RulesMaxHeight == 0 && bodyPanel.VerticalScrollMode == ScrollContainer.ScrollMode.Disabled
                && bodyPanel.Size.Y + 1 >= body.GetCombinedMinimumSize().Y);
            Check($"{file} rulebook text wraps within its preview at {resolution}",
                body.GetGlobalRect().Position.X >= scroll.GlobalPosition.X
                && body.GetGlobalRect().End.X <= scroll.GetGlobalRect().End.X + 1);
            Check($"{file} retains an accessible assignment control at {resolution}",
                assign.Visible && scroll.GetGlobalRect().Grow(1).Encloses(assign.GetGlobalRect()));
            CheckSpellBarBounds(ui, resolution);
            SaveViewportCapture(ShotPath.PathJoin($"spell_description_{file}_{resolution.X}x{resolution.Y}.png"));
            scroll.ScrollVertical = (int)scroll.GetVScrollBar().MaxValue;
            await WaitSeconds(.1f);
            Check($"{file} rulebook text panel is reachable after scrolling at {resolution}",
                scroll.GetGlobalRect().Grow(1).Encloses(bodyPanel.GetGlobalRect()));
            SaveViewportCapture(ShotPath.PathJoin($"spell_description_{file}_body_{resolution.X}x{resolution.Y}.png"));
        }
        screen.ShowSpellbook("fenwick", 1);
        Press(Descendants<SpellbookPaletteRow>(ui.GetNode<Control>("%SpellbookResources")).Single(button => button.Title == "Force Bolt"));
        await WaitSeconds(.2f);
        var focusBody = Descendants<ActionDetailCard>(ui.Middle).Single().GetNode<Label>("%RulesText");
        Check($"focus preview renders its rulebook text at {resolution}", focusBody.IsVisibleInTree()
            && MeaningfulDescription(focusBody.Text));
        SaveViewportCapture(ShotPath.PathJoin($"spell_description_focus_{resolution.X}x{resolution.Y}.png"));
    }
}
