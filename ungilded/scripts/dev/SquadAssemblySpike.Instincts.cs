using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.RuleEvents.Features;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private async Task CheckInstinctSelection(FreeplayDirector screen, SquadAssembly assembly, FreeplaySave store)
    {
        var progress = screen.Session.Progress; var original = progress.BuildFor("arkus").Copy();
        int points = progress.Points;
        progress.Builds["arkus"] = new() { HeroId = "arkus", Weapon = original.Weapon, Picks =
            [new(1, FreeplayOptions.Class, "raging-intimidation"), new(1, FreeplayOptions.Fury, "sudden-charge")] };
        screen.ShowCharacterFeats("arkus"); await Capture("barbarian_instinct_loadout.png");
        Press(assembly.Left.GetChildren().OfType<Button>().Single(row => Caption(row).StartsWith("Instinct\n")));
        Check("Barbarian loadout opens instinct selection", assembly.GetNode<Label>("%DetailSubtitle").Text == "Barbarian instinct");
        Check("Instinct menu contains the native instincts", assembly.Left.GetChildren().OfType<AssemblyChoice>().Select(row => row.Title).Order()
            .SequenceEqual(FreeplayInstincts.Available.Select(RosterFeats.Name).Order()));
        Press(assembly.Left.GetChildren().OfType<AssemblyChoice>().Single(row => row.Title == "Animal"));
        Check("Animal menu previews without changing the saved build", progress.BuildFor("arkus").Instinct == "fury");
        Check("Animal menu contains all twenty-two bundled animal choices", assembly.Right.GetChildren().OfType<AssemblyChoice>().Count() == 22);
        Press(assembly.Right.GetChildren().OfType<AssemblyChoice>().Single(row => row.Title == "Bear"));
        await Capture("barbarian_instincts.png");
        Press(assembly.Right.GetChildren().OfType<Button>().Single(row => Caption(row) == "Assign instinct"));
        var assigned = progress.BuildFor("arkus"); var saved = store.Load().BuildFor("arkus");
        Check("Instinct and animal choice persist without spending points", assigned.Instinct == "animal" && assigned.InstinctChoice == "bear"
            && saved.Instinct == "animal" && saved.InstinctChoice == "bear" && progress.Points == points);
        Check("Changing instinct preserves legal feats and removes the Fury bonus pick", assigned.Picks.Any(p => p.Option == "raging-intimidation")
            && assigned.Picks.All(p => p.Slot != FreeplayOptions.Fury));
        Check("Non-Fury loadout hides the Fury bonus slot", !assembly.Left.GetChildren().OfType<AssemblyChoice>()
            .Any(row => row.GetNode<Label>("%ChoiceContext").Text.Contains(FreeplayOptions.Fury)));
        var actor = PresetCharacters.BuildFreeplay(assigned, 6);
        Check("The assigned animal creates its native form attacks", actor.Features.ActiveFeatures.OfType<AnimalInstinctFeature>().Single().BestialAttacks.Length == 2);
        screen.ShowInstinct("arkus");
        Press(assembly.Left.GetChildren().OfType<AssemblyChoice>().Single(row => row.Title == "Dragon"));
        Check("Dragon menu contains all fifty bundled dragon choices", assembly.Right.GetChildren().OfType<AssemblyChoice>().Count() == 50);
        await Capture("barbarian_dragons.png");
        progress.Builds["arkus"] = original; store.Write(progress); screen.ShowCamp();
    }
}
