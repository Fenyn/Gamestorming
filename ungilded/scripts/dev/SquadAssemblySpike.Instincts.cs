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
        Check("Instinct menu contains seven native instincts", assembly.Left.GetChildren().OfType<AssemblyChoice>().Select(row => row.Title).Order()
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
        Press(assembly.Left.GetChildren().OfType<AssemblyChoice>().Single(row => row.Title == "Elemental"));
        Check("Element menu contains every primary element and damage combination", assembly.Right.GetChildren().OfType<AssemblyChoice>().Count() == 11);
        await Capture("barbarian_elements.png");
        progress.Builds["arkus"] = new() { HeroId = "arkus", Weapon = original.Weapon, Instinct = "elemental", InstinctChoice = "earth-bludgeoning",
            Picks = [new(2, FreeplayOptions.Class, "elemental-evolution")] };
        screen.ShowInstinct("arkus");
        Check("Elemental Evolution exposes both legal secondary types", assembly.Right.GetChildren().OfType<AssemblyChoice>()
            .Count(row => row.GetNode<Label>("%ChoiceContext").Text == "Secondary Rage damage") == 2);
        Press(assembly.Right.GetChildren().OfType<AssemblyChoice>().Single(row => row.Title == "Piercing"));
        await Capture("barbarian_elemental_evolution.png");
        Press(assembly.Right.GetChildren().OfType<Button>().Single(row => Caption(row) == "Assign instinct"));
        var evolved = progress.BuildFor("arkus");
        Check("Elemental Evolution persists its selected type and creates the configured native feat", store.Load().BuildFor("arkus").ElementalEvolutionDamage == PF2e.Data.DamageType.Piercing
            && PresetCharacters.BuildFreeplay(evolved, 3).Features.ActiveFeatures.OfType<ElementalEvolutionFeature>().Single().SecondaryDamage == PF2e.Data.DamageType.Piercing);
        progress.Builds["arkus"] = original; store.Write(progress); screen.ShowCamp();
    }
}
