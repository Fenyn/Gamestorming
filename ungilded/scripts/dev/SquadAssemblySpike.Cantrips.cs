using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private async Task CheckCombatCantripSelection(FreeplayDirector screen, SquadAssembly ui, FreeplaySave store)
    {
        var progress = screen.Session.Progress;
        var original = progress.BuildFor("flick").Copy();
        int level = progress.StartingLevel; var run = progress.Run; var size = GetWindow().Size;
        try
        {
            progress.StartingLevel = 6; progress.Run = null;
            foreach (var fixture in new[] {
                ("imperial", "arcane", "live-wire", "glass-shield"),
                ("angelic", "divine", "vitality-lash", "forbidding-ward"),
                ("aberrant", "occult", "phase-bolt", "haunting-hymn"),
                ("elemental", "primal", "spout", "take-root") })
            {
                var (bloodline, tradition, attack, support) = fixture;
                progress.Builds["flick"] = new() { HeroId = "flick", Bloodline = bloodline,
                    BloodlineChoice = FreeplayBloodlines.Choice(bloodline, null) };
                var actor = PresetCharacters.BuildFreeplay(progress.BuildFor("flick"), 6);
                Check($"{tradition} starting cantrips respect its tradition and bloodline grants", actor.Spellcasting.Cantrips
                    .All(spell => spell.Spell.Traditions.Contains(actor.Spellcasting.PrimaryTradition) || WayfarerCasting.IsGift(actor, spell)));
                int slot = Enumerable.Range(0, actor.Spellcasting.Cantrips.Count)
                    .First(index => FreeplaySpellbook.CanAssign(actor, 0, index, attack));
                foreach (var resolution in DetailResolutions)
                {
                    GetWindow().Size = resolution;
                    screen.ShowSpellbook("flick", 0, slot, attack); await WaitSeconds(.3f);
                    var rows = SpellRows(ui);
                    Check($"{tradition} exposes combat and support cantrips at {resolution}",
                        rows.Any(row => row.SpellId == attack) && rows.Any(row => row.SpellId == support));
                    Check($"{tradition} uses canonical cantrip identities at {resolution}",
                        rows.Select(row => row.SpellId).Distinct().Count() == rows.Length
                        && rows.All(row => !row.SpellId.StartsWith("feat-")));
                    Check($"{tradition} restricts elemental cantrips to their traditions at {resolution}",
                        rows.Any(row => row.SpellId == "elemental-counter") == (tradition is "arcane" or "primal")
                        && rows.Any(row => row.SpellId == "bramble-bush") == (tradition is "arcane" or "primal"));
                    var preview = Descendants<SpellbookPreview>(ui.Middle).Single();
                    Check($"{tradition} previews the selected combat cantrip at {resolution}", preview.Card.Detail?.Id == attack);
                    CheckSpellRankBounds(ui, resolution); CheckSpellBarBounds(ui, resolution);
                    var scroll = ui.Middle.GetParent<ScrollContainer>();
                    var body = preview.Card.GetNode<Label>("%RulesText");
                    Check($"{tradition} keeps assignment and the beginning of its rules visible at {resolution}",
                        scroll.GetGlobalRect().Grow(1).Encloses(preview.Assign.GetGlobalRect())
                        && scroll.GetGlobalRect().Grow(1).HasPoint(body.GlobalPosition)
                        && body.IsVisibleInTree() && MeaningfulDescription(body.Text));
                    if (!Headless)
                        SaveViewportCapture(ShotPath.PathJoin($"cantrips_{tradition}_{resolution.X}x{resolution.Y}.png"));
                    scroll.ScrollVertical = (int)scroll.GetVScrollBar().MaxValue; await WaitSeconds(.1f);
                    Check($"{tradition} can scroll to the end of its complete rules at {resolution}",
                        body.GetGlobalRect().End.Y <= scroll.GetGlobalRect().End.Y + 1);
                }
                Press(Descendants<SpellbookPreview>(ui.Middle).Single().Assign);
                Check($"{tradition} assignment persists through the spellbook button", store.Load().BuildFor("flick").Spells
                    .Any(pick => pick.Rank == 0 && pick.Slot == slot && pick.SpellId == attack));
            }
        }
        finally
        {
            progress.StartingLevel = level; progress.Run = run; progress.Builds["flick"] = original;
            GetWindow().Size = size; store.Write(progress); screen.ShowCamp();
        }
    }
}
