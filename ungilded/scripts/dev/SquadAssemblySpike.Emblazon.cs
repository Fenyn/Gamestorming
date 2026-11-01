using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private async Task CheckEmblazonSelection(FreeplayDirector screen, SquadAssembly assembly, FreeplaySave store)
    {
        var progress = screen.Session.Progress; var original = progress.BuildFor("tharr").Copy(); int points = progress.Points;
        var unlocks = progress.Unlocked.ToArray();
        try
        {
            progress.Unlocked.Add("emblazon-armament");
            progress.Builds["tharr"] = new() { HeroId = "tharr", Weapon = "scimitar",
                Picks = [new(1, FreeplayOptions.Class, "healing-hands"), new(2, FreeplayOptions.Class, "emblazon-armament")] };
            screen.ShowCharacterFeats("tharr");
            Press(assembly.Left.GetChildren().OfType<Button>().Single(button => button is not AssemblyChoice && Caption(button) == "Emblazon Armament"));
            Check("Cleric preparation opens weapon and shield choices", assembly.Left.GetChildren().OfType<AssemblyChoice>().Count() >= 3);
            var actor = PresetCharacters.BuildFreeplay(progress.BuildFor("tharr"), progress.StartingLevel);
            SelectChoice(assembly.Left, actor.Equipment.EquippedShield.ItemName);
            Check("Emblazon preview leaves the saved build unchanged", progress.BuildFor("tharr").Emblazon == "");
            await Capture("cleric_emblazon.png");
            Press(assembly.Right.GetChildren().OfType<Button>().Single(button => Caption(button) == "Assign armament"));
            Check("Emblazon assignment saves without spending unlock points", progress.BuildFor("tharr").Emblazon == "shield"
                && store.Load().BuildFor("tharr").Emblazon == "shield" && progress.Points == points);
            Check("Assigned shield receives its native symbol", PresetCharacters.BuildFreeplay(progress.BuildFor("tharr"), progress.StartingLevel)
                .Equipment.EquippedShield.Emblazon != null);
        }
        finally
        {
            progress.Builds["tharr"] = original; progress.Unlocked.Clear(); progress.Unlocked.UnionWith(unlocks);
            store.Write(progress); screen.ShowCamp();
        }
    }
}
