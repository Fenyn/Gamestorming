using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Freeplay;
using Ungilded.Presets;
using Ungilded.UI;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private async Task CheckDoctrineSelection(FreeplayDirector screen, SquadAssembly assembly, FreeplaySave store)
    {
        var progress = screen.Session.Progress; var original = progress.BuildFor("tharr").Copy(); int points = progress.Points;
        var unlocks = progress.Unlocked.ToArray(); var previousRun = progress.Run;
        try
        {
            progress.Unlocked.Add("warpriests-armor");
            progress.Builds["tharr"] = new() { HeroId = "tharr", Weapon = "scimitar", Doctrine = "warpriest",
                Picks = [new(1, FreeplayOptions.Class, "healing-hands"), new(2, FreeplayOptions.Class, "warpriests-armor")] };
            screen.ShowCharacterFeats("tharr");
            Press(assembly.Left.GetChildren().OfType<Button>().Single(button => Caption(button).StartsWith("Doctrine\n")));
            Check("Cleric loadout opens both doctrine choices", assembly.GetNode<Label>("%DetailSubtitle").Text == "Cleric doctrine"
                && assembly.Left.GetChildren().OfType<AssemblyChoice>().Select(row => row.Title).Order()
                    .SequenceEqual(new[] { "Cloistered Cleric", "Warpriest" }));
            SelectChoice(assembly.Left, "Cloistered Cleric"); SelectChoice(assembly.Right, "Truth");
            Check("Doctrine preview leaves the saved build unchanged", progress.BuildFor("tharr").Doctrine == "warpriest");
            Check("Cloistered domain preview shows the granted spell inside its inset", Descendants<GrantedDetailPanel>(assembly.Right)
                .Single().Card.Detail?.Id == "word-of-truth");
            await Capture("cleric_doctrines.png");
            Press(assembly.Right.GetChildren().OfType<Button>().Single(button => Caption(button) == "Assign doctrine"));
            var selected = progress.BuildFor("tharr"); var saved = store.Load().BuildFor("tharr");
            Check("Doctrine and domain assignment save without spending points", selected.Doctrine == "cloistered-cleric" && selected.DoctrineDomain == "truth"
                && saved.Doctrine == selected.Doctrine && saved.DoctrineDomain == "truth" && progress.Points == points);
            Check("Assigning Cloistered Cleric removes incompatible armor and preserves a legal feat", selected.Armor == ""
                && selected.Picks.Any(pick => pick.Option == "healing-hands") && selected.Picks.All(pick => pick.Option != "warpriests-armor"));
            Check("The chosen doctrine grants its focus spell through normal construction", PresetCharacters.BuildFreeplay(selected, 3)
                .Spellcasting.LeveledSpells.Any(spell => spell.SpellId == "word-of-truth"));
            progress.Run = FreeplayRun.Start(progress, 9771); screen.ShowDoctrine("tharr"); SelectChoice(assembly.Left, "Warpriest");
            var assign = assembly.Right.GetChildren().OfType<Button>().Single(button => Caption(button) == "Assign doctrine");
            Check("An active run disables doctrine assignment", assign.Disabled);
            Press(assign); Check("A forced assignment callback cannot change doctrine during a run", progress.BuildFor("tharr").Doctrine == "cloistered-cleric");
        }
        finally
        {
            progress.Run = previousRun; progress.Builds["tharr"] = original;
            progress.Unlocked.Clear(); progress.Unlocked.UnionWith(unlocks); store.Write(progress); screen.ShowCamp();
        }
    }
}
